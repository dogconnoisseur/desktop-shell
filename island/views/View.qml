import QtQuick
import qs.config

// Base for island views: fixed-size content centred in the pill, crossfaded in/out.
Item {
    property bool shown: false
    property bool expanded: false
    property real wantW: 140
    property real wantH: Theme.restHeight

    anchors.centerIn: parent
    width: wantW
    height: wantH
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.9
    visible: opacity > 0.01
    enabled: shown
    Behavior on opacity { NumberAnimation { duration: Theme.fadeMs } }
    Behavior on scale { NumberAnimation { duration: Theme.fadeMs; easing.type: Easing.OutCubic } }
}
