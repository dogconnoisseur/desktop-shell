import QtQuick
import qs.config

// A glyph on a soft rounded square: the island's icon style (as in the battery and Wi-Fi tiles).
Rectangle {
    property string icon: ""
    property color iconColor: Theme.icon
    property real iconSize: Theme.iconMedium
    implicitWidth: 30
    implicitHeight: 30
    radius: Theme.radiusMedium
    color: Theme.surface
    Icon {
        anchors.centerIn: parent
        text: parent.icon
        size: parent.iconSize
        color: parent.iconColor
    }
}
