import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

// One window per screen holding the island. The window is tall so the island can
// expand downward over windows; input passes through everywhere except the pill.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.windowHeight
    // Reserve no space: windows go up to the top edge and the island floats over them.
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "islet"
    WlrLayershell.layer: WlrLayer.Top
    // Take the keyboard only while something in the island uses it: the launcher, a pop-up,
    // the dashboard (from SUPER+D, or from hover just for Esc)
    WlrLayershell.keyboardFocus: Auth.open || Launcher.open || Mirror.open || Wifi.open || Bt.open || Sound.open || Tray.open || Shifts.open || IslandState.keyboard || island.escCloses ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Only the island takes input; everything else passes through.
    mask: Region {
        item: island.hitbox
        Region { item: island.bubbleHitbox }    // the split island's bubble
    }

    Island {
        id: island
        window: win
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.islandTop
    }
}
