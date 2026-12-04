import QtQuick
import qs.config

// A glyph on a soft rounded square: the island's icon style (as in the battery and Wi-Fi tiles).
Rectangle {
    property string icon: ""
    property color iconColor: Qt.lighter(Theme.accent, 1.35)
    property real iconSize: 16
    implicitWidth: 30
    implicitHeight: 30
    radius: 9
    color: Qt.rgba(1, 1, 1, 0.08)
    Icon {
        anchors.centerIn: parent
        text: parent.icon
        size: parent.iconSize
        color: parent.iconColor
    }
}
