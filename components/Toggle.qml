import QtQuick
import qs.config

// An on/off switch
Rectangle {
    id: t
    property bool on: false
    signal toggled()
    implicitWidth: 38; implicitHeight: 22; radius: 11
    color: on ? Theme.accent : Theme.track
    Behavior on color { ColorAnimation { duration: Theme.motionFast } }
    Rectangle {
        width: 18; height: 18; radius: 9; y: 2
        x: t.on ? parent.width - width - 2 : 2
        color: "white"
        Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.toggled() }
}
