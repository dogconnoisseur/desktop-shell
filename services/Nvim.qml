pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Neovim's diagnostics, sent by nvim/lua/deskshell (loaded from your Neovim config). Only a
// Neovim that's on screen counts: its terminal window is on a workspace being shown, and
// under zellij its pane is the focused one (another tab or pane hides it). With several on
// screen, the one you were in last. The focused pane comes from `zellij action list-clients`,
// asked every second while such a terminal is on screen and one of its Neovims has problems
// (the window title isn't reliably updated on a tab switch); outside zellij, the terminal's
// title tells ("file (dir) - Nvim").
//   qs ipc -p <shell dir> call nvim <event <json>|state>
Singleton {
    id: root

    property var sessions: ({})        // server address -> its last report
    // { server, project, file, errors, warnings, items, pids, zellij, pane }

    // The terminal window a Neovim runs in, if it's on a workspace being shown
    function shownTerminal(s) {
        return Hyprland.toplevels.values.find(t => t.workspace?.active
            && ((s.zellij && (t.title ?? "").startsWith(s.zellij + " "))
                || (s.pids ?? []).includes(t.lastIpcObject?.pid ?? -1))) ?? null
    }
    function onScreen(s) {
        const t = shownTerminal(s)
        if (!t) return false
        return s.zellij && s.pane ? (focusedPanes[s.zellij] ?? []).includes("terminal_" + s.pane)
                                  : (t.title ?? "").endsWith(" - Nvim")
    }
    readonly property var current: {
        // re-evaluate as windows and workspaces change
        Hyprland.toplevels.values; Hypr.focusedId; Hypr.activeToplevel?.title; focusedPanes
        return Object.values(sessions).filter(s => onScreen(s)).sort((a, b) => b.seq - a.seq)[0] ?? null
    }
    readonly property int errors: current?.errors ?? 0
    readonly property int warnings: current?.warnings ?? 0
    readonly property var items: current?.items ?? []
    readonly property bool hasProblems: errors + warnings > 0

    // zellij session -> its clients' focused panes ("terminal_3"), while its terminal is active
    property var focusedPanes: ({})
    // A zellij session on screen with a Neovim that has problems: keep asking for its pane
    readonly property string watchedZellij: {
        Hyprland.toplevels.values; Hypr.focusedId
        return Object.values(sessions).find(s => s.zellij && s.pane && s.errors + s.warnings > 0
                                                 && shownTerminal(s) !== null)?.zellij ?? ""
    }
    onWatchedZellijChanged: if (watchedZellij) paneCheck.triggered()
    Timer {
        id: paneCheck
        interval: 1000
        repeat: true
        running: root.watchedZellij !== ""
        onTriggered: {
            const z = root.watchedZellij
            if (!z || panes.running) return
            panes.session = z
            panes.command = ["zellij", "-s", z, "action", "list-clients"]
            panes.running = true
        }
    }
    Process {
        id: panes
        property string session: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const ids = text.split("\n").slice(1).map(l => l.trim().split(/\s+/)[1]).filter(x => x)
                root.focusedPanes = Object.assign({}, root.focusedPanes, { [panes.session]: ids })
            }
        }
    }

    property int seq: 0
    function handle(ev) {
        const s = Object.assign({}, sessions)
        if (ev.event === "leave") delete s[ev.server]
        else if (ev.event === "diag") { ev.seq = ++seq; s[ev.server] = ev }
        else return
        sessions = s
    }

    // Open file at line:col in the Neovim listening at `server`.
    function open(server, file, line, col) {
        if (!server || !file) return
        const path = file.replace(/'/g, "''")
        Quickshell.execDetached(["nvim", "--server", server, "--remote-send",
            `<C-\\><C-N><Cmd>execute 'edit ' . fnameescape('${path}') | call cursor(${line}, ${col || 1})<CR>`])
    }

    function jump(item) {
        if (!current || !item) return
        open(current.server, item.file, item.line, item.col)
        Hypr.focusTerminal(current.pids, current.zellij)
    }

    // A Neovim that died without saying goodbye: drop it once its socket is gone
    Timer {
        interval: 20000
        repeat: true
        running: Object.keys(root.sessions).length > 0
        onTriggered: { gone.command = ["sh", "-c", 'for s; do [ -S "$s" ] || echo "$s"; done', "sh"].concat(Object.keys(root.sessions)); gone.running = true }
    }
    Process {
        id: gone
        stdout: SplitParser { onRead: line => root.handle({ event: "leave", server: line }) }
    }

    IpcHandler {
        target: "nvim"
        function event(json: string): void {
            try { root.handle(JSON.parse(json)) } catch (e) { console.warn("nvim event:", e) }
        }
        // What the island knows: each Neovim, and the one it shows
        function state(): string {
            return JSON.stringify({ title: Hypr.activeToplevel?.title ?? "", showing: root.current?.server ?? null, watched: root.watchedZellij, focusedPanes: root.focusedPanes, watched: root.watchedZellij, focusedPanes: root.focusedPanes,
                sessions: Object.values(root.sessions).map(s => ({ server: s.server, file: s.file, zellij: s.zellij,
                    errors: s.errors, warnings: s.warnings, pane: s.pane })) }, null, 1)
        }
    }
}
