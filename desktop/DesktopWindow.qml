import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config

// A transparent layer just above the wallpaper and below all windows.
// Click and drag on the empty desktop to draw a Windows-style selection box.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "deskshell-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    MouseArea {
        id: area
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton

        property point start: Qt.point(0, 0)
        property point end: Qt.point(0, 0)

        onPressed: e => {
            start = Qt.point(e.x, e.y)
            end = start
            box.opacity = 1
        }
        onPositionChanged: e => {
            if (pressed) end = Qt.point(e.x, e.y)
        }
        onReleased: box.opacity = 0
    }

    Rectangle {
        id: box
        x: Math.min(area.start.x, area.end.x)
        y: Math.min(area.start.y, area.end.y)
        width: Math.abs(area.end.x - area.start.x)
        height: Math.abs(area.end.y - area.start.y)
        radius: 3
        color: Qt.alpha(Theme.selection, 0.25)
        border.width: 1
        border.color: Qt.alpha(Theme.selection, 0.9)
        opacity: 0
        visible: opacity > 0
        Behavior on opacity {
            enabled: box.opacity > 0
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
    }
}
