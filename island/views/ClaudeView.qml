import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

// The island while an AI agent works (Claude Code, Antigravity): its spinner and what it's doing.
// Hovering opens the dashboard, which has a card for it.
View {
    id: v
    property real restWidth: Theme.idleWidth
    readonly property bool waiting: Claude.state === "waiting"
    // Hugs its contents (never narrower than the resting pill), so short phrases don't float
    wantW: Math.min(400, Math.max(restWidth, line.implicitWidth + 32))
    wantH: Theme.restHeight

    Row {
        id: line
        anchors.horizontalCenter: parent.horizontalCenter
        y: (Theme.restHeight - height) / 2
        spacing: 8

        // Fixed box (with a little more room after it than between the other parts) so the changing spinner characters (from fonts of different heights)
        // never shift the row; the glyphs sit a little high, hence the offset.
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 16       // the spinner centred in it: 2 px more each side
            height: 14
            Text {
                id: spark
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1.5
                text: Claude.spark
                color: Theme.icon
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
        // As in the terminal: what it's doing in the spinner's colour, then how long, dimmed.
        // While thinking, a highlight steps along the words a letter at a time, right to left,
        // like Claude Code's shimmer: a white core three letters wide with fainter steps either
        // side, each whole letter one colour (never a letter cut in half). While a tool runs, the
        // whole label flashes instead, also as in the terminal. The sweep starts and ends past
        // the text's edges (no jump mid-word), and fades in and out with thinking.
        // Stepped, ~7 redraws a second, not every frame.
        Label {
            id: shimmer
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            textFormat: Text.StyledText
            // A deeper lavender than the spinner's, so the white highlight stands out, as in the
            // terminal (halfway between the theme's accent and its light accent)
            color: Qt.rgba((Theme.accent.r + Theme.accentLight.r) / 2, (Theme.accent.g + Theme.accentLight.g) / 2,
                           (Theme.accent.b + Theme.accentLight.b) / 2, 1)
            font.weight: v.waiting ? Font.DemiBold : Font.Normal

            readonly property string plain: Claude.label
            readonly property bool moving: Claude.state === "thinking" && v.visible
            readonly property real radius: 3          // letters either side of the highlight it reaches
            // The highlight's centre, in letters. It runs right to left, from past the end
            property real pos: plain.length + radius
            // 0..1: fades the highlight in and out with thinking
            property real strength: moving ? 1 : 0
            Behavior on strength { NumberAnimation { duration: 400; easing.type: Easing.InOutSine } }
            readonly property bool lit: strength > 0.01
            onMovingChanged: if (moving && !lit) pos = plain.length + radius   // a fresh sweep from the end

            // While a tool runs, as in the terminal: no sweep, the whole label flashes instead
            readonly property bool flashing: Claude.state === "working" && v.visible
            property bool flashOn: false
            onFlashingChanged: flashOn = false
            Timer {
                running: shimmer.flashing
                interval: 500
                repeat: true
                onTriggered: shimmer.flashOn = !shimmer.flashOn
            }

            Timer {
                running: shimmer.lit
                interval: 150
                repeat: true
                onTriggered: shimmer.pos = shimmer.pos < -shimmer.radius
                    ? shimmer.plain.length + shimmer.radius : shimmer.pos - 1
            }

            function esc(c) { return c === "&" ? "&amp;" : c === "<" ? "&lt;" : c === ">" ? "&gt;" : c }
            function hex(c) { return "#" + [c.r, c.g, c.b].map(x => Math.round(x * 255).toString(16).padStart(2, "0")).join("") }
            text: {
                const flash = flashing && flashOn ? 0.7 : 0
                if (!lit && flash === 0) return plain.replace(/[&<>]/g, esc)   // plain, escaped
                const base = color, chars = [...plain]
                let out = ""
                for (let i = 0; i < chars.length; i++) {
                    const d = Math.abs(i - pos)
                    // Hard steps, as in the terminal: a white core three letters wide, then two
                    // fainter steps either side
                    const w = Math.max(flash, strength * (d <= 1 ? 1 : d === 2 ? 0.6 : d === 3 ? 0.3 : 0))
                    const ch = esc(chars[i])
                    out += w < 0.04 ? ch
                        : `<font color="${hex(Qt.rgba(base.r + (1 - base.r) * w, base.g + (1 - base.g) * w, base.b + (1 - base.b) * w, 1))}">${ch}</font>`
                }
                return out
            }
        }
        Label {
            visible: !v.waiting && Claude.elapsed > 0
            anchors.verticalCenter: parent.verticalCenter
            text: "(" + Claude.fmt(Claude.elapsed) + ")"
            color: Theme.fgDim
        }
        // The clock stays visible while Claude works
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 12
            color: Qt.rgba(1, 1, 1, 0.18)
        }
        RestTime { anchors.verticalCenter: parent.verticalCenter; time: clock.date }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

}
