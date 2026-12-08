import QtQuick
import QtQuick.Window
import Quickshell.Widgets
import qs.config
import qs.components

// A picture in Settings' wallpaper grid. A check marks the one showing; a ring marks the one
// picked with the keyboard or the pointer.
Item {
    id: tile

    property string path: ""
    property bool current: false
    property bool picked: false
    property bool busy: false
    signal hovered()
    signal clicked()

    scale: mouse.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 100 } }

    ClippingRectangle {
        anchors.fill: parent
        radius: 12
        color: Theme.surface
        Image {
            id: img
            anchors.fill: parent
            // Each part of the path encoded, so names with # or spaces load too
            source: tile.path ? "file://" + tile.path.split("/").map(encodeURIComponent).join("/") : ""
            // Sharp at any tile size and screen scale; stepped so resizing doesn't reload it all the time
            sourceSize.width: Math.ceil(tile.width * Screen.devicePixelRatio / 160) * 160
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
    }
    // Ring on top of the picture
    Rectangle {
        anchors.fill: parent
        radius: 12
        color: "transparent"
        border.width: 2
        border.color: tile.picked ? Theme.accentPalest : Qt.rgba(1, 1, 1, 0.08)
        Behavior on border.color { ColorAnimation { duration: 120 } }
    }
    Rectangle {
        visible: tile.current || tile.busy
        anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
        width: 22; height: 22; radius: 11
        color: Theme.accent
        opacity: tile.busy ? 0.6 : 1
        Icon { anchors.centerIn: parent; text: Theme.icons.check; size: 14; color: "white" }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: tile.hovered()
        onClicked: tile.clicked()
    }
}
