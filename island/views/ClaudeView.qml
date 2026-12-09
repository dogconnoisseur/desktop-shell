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
    wantW: Math.min(400, Math.max(restWidth, line.implicitWidth + 20))
    wantH: Theme.restHeight

    Row {
        id: line
        anchors.horizontalCenter: parent.horizontalCenter
        y: (Theme.restHeight - height) / 2
        spacing: 8

        // Fixed box so the changing spinner characters (from fonts of different heights) never
        // shift the row; the glyphs sit a little high, hence the offset.
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 14       // the spinner centred in it: a little room either side
            height: 14
            Text {
                id: spark
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1.5
                text: Claude.spark
                color: Theme.icon
                font.pixelSize: Theme.iconMedium
                // Pulse 3 times when it starts waiting, then once every 10 s: a pulse redraws
                // every frame (~10% CPU), too much to keep up while you're away
                SequentialAnimation on opacity {
                    id: pulse
                    running: false
                    loops: 3
                    NumberAnimation { to: 0.35; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
                    NumberAnimation { to: 1; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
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
        // like Claude Code's shimmer, but one flat lighter band three letters wide, each whole
        // letter one colour (never a letter cut in half). While a tool runs, the whole label
        // flashes instead, also as in the terminal. The sweep starts and ends past
        // the text's edges (no jump mid-word), and fades in and out with thinking.
        // Drawn cheaply: the label is laid out once; the highlight is lighter copies of it, each
        // seen through a window a whole number of letters wide (the font is monospaced), and a
        // step only moves the windows. Stepped, ~5 a second, not every frame.
        Label {
            id: shimmer
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            textFormat: Text.PlainText
            text: Claude.label
            // A deeper lavender than the spinner's, so the white highlight stands out, as in the
            // terminal (halfway between the theme's accent and its light accent)
            color: Qt.rgba((Theme.accent.r + Theme.accentLight.r) / 2, (Theme.accent.g + Theme.accentLight.g) / 2,
                           (Theme.accent.b + Theme.accentLight.b) / 2, 1)
            font.weight: v.waiting ? Font.DemiBold : Font.Normal

            // The label's colour lifted toward white by w (0..1)
            function lift(w) {
                const c = color
                return Qt.rgba(c.r + (1 - c.r) * w, c.g + (1 - c.g) * w, c.b + (1 - c.b) * w, 1)
            }
            FontMetrics { id: metrics; font: shimmer.font }
            readonly property real cw: metrics.advanceWidth("M")   // one letter

            readonly property int letters: [...text].length
            readonly property bool moving: Claude.state === "thinking" && v.visible && !Power.saving   // battery saver: still
            readonly property int radius: 1           // letters either side of the highlight's centre
            // The highlight's centre, in letters. It runs right to left, from past the end
            property int pos: letters + radius
            // 0..1: fades the highlight in and out with thinking
            property real strength: moving ? 1 : 0
            Behavior on strength { NumberAnimation { duration: Theme.motionSlow; easing.type: Theme.easeLoop } }
            readonly property bool lit: strength > 0.01
            onMovingChanged: if (moving && !lit) pos = letters + radius   // a fresh sweep from the end

            // While a tool runs, as in the terminal: no sweep, the whole label flashes instead
            readonly property bool flashing: Claude.state === "working" && v.visible && !Power.saving
            property bool flashOn: false
            onFlashingChanged: flashOn = false
            // Both step on the spinner's own ticks, so they change in the same redraw as it (each
            // redraw of the island costs about the same, whatever changed): the sweep about every
            // 150–200 ms, the flash about every 500 ms
            readonly property int tick: Claude.agentInfo.interval
            readonly property int sweepEvery: Math.max(1, Math.round(150 / tick))
            readonly property int flashEvery: Math.max(1, Math.round(500 / tick))
            property int ticks: 0
            Connections {
                target: Claude
                enabled: shimmer.lit || shimmer.flashing
                function onFrameChanged() {
                    const n = ++shimmer.ticks
                    if (shimmer.flashing && n % shimmer.flashEvery === 0) shimmer.flashOn = !shimmer.flashOn
                    if (shimmer.lit && n % shimmer.sweepEvery === 0)
                        shimmer.pos = shimmer.pos < -shimmer.radius ? shimmer.letters + shimmer.radius : shimmer.pos - 1
                }
            }

            // One flat band three letters wide, the label's colour 40% of the way to white (so
            // it follows the theme): a soft sheen, not a glint, and no gradient steps
            Repeater {
                model: [{ r: 1, w: 0.4 }]
                Item {
                    required property var modelData
                    visible: shimmer.lit
                    opacity: shimmer.strength
                    clip: true
                    x: Math.max(0, (shimmer.pos - modelData.r) * shimmer.cw)
                    width: Math.max(0, Math.min(shimmer.width, (shimmer.pos + modelData.r + 1) * shimmer.cw) - x)
                    height: shimmer.height
                    Label {
                        x: -parent.x
                        width: shimmer.width
                        textFormat: Text.PlainText
                        text: shimmer.text
                        font: shimmer.font
                        color: shimmer.lift(parent.modelData.w)
                    }
                }
            }
            // The flash: the whole label at once
            Label {
                visible: shimmer.flashing && shimmer.flashOn
                width: shimmer.width
                textFormat: Text.PlainText
                text: shimmer.text
                font: shimmer.font
                color: shimmer.lift(0.3)   // a soft pulse, not a white blink
            }
        }
        Label {
            visible: !v.waiting         // from "(0s)", so the pill doesn't grow a second in
            anchors.verticalCenter: parent.verticalCenter
            text: "(" + Claude.fmt(Claude.elapsed) + ")"
            color: Theme.fgDim
        }
        // The clock stays visible while Claude works
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 12
            color: Theme.track
        }
        RestTime { anchors.verticalCenter: parent.verticalCenter; time: clock.date }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

}
