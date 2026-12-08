import QtQuick
import qs.config

// A Nerd Font glyph.
Text {
    property real size: Theme.iconMedium
    font.family: Theme.iconFont
    font.pixelSize: size
    color: Theme.icon
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
}
