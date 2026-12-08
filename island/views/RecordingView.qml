import QtQuick
import qs.config
import qs.services
import qs.components

// Resting pill while recording: pulsing red dot, elapsed time, stop button.
// Same size as the playing pill. Clicking anywhere on it stops the recording.
View {
    id: v
    property real restWidth: Theme.idleWidth   // set by Island to the date/time pill's width
    wantW: restWidth + Theme.mediaExtraWidth
    wantH: Theme.restHeight

    Rectangle {
        id: dot
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        width: 9
        height: 9
        radius: 4.5
        color: Theme.red
        SequentialAnimation on opacity {
            running: v.shown
            loops: Animation.Infinite
            NumberAnimation { to: 0.35; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
            NumberAnimation { to: 1; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
        }
    }

    Label {
        anchors.centerIn: parent
        text: Recorder.fmt(Recorder.elapsed)
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }   // digits don't jiggle as they change
    }

    // Stop button: a small rounded square
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        width: 10
        height: 10
        radius: 2.5
        color: stopArea.containsMouse ? Theme.fg : Theme.fgDim
    }

    MouseArea {
        id: stopArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Recorder.stop()
    }
}
