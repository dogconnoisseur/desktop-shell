import QtQuick
import qs.config

// Circular glyph button with a hover highlight.
Rectangle {
    id: root
    property alias icon: glyph.text
    property real iconSize: Theme.iconLarge
    property color iconColor: Theme.icon
    signal clicked()

    implicitWidth: iconSize + 14
    implicitHeight: iconSize + 14
    radius: width / 2
    color: mouse.containsMouse ? Theme.surface : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }

    Icon {
        id: glyph
        anchors.centerIn: parent
        size: root.iconSize
        color: root.iconColor
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
    scale: mouse.pressed ? 0.88 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motionQuick } }
}
