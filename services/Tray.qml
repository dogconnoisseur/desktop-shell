pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray

// The system tray: apps that keep an icon while they run in the background (Discord, Steam,
// Syncthing, …). The shell is the tray host; the icons sit in a row in the dashboard. Click
// one to open the app, right-click (or Enter from the keyboard) for its menu, which opens in
// the island: j/k to move, Enter to pick, l into a submenu, h or Esc back.
Singleton {
    id: root

    // Passive items have nothing to show right now (the app says so)
    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive)

    function label(item) { return item?.tooltipTitle || item?.title || item?.id || "" }

    // Click: open the app, or its menu when that's all it has
    function activate(item) {
        if (item.onlyMenu && item.hasMenu) showMenu(item)
        else { IslandState.collapse(); item.activate() }
    }

    // ---- the menu, in the island ----
    property bool open: false
    property var item: null            // whose menu
    property var stack: []             // the menu, then each submenu opened inside it
    readonly property var menu: stack[stack.length - 1] ?? null
    property int selected: 0
    // The entries of the menu shown. Every level stays open while you're inside a submenu:
    // letting go of a menu frees its entries, the submenu you're in among them.
    readonly property var levels: [l0, l1, l2, l3]
    readonly property var entries: levels[stack.length - 1]?.children?.values ?? []
    QsMenuOpener { id: l0; menu: root.stack[0] ?? null }
    QsMenuOpener { id: l1; menu: root.stack[1] ?? null }
    QsMenuOpener { id: l2; menu: root.stack[2] ?? null }
    QsMenuOpener { id: l3; menu: root.stack[3] ?? null }

    function showMenu(it) {
        if (!it?.hasMenu) return
        Launcher.close(); Mirror.close(); Wifi.close(); Bt.close(); Sound.close(); Shifts.close()
        item = it
        stack = [it.menu]
        selected = 0
        open = true
    }
    function close() { open = false; stack = []; item = null }
    // The tray item went away (its app quit): drop its menu
    Connections {
        target: SystemTray.items
        function onObjectRemovedPre(object) { if (object === root.item) root.close() }
    }

    function enter(entry) {
        if (stack.length >= levels.length) return
        stack = stack.concat([entry])
        selected = 0
    }
    function back() {
        if (stack.length > 1) { stack = stack.slice(0, -1); selected = 0 }
        else close()
    }
    function trigger(entry) {
        if (!entry || entry.isSeparator || !entry.enabled) return
        if (entry.hasChildren) { enter(entry); return }
        entry.triggered()
        close()
        IslandState.collapse()
    }
}
