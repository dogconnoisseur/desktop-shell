import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

// Resting pill while a timer runs: what it's for, the time left, the clock, and a thin
// progress line along the bottom. Hover opens the dashboard, whose timer card has the controls.
View {
    id: v
    property real restWidth: Theme.idleWidth
    wantW: Math.max(restWidth + Theme.mediaExtraWidth, line.implicitWidth + 44)
    wantH: Theme.restHeight

    Row {
        id: line
        anchors.horizontalCenter: parent.horizontalCenter
        y: (Theme.restHeight - height) / 2 - 1
        spacing: 8
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            text: Theme.icons.timer
            size: 15
            color: Qt.lighter(Theme.accent, 1.45)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Countdown.label + (Countdown.paused ? " · paused" : "")
            color: Theme.fgDim
            width: Math.min(implicitWidth, 170)
            elide: Text.ElideRight
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Countdown.clock(Countdown.left)
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        // The clock stays visible while a timer runs
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 12
            color: Qt.rgba(1, 1, 1, 0.18)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, "h:mm AP")
            font.weight: Font.DemiBold
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    // Progress along the bottom edge
    Rectangle {
        x: 18
        y: Theme.restHeight - 5
        width: v.width - 36
        height: 2
        radius: 1
        color: Theme.fgFaint
        Rectangle {
            height: parent.height
            radius: 1
            width: parent.width * Countdown.progress
            color: Qt.lighter(Theme.accent, 1.45)
            Behavior on width { NumberAnimation { duration: 400 } }
        }
    }
}
