import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

// One window per screen holding the island. The window covers the whole screen, so the island
// can expand over windows and travel between the top and bottom edges; input passes through
// everywhere except the pill.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    anchors { top: true; bottom: true; left: true; right: true }
    // Reserve no space: windows go up to the top edge and the island floats over them.
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "islet"
    WlrLayershell.layer: WlrLayer.Top
    // Take the keyboard only while something in the island uses it: the launcher, a pop-up,
    // the dashboard (from SUPER+D, or from hover just for Esc)
    WlrLayershell.keyboardFocus: Auth.open || Switcher.shown || Launcher.open || Mirror.open || Wifi.open || Bt.open || Sound.open || Tray.open || Shifts.open || IslandState.keyboard || island.escCloses ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Only the island takes input; everything else passes through.
    mask: Region {
        item: island.hitbox
        Region { item: island.bubbleHitbox }    // the split island's bubble
    }

    Island {
        id: island
        window: win
        // Where it sits (SUPER+ALT+arrows): `slot` runs from 0 (left) through 0.5 (centre) to 1
        // (right) along Config.position, `edge` from 0 (top) to 1 (bottom, Config.bottom, where it
        // grows upward). Both travel on the island's own spring (as it resizes: it sets off at
        // once and settles with a small give), and x and y follow the pill's size live.
        property real slot: ({ left: 0, center: 0.5, right: 1 })[Config.position] ?? 0.5
        property real edge: Config.bottom ? 1 : 0
        Behavior on slot { SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.0003 } }
        Behavior on edge { SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.0003 } }
        // On the way the pill stretches the way it travels, as it does when it resizes
        property real lastSlot: slot
        property real lastEdge: edge
        property real tSlot: 0
        property real tEdge: 0
        onSlotChanged: {
            const t = Date.now(), dt = t - tSlot
            travelVx = dt > 0 && dt < 100 ? (slot - lastSlot) * win.width / dt : 0
            lastSlot = slot; tSlot = t; arrived.restart()
        }
        onEdgeChanged: {
            const t = Date.now(), dt = t - tEdge
            travelVy = dt > 0 && dt < 100 ? (edge - lastEdge) * win.height / dt : 0
            lastEdge = edge; tEdge = t; arrived.restart()
        }
        Timer { id: arrived; interval: 60; onTriggered: { island.travelVx = 0; island.travelVy = 0 } }
        readonly property real margin: 12
        readonly property real leftX: margin
        readonly property real centerX: (win.width - width) / 2
        readonly property real rightX: win.width - width - margin - rightReserve
        x: slot <= 0.5 ? leftX + (centerX - leftX) * slot * 2 : centerX + (rightX - centerX) * (slot - 0.5) * 2
        y: Theme.islandTop + (win.height - height - 2 * Theme.islandTop) * edge
    }
}
