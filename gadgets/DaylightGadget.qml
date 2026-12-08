import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Daylight: today as an arc over the horizon, sunrise at the left end and sunset at the right.
// The path the sun has travelled glows in the accent, the rest is dotted, and inside the arc is
// what matters: how much light is left (after dark, when it comes back). Sunrise and sunset come
// with the forecast (Weather), so no fetch of its own; the sun moves every 5 minutes, one small
// redraw.
Gadget {
    id: day
    key: "daylight"
    w: 236
    h: 138

    // Minutes after midnight, every 5 minutes
    property int nowM: { const t = new Date(); return t.getHours() * 60 + t.getMinutes() }
    Timer { interval: 300000; running: true; repeat: true; onTriggered: { const t = new Date(); day.nowM = t.getHours() * 60 + t.getMinutes() } }

    readonly property bool known: Weather.sunrise >= 0 && Weather.sunset > Weather.sunrise
    readonly property bool up: known && nowM >= Weather.sunrise && nowM < Weather.sunset
    // 0 at sunrise, 1 at sunset
    readonly property real progress: known ? Math.max(0, Math.min(1, (nowM - Weather.sunrise) / (Weather.sunset - Weather.sunrise))) : 0
    readonly property int remaining: up ? Weather.sunset - nowM : ((Weather.sunrise - nowM) % 1440 + 1440) % 1440

    function clock(mins) { return Qt.formatTime(new Date(2000, 0, 1, Math.floor(mins / 60), mins % 60), Config.timeFormat) }
    function span(mins) { const h = Math.floor(mins / 60), m = mins % 60; return h ? h + "h " + m + "m" : m + "m" }

    // ---- header ----
    RowLayout {
        id: head
        width: parent.width
        spacing: 8
        Icon { text: "\u{F0599}"; size: Theme.iconMedium; color: Theme.icon }   // the sun
        Label { Layout.fillWidth: true; text: "Daylight"; font.weight: Font.DemiBold }
        Label {
            Layout.rightMargin: 26   // the × on hover
            visible: day.known
            text: day.span(Weather.sunset - Weather.sunrise) + " of day"
            color: Theme.fgDim
            font.pixelSize: Theme.fontSmall
        }
    }

    // ---- the sky ----
    Item {
        id: sky
        anchors { top: head.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: day.known

        Canvas {
            id: arc
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: parent.height - 16        // room for the times under the horizon
            readonly property real p: day.progress
            readonly property bool up: day.up
            onPChanged: requestPaint()
            onUpChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const g = getContext("2d")
                g.reset()
                const cx = width / 2, cy = height - 1, rx = width / 2 - 10, ry = height - 12
                const at = t => [cx - rx * Math.cos(Math.PI * t), cy - ry * Math.sin(Math.PI * t)]
                const trace = (a, b) => { for (let i = 0; i <= 48; i++) { const q = at(a + (b - a) * i / 48); i ? g.lineTo(q[0], q[1]) : g.moveTo(q[0], q[1]) } }

                // The horizon
                g.beginPath(); g.moveTo(0, cy); g.lineTo(width, cy)
                g.strokeStyle = Theme.hairline; g.lineWidth = 1; g.stroke()

                // The path still ahead (all of it, after dark), dotted
                g.fillStyle = up ? Theme.fgMuted : Theme.fill
                for (let i = 0; i <= 30; i++) {
                    const t = i / 30
                    if (up && t <= p) continue
                    const q = at(t)
                    g.beginPath(); g.arc(q[0], q[1], 1.3, 0, 2 * Math.PI); g.fill()
                }
                if (!up) return

                // What the sun has crossed: a soft glow under it, then the line
                g.beginPath(); g.moveTo(at(0)[0], cy); trace(0, p); g.lineTo(at(p)[0], cy); g.closePath()
                const glow = g.createLinearGradient(0, cy - ry, 0, cy)
                glow.addColorStop(0, Qt.alpha(Theme.accent, 0.28))
                glow.addColorStop(1, Qt.alpha(Theme.accent, 0))
                g.fillStyle = glow; g.fill()
                g.beginPath(); trace(0, p)
                g.strokeStyle = Theme.accent; g.lineWidth = 2.5; g.lineCap = "round"; g.stroke()

                // The sun, with a halo
                const s = at(p)
                const halo = g.createRadialGradient(s[0], s[1], 0, s[0], s[1], 16)
                halo.addColorStop(0, Qt.alpha(Theme.accentLight, 0.45))
                halo.addColorStop(1, Qt.alpha(Theme.accentLight, 0))
                g.fillStyle = halo
                g.beginPath(); g.arc(s[0], s[1], 16, 0, 2 * Math.PI); g.fill()
                g.fillStyle = Theme.accentLight
                g.beginPath(); g.arc(s[0], s[1], 5.5, 0, 2 * Math.PI); g.fill()
            }
        }

        // Inside the arc: the light left, or when it's back
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: arc.bottom; bottomMargin: 6 }
            spacing: -2
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: day.span(day.remaining)
                font.pixelSize: Theme.fontHeading
                font.weight: Font.DemiBold
                color: day.up ? Theme.fg : Theme.fgSoft
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: day.up ? "of light left" : "until sunrise"
                color: Theme.fgDim
                font.pixelSize: Theme.fontSmall
            }
        }

        // Sunrise and sunset, under the ends of the horizon
        Label {
            anchors { left: parent.left; bottom: parent.bottom }
            text: day.clock(Weather.sunrise)
            color: day.up ? Theme.fgMuted : Theme.fgSoft
            font.pixelSize: Theme.fontCaption
        }
        Label {
            anchors { right: parent.right; bottom: parent.bottom }
            text: day.clock(Weather.sunset)
            color: day.up ? Theme.fgSoft : Theme.fgMuted
            font.pixelSize: Theme.fontCaption
        }
    }

    Label {
        anchors.centerIn: parent
        visible: !day.known
        text: Weather.failed ? "Daylight unavailable" : "Loading…"
        color: Theme.fgDim
        font.pixelSize: Theme.fontLabel
    }
}
