pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Thin wrapper over Quickshell.Hyprland. Your Hyprland uses the Lua config, so
// dispatches are Lua expressions (same as `hyprctl dispatch 'hl.dsp.exit()'`).
Singleton {
    id: root

    readonly property var workspaces: Hyprland.workspaces.values
    // Guarded: during a reload this can briefly report undefined, or fail outright while the old
    // copy of the shell is being taken down (then -1, not "unable to assign undefined to int").
    readonly property int focusedId: {
        try {
            const id = Hyprland.focusedWorkspace?.id
            return typeof id === "number" ? id : -1
        } catch (e) {
            return -1
        }
    }

    // Focused program. Debounced so the title and app id are filled in before we report it.
    readonly property var activeToplevel: Hyprland.activeToplevel
    signal focusedAppChanged(string appId, string title, int workspace)
    signal emptyWorkspaceFocused(int id)

    // Reported only when you land on another workspace, not when focus moves between
    // windows on the same one (the window border shows that). Workspace switches and focus
    // changes arrive as separate events; debounce so a switch reports only the app.
    property int reportedWs: -1
    onActiveToplevelChanged: focusDebounce.restart()
    onFocusedIdChanged: focusDebounce.restart()
    Timer {
        id: focusDebounce
        interval: 80
        onTriggered: {
            if (root.focusedId === root.reportedWs) return
            root.reportedWs = root.focusedId
            const t = root.activeToplevel
            const onThisWs = t && (t.workspace?.id ?? root.focusedId) === root.focusedId
            if (!onThisWs || !root.isOccupied(root.focusedId)) {
                if (root.focusedId > 0) root.emptyWorkspaceFocused(root.focusedId)
                return
            }
            const appId = t.wayland?.appId || t.lastIpcObject?.class || ""
            if (appId || t.title) root.focusedAppChanged(appId, t.title ?? "", root.focusedId)
        }
    }

    function dispatch(lua) { Hyprland.dispatch(lua) }

    function isOccupied(id) {
        const ws = workspaces.find(w => w.id === id)
        return ws ? (ws.toplevels?.values?.length ?? 0) > 0 : false
    }

    // Focus the terminal window a program runs in: the window whose process is one of
    // `pids` (the program's ancestors), or, under zellij (whose server isn't an ancestor),
    // the window titled "<session> …".
    // Runs fn unless the focused window is the terminal these pids run in (an agent's: you're
    // watching it there, so a pop-up would only repeat it). Unsure: fn runs.
    function whenAway(pids, zellij, fn) {
        awayCheck.waiting = awayCheck.waiting.concat([{ pids: pids ?? [], zellij: zellij ?? "", fn }])
        awayCheck.running = true
    }
    Process {
        id: awayCheck
        property var waiting: []
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let w = {}
                try { w = JSON.parse(text) } catch (e) {}
                const asks = awayCheck.waiting
                awayCheck.waiting = []
                for (const a of asks) {
                    const here = (w.pid && a.pids.includes(w.pid))
                              || (a.zellij !== "" && (w.title ?? "").startsWith(a.zellij + " "))
                    if (!here) a.fn()
                }
            }
        }
    }

    function focusTerminal(pids, zellij) {
        termFinder.pids = pids ?? []
        termFinder.zellij = zellij ?? ""
        termFinder.running = true
    }
    Process {
        id: termFinder
        property var pids: []
        property string zellij: ""
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const clients = JSON.parse(text)
                    const win = clients.find(c => termFinder.pids.includes(c.pid))
                             ?? (termFinder.zellij ? clients.find(c => c.title.startsWith(termFinder.zellij + " ")) : undefined)
                    if (win) root.dispatch(`hl.dsp.focus({ window = "address:${win.address}" })`)
                } catch (e) {}
            }
        }
    }
}
