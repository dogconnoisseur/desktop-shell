import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

// Resting pill while a timer runs: a ring that empties as it runs (as in the split island's
// bubble), what it's for, the time left and the clock. Hover opens the dashboard, whose timer
// card has the controls.
View {
    id: v
    property real restWidth: Theme.idleWidth
    wantW: Math.max(restWidth + Theme.mediaExtraWidth, line.implicitWidth + 52)
    wantH: Theme.restHeight

    Row {
        id: line
        anchors.horizontalCenter: parent.horizontalCenter
        y: (Theme.restHeight - height) / 2
        spacing: 10
        Canvas {
            id: ring
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16
            readonly property real remaining: 1 - Countdown.progress
            readonly property bool paused: Countdown.paused
            onRemainingChanged: requestPaint()
            onPausedChanged: requestPaint()
            onPaint: {
                const c = getContext("2d")
                c.reset()
                c.lineWidth = 2.5
                c.lineCap = "round"
                c.strokeStyle = Theme.fgFaint
                c.beginPath(); c.arc(8, 8, 6.25, 0, 2 * Math.PI); c.stroke()
                c.strokeStyle = paused ? Theme.fgDim : Theme.accentLight
                c.beginPath(); c.arc(8, 8, 6.25, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.max(0.001, remaining)); c.stroke()
            }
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
            text: Qt.formatDateTime(clock.date, Config.timeFormat)
            font.weight: Font.DemiBold
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
