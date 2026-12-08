import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Daylight: today's arc from sunrise to sunset with the sun on it, and how much light is left
// (or, after dark, when it comes back). Sunrise and sunset come with the forecast (Weather), so
// no fetch of its own; the sun moves every 5 minutes, a degree or so, one small redraw.
Gadget {
    id: day
    key: "daylight"
    w: 236
    h: 92

    // Minutes after midnight, every 5 minutes
    property int nowM: { const t = new Date(); return t.getHours() * 60 + t.getMinutes() }
    Timer { interval: 300000; running: true; repeat: true; onTriggered: { const t = new Date(); day.nowM = t.getHours() * 60 + t.getMinutes() } }

    readonly property bool known: Weather.sunrise >= 0 && Weather.sunset > Weather.sunrise
    readonly property bool up: known && nowM >= Weather.sunrise && nowM < Weather.sunset
    // 0 at sunrise, 1 at sunset
    readonly property real progress: known ? Math.max(0, Math.min(1, (nowM - Weather.sunrise) / (Weather.sunset - Weather.sunrise))) : 0

    function clock(mins) { return Qt.formatTime(new Date(2000, 0, 1, Math.floor(mins / 60), mins % 60), Config.timeFormat) }
    function span(mins) { const h = Math.floor(mins / 60), m = mins % 60; return (h ? h + "h " : "") + m + "m" }

    ColumnLayout {
        anchors.fill: parent
        visible: day.known
        spacing: 8

        // The arc: the day's path in a faint line, the part behind the sun in the accent
        Canvas {
            id: arc
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            readonly property real p: day.progress
            readonly property bool up: day.up
            onPChanged: requestPaint()
            onUpChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const g = getContext("2d")
                g.reset()
                const cx = width / 2, cy = height - 2, rx = width / 2 - 8, ry = height - 10
                const at = t => [cx - rx * Math.cos(Math.PI * t), cy - ry * Math.sin(Math.PI * t)]
                const path = (a, b) => { g.beginPath(); for (let i = 0; i <= 40; i++) { const q = at(a + (b - a) * i / 40); i ? g.lineTo(q[0], q[1]) : g.moveTo(q[0], q[1]) } }
                g.lineWidth = 2
                g.lineCap = "round"
                g.strokeStyle = Theme.fill
                path(0, 1); g.stroke()
                // The horizon
                g.beginPath(); g.moveTo(0, cy); g.lineTo(width, cy); g.strokeStyle = Theme.hairline; g.lineWidth = 1; g.stroke()
                if (!up) return
                g.lineWidth = 2
                g.strokeStyle = Theme.accent
                path(0, p); g.stroke()
                const s = at(p)
                g.beginPath(); g.arc(s[0], s[1], 6, 0, 2 * Math.PI); g.fillStyle = Theme.accentLight; g.fill()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Icon {
                text: day.up ? "\u{F059B}" : "\u{F059C}"      // the sun going down / coming up
                size: Theme.iconMedium
                color: Theme.accentLight
            }
            Label {
                text: day.up ? "Sunset " + day.clock(Weather.sunset) : "Sunrise " + day.clock(Weather.sunrise)
                font.weight: Font.DemiBold
                font.pixelSize: Theme.fontLabel
            }
            Item { Layout.fillWidth: true }
            Label {
                text: day.up ? day.span(Weather.sunset - day.nowM) + " of light left"
                    : "light in " + day.span(((Weather.sunrise - day.nowM) % 1440 + 1440) % 1440)
                color: Theme.fgDim
                font.pixelSize: Theme.fontSmall
            }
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
