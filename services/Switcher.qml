pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config

// Alt+Tab: the windows on this workspace in the island, left to right as they sit on screen.
// SUPER+Tab: your workspaces the same way, in number order, each with its apps. The order never
// changes with focus: the one you're in is picked, and Tab (Shift+Tab back) moves to its
// neighbour, wrapping round at the ends. Let go to go to the picked one.
// Enter does the same, Esc closes without moving. hypr/shell.lua binds the keys and watches
// Alt and SUPER, since the island may not see the key come up.
//   qs ipc -p <shell dir> call switcher <next|prev|wsNext|wsPrev|commit|close>
Singleton {
    id: root

    // open: switching (Alt held). shown: the island shows it, once Alt has been held a moment: a
    // quick Alt+Tab goes straight to the next window without the island flashing open
    property bool open: false
    property bool shown: false
    onOpenChanged: { shown = false; if (open) showDelay.restart(); else showDelay.stop() }
    Timer { id: showDelay; interval: 120; onTriggered: root.shown = root.open }
    // When Alt came up with nothing open: on a quick tap that can come before the Tab itself
    // (each comes from its own `qs ipc`), so a Tab just after it switches at once
    property real letGoAt: 0
    property string kind: "windows"     // or "workspaces"
    // The screen, for the workspaces' maps: where it is and how big, in the windows' units
    property var screen: ({ x: 0, y: 0, w: 1920, h: 1080, name: "" })
    // Windows: { address, cls, title, workspace, name, icon }. Workspaces: { workspace, apps:
    // [{ name, icon }], title (the last window you were in there) }. In place, as above
    property var windows: []
    property int selected: 0
    property int pendingMoves: 0        // Tabs pressed before the list came in
    property bool commitWaiting: false  // Alt let go before the list came in

    function step(d, k) {
        if (!open) {
            kind = k ?? "windows"
            pendingMoves = d
            commitWaiting = Date.now() - letGoAt < 400   // Alt already let go: switch once the list is in
            letGoAt = 0
            open = true
            clients.running = true
            return
        }
        if (clients.running) { pendingMoves += d; return }
        move(d)
    }
    function move(d) {
        if (!windows.length) return
        selected = ((selected + d) % windows.length + windows.length) % windows.length
    }
    function commit(i) {
        if (!open) { letGoAt = Date.now(); return }
        if (clients.running) { commitWaiting = true; return }
        const w = windows[i ?? selected]
        open = false
        if (!w) return
        // Once the island has let go of the keyboard: Hyprland then hands focus back to the
        // window you started in, and done before that, a window on the same workspace (another
        // terminal beside it) lost the switch straight back to it
        focusTo = kind === "workspaces" ? `workspace = ${w.workspace}` : `window = "address:${w.address}"`
        focusLater.restart()
    }
    property string focusTo: ""
    Timer {
        id: focusLater
        interval: 60
        onTriggered: Hypr.dispatch(`hl.dsp.focus({ ${root.focusTo} })`)
    }

    function close() { open = false; pendingMoves = 0; commitWaiting = false; letGoAt = 0 }

    Process {
        id: clients
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = []
                try { list = JSON.parse(text) } catch (e) {}
                // Windows you can go to (not the scratchpad, not ones still being mapped), most
                // recently used first (focusHistoryID 0 is the one you're in): a workspace's card
                // names the last window you were in there
                const wins = list
                    .filter(c => c.mapped && !c.hidden && (c.workspace?.id ?? -1) > 0)
                    .sort((a, b) => a.focusHistoryID - b.focusHistoryID)
                    .map(c => {
                        const e = WindowApp.find(c.class ?? "", c.title ?? "")
                        return { address: c.address, cls: c.class ?? "", title: c.title ?? "", workspace: c.workspace.id,
                                 name: e.name || c.class || c.title || "Window",
                                 icon: e.icon ? Quickshell.iconPath(e.icon, true) : "",
                                 at: c.at ?? [0, 0], size: c.size ?? [0, 0], floating: c.floating ?? false }
                    })
                const focused = wins[0]?.address ?? ""
                // Where they sit: left to right, then top to bottom (the address breaks a tie, so
                // two windows stacked in one place keep their order too)
                const placed = list => list.slice().sort((a, b) => a.at[0] - b.at[0] || a.at[1] - b.at[1]
                    || (a.address < b.address ? -1 : a.address > b.address ? 1 : 0))
                if (root.kind === "workspaces") {
                    // Each workspace with windows (and this one, even empty), in number order, with
                    // its apps where they sit
                    const m = Hyprland.focusedMonitor?.lastIpcObject ?? {}, sc = m.scale || 1
                    // Sideways screens swap width and height (transform 1, 3, 5, 7)
                    const turned = (m.transform ?? 0) % 2 === 1
                    root.screen = { x: m.x ?? 0, y: m.y ?? 0, name: m.name ?? "",
                                    w: Math.round((turned ? m.height : m.width) / sc) || 1920,
                                    h: Math.round((turned ? m.width : m.height) / sc) || 1080 }
                    const here = Hypr.focusedId, by = {}
                    for (const w of wins) (by[w.workspace] = by[w.workspace] ?? []).push(w)
                    const ids = Object.keys(by).map(Number)
                    if (here > 0 && !ids.includes(here)) ids.push(here)
                    root.windows = ids.sort((a, b) => a - b)
                        .map(id => ({ workspace: id, title: by[id]?.[0]?.title ?? "", name: by[id]?.[0]?.name ?? "",
                                      apps: placed(by[id] ?? []).map(w => ({ name: w.name, icon: w.icon, at: w.at, size: w.size, floating: w.floating })) }))
                    root.selected = Math.max(0, root.windows.findIndex(w => w.workspace === here))
                } else {
                    // This workspace's windows only: SUPER+Tab is for the others
                    root.windows = placed(wins.filter(w => w.workspace === Hypr.focusedId))
                    root.selected = Math.max(0, root.windows.findIndex(w => w.address === focused))
                }
                // Starting on the one you're in, the first Tab goes to its neighbour
                root.move(root.pendingMoves)
                root.pendingMoves = 0
                if (!root.open) return
                if (root.windows.length < 2 && !root.commitWaiting) { root.close(); return }   // nowhere to go
                if (root.commitWaiting) { root.commitWaiting = false; root.commit() }
            }
        }
    }

    IpcHandler {
        target: "switcher"
        function next(): void { root.step(1, "windows") }
        function prev(): void { root.step(-1, "windows") }
        function wsNext(): void { root.step(1, "workspaces") }
        function wsPrev(): void { root.step(-1, "workspaces") }
        function commit(): void { root.commit() }
        function close(): void { root.close() }
    }
}
