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

    // Level-meter bars while playing: each follows its own smooth wave, updated 15 times a
    // second. Any animation redrawn every frame costs ~10% CPU here (60 redraws a second);
    // smooth motion at 15 still reads as fluid, for about a quarter of that.
    component Bars: Row {
        id: bars
        property bool playing: false
        property real t: 0
        spacing: 2
        height: 14
        Timer {
            running: bars.playing
            interval: 66
            repeat: true
            onTriggered: bars.t += interval / 1000
            onRunningChanged: if (!running) bars.t = 0
        }
        Repeater {
            model: 4
            Rectangle {
                required property int index
                // Two waves per bar at unrelated speeds, so it never looks like a loop
                readonly property real wave: bars.playing
                    ? 0.6 * Math.sin(bars.t * [4.1, 5.3, 3.7, 4.7][index] + index * 1.7)
                      + 0.4 * Math.sin(bars.t * [7.9, 6.1, 8.7, 7.3][index] + index * 0.9)
                    : -1
                width: 3
                radius: 1.5
                anchors.bottom: parent.bottom
                color: Theme.accent
                height: 4 + 5 * (wave + 1)          // 4 to 14
            }
        }
    }
}
