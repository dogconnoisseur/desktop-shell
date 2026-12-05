import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// The top-right hot corner: rest the pointer in the very corner to open the workspace
// overview. A few pixels, so it never gets in the way. Off while a window is fullscreen.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === modelData.name) ?? null
    visible: !(monitor?.activeWorkspace?.hasFullscreen ?? false)

    anchors { top: true; right: true }
    implicitWidth: 4
    implicitHeight: 4
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "deskshell-corner"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: dwell.restart()
        onExited: dwell.stop()
        onClicked: Overview.toggle()
    }
    // A short rest, so brushing past the corner doesn't open it
    Timer { id: dwell; interval: 180; onTriggered: Overview.show() }
}
