import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

// The resting pill while media plays: art, time, equalizer.
// Hovering opens the dashboard (IdleView) instead, which has the full media card.
View {
    id: v
    property real restWidth: Theme.idleWidth   // set by Island to the date/time pill's width
    wantW: restWidth + Theme.mediaExtraWidth
    wantH: Theme.restHeight

    SystemClock { id: mediaClock; precision: SystemClock.Minutes }

    Art {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        size: 18
        radius: 5
    }
    // The island is the only clock, so keep the time visible while playing.
    Label {
        anchors.centerIn: parent
        text: Qt.formatDateTime(mediaClock.date, "h:mm AP")
        font.weight: Font.DemiBold
    }
    Bars {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        playing: Media.playing
        scale: 0.85
    }

    component Art: Rectangle {
        property real size: 20
        implicitWidth: size
        implicitHeight: size
        width: size
        height: size
        color: Theme.surface
        clip: true
        Image {
            anchors.fill: parent
            source: Media.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 128
            sourceSize.height: 128
            visible: status === Image.Ready
        }
        Icon {
            anchors.centerIn: parent
            text: Theme.icons.music
            size: parent.size * 0.55
            color: Theme.fgDim
            visible: Media.artUrl === ""
        }
    }

    component Bars: Row {
        id: bars
        property bool playing: false
        spacing: 2
        height: 14
        Repeater {
            model: 4
            Rectangle {
                required property int index
                width: 3
                radius: 1.5
                anchors.bottom: parent.bottom
                color: Theme.accent
                height: 4
                SequentialAnimation on height {
                    running: bars.playing
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation { to: 6 + (index * 5) % 9; duration: 260 + index * 70; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 14 - (index * 3) % 7; duration: 220 + index * 50; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 4; duration: 240 + index * 60; easing.type: Easing.InOutSine }
                }
            }
        }
    }
}
