import QtQuick
import qs.config

// Base for island views: content pinned to the top centre of the pill, faded out and in.
// Pinned to the top (not centred) so that while the pill springs to a new size the
// content stays put and is clipped by the pill's edge instead of jumping around.
Item {
    id: base
    property bool shown: false
    property bool expanded: false
    property real wantW: 140
    property real wantH: Theme.restHeight
    property real cornerRadius: -1   // -1: the pill picks (round when short, the windows' corners when open)

    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    transformOrigin: Item.Top
    width: wantW
    height: wantH
    opacity: 0
    scale: shown ? 1 : 0.9
    visible: opacity > 0.01
    enabled: shown
    // Staggered: the old view fades out quickly and the new one only then fades in, so two
    // views' text never overlap mid-change (it read as a ghosted smear). Run by hand when
    // `shown` changes rather than as a Behavior, so each way always gets its own timing.
    Component.onCompleted: opacity = shown ? 1 : 0
    onShownChanged: fade.restart()
    SequentialAnimation {
        id: fade
        PauseAnimation { duration: base.shown ? Theme.motionFast * 0.5 : 0 }
        NumberAnimation {
            target: base
            property: "opacity"
            to: base.shown ? 1 : 0
            duration: base.shown ? Theme.motionFast : Theme.motionFast * 0.5
            easing.type: Theme.ease
        }
    }
    Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
}
