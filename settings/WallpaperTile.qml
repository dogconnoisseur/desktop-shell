import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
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
    Behavior on scale { NumberAnimation { duration: Theme.motionQuick } }

    ClippingRectangle {
        anchors.fill: parent
        radius: Theme.radiusLarge
        color: Theme.surface
        Image {
            id: img
            anchors.fill: parent
            // Each part of the path encoded, so names with # or spaces load too
            source: tile.path && Settings.thumbsReady ? Settings.thumbUrl(tile.path) : ""
            // One fixed size, sharp for the largest tile (300px) at 1.5×: tied to the tile's width,
            // every resize (the window opening, a retile) decoded all the wallpapers again
            sourceSize.width: 480          // the thumbnails are 480px already
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        }
    }
    // Ring on top of the picture, only on the picked one (fading from its own colour, see-through)
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusLarge
        color: "transparent"
        border.width: Theme.focusWidth
        border.color: tile.picked ? Theme.focusRing : Qt.rgba(Theme.focusRing.r, Theme.focusRing.g, Theme.focusRing.b, 0)
        Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
    }
    Rectangle {
        visible: tile.current || tile.busy
        anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
        width: 22; height: 22; radius: 11
        color: Theme.accent
        opacity: tile.busy ? 0.6 : 1
        Icon { anchors.centerIn: parent; text: Theme.icons.check; size: Theme.iconMedium; color: Theme.onAccent }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: if (!Settings.keyboardNav) tile.hovered()
        onClicked: tile.clicked()
    }
}
