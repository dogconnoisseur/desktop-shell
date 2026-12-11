pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Alt+Tab: your windows in the island, the one you were last in first. Hold Alt and tap Tab
// (Shift+Tab back) to move along; let go of Alt to go to the picked window. Enter does the
// same, Esc closes without moving. hypr/shell.lua binds the keys and watches Alt, since the
// island may not see the key come up.
//   qs ipc -p <shell dir> call switcher <next|prev|commit|close>
Singleton {
    id: root

    // open: switching (Alt held). shown: the island shows it, once Alt has been held a moment: a
    // quick Alt+Tab goes straight back to the last window without the island flashing open
    property bool open: false
    property bool shown: false
    onOpenChanged: { shown = false; if (open) showDelay.restart(); else showDelay.stop() }
    Timer { id: showDelay; interval: 120; onTriggered: root.shown = root.open }
    // When Alt came up with nothing open: on a quick tap that can come before the Tab itself
    // (each comes from its own `qs ipc`), so a Tab just after it switches at once
    property real letGoAt: 0
    property var windows: []            // { address, cls, title, workspace, name, icon }, most recent first
    property int selected: 0
    property int pendingMoves: 0        // Tabs pressed before the list came in
    property bool commitWaiting: false  // Alt let go before the list came in

    function step(d) {
        if (!open) {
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
        if (w) Hypr.dispatch(`hl.dsp.focus({ window = "address:${w.address}" })`)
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
                // recently used first: focusHistoryID 0 is the one you're in
                root.windows = list
                    .filter(c => c.mapped && !c.hidden && (c.workspace?.id ?? -1) > 0)
                    .sort((a, b) => a.focusHistoryID - b.focusHistoryID)
                    .map(c => {
                        const e = WindowApp.find(c.class ?? "", c.title ?? "")
                        return { address: c.address, cls: c.class ?? "", title: c.title ?? "", workspace: c.workspace.id,
                                 name: e.name || c.class || c.title || "Window",
                                 icon: e.icon ? Quickshell.iconPath(e.icon, true) : "" }
                    })
                // The first Tab goes to the window before this one
                root.selected = 0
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
        function next(): void { root.step(1) }
        function prev(): void { root.step(-1) }
        function commit(): void { root.commit() }
        function close(): void { root.close() }
    }
}
