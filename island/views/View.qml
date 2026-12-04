import QtQuick
import qs.config

// Base for island views: content pinned to the top centre of the pill, crossfaded in/out.
// Pinned to the top (not centred) so that while the pill springs to a new size the
// content stays put and is clipped by the pill's edge instead of jumping around.
Item {
    property bool shown: false
    property bool expanded: false
    property real wantW: 140
    property real wantH: Theme.restHeight
    property real cornerRadius: -1   // -1: the pill picks (half its height, capped)

    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    transformOrigin: Item.Top
    width: wantW
    height: wantH
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.9
    visible: opacity > 0.01
    enabled: shown
    Behavior on opacity { NumberAnimation { duration: Theme.fadeMs } }
    Behavior on scale { NumberAnimation { duration: Theme.fadeMs; easing.type: Easing.OutCubic } }
}
