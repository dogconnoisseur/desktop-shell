import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

// The island while Claude Code is working: a spinning ✻ and what it's doing right now.
// Hovering opens the dashboard, which has a Claude card.
View {
    id: v
    property real restWidth: Theme.idleWidth
    readonly property bool waiting: Claude.state === "waiting"
    wantW: Math.min(400, Math.max(restWidth + Theme.mediaExtraWidth, line.implicitWidth + 44))
    wantH: Theme.restHeight

    Row {
        id: line
        anchors.horizontalCenter: parent.horizontalCenter
        y: (Theme.restHeight - height) / 2
        spacing: 8

        // Fixed box so the changing spinner characters (from fonts of different heights)
        // never shift the row; the glyphs sit a little high, hence the offset.
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 12
            height: 14
            Text {
                id: spark
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1.5
                text: Claude.spark
                color: Qt.lighter(Theme.accent, 1.45)
                font.pixelSize: 14
                // Pulse 3 times when it starts waiting, then once every 10 s: a pulse redraws
                // every frame (~10% CPU), too much to keep up while you're away
                SequentialAnimation on opacity {
                    id: pulse
                    running: false
                    loops: 3
                    NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                }
                Connections {
                    target: v
                    function onWaitingChanged() { if (v.waiting) { pulse.loops = 3; pulse.restart() } else { pulse.stop(); spark.opacity = 1 } }
                }
                Timer {
                    running: v.waiting
                    interval: 10000
                    repeat: true
                    onTriggered: { pulse.loops = 1; pulse.restart() }
                }
            }
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            text: Claude.label
            color: v.waiting ? Qt.lighter(Theme.accent, 1.45) : Claude.state === "thinking" ? Theme.fgDim : Theme.fg
            font.weight: v.waiting ? Font.DemiBold : Font.Normal
        }
        // The clock stays visible while Claude works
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

}
