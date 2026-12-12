import QtQuick
import qs.config
import qs.components

// The one in use, on a card or a picture: a white tick on a dark disc, so it reads on any
// colour under it. The accent is kept for what's on (switches, sliders).
Rectangle {
    property int size: 20
    property bool busy: false        // being applied: faint until it's done
    width: size; height: size; radius: size / 2
    color: Qt.rgba(0, 0, 0, 0.55)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.2)
    opacity: busy ? 0.5 : 1
    Icon { anchors.centerIn: parent; text: Theme.icons.check; size: Theme.iconSmall; color: "white" }
}
