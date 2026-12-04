import QtQuick
import Quickshell

// A round analog clock in the Claude-spinner lavender (#ded5ff): pale rim and face, dark
// violet hands and marks, a ticking violet second hand, under a glass dome.
Gadget {
    id: c
    key: "clock"
    w: 168
    h: 168

    SystemClock { id: clk; precision: SystemClock.Seconds }
    readonly property int hh: clk.hours
    readonly property int mm: clk.minutes
    readonly property int ss: clk.seconds
    readonly property real cx: w / 2

    Canvas {
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d"), w = width, r = w / 2
            ctx.reset()
            const rim = ctx.createLinearGradient(0, 0, 0, w)
            rim.addColorStop(0, "#f4f0ff"); rim.addColorStop(0.45, "#c9bcfb"); rim.addColorStop(1, "#8b74e8")
            ctx.beginPath(); ctx.arc(r, r, r - 1, 0, 2 * Math.PI); ctx.fillStyle = rim; ctx.fill()
            const face = ctx.createRadialGradient(r, r * 0.7, r * 0.05, r, r, r * 0.92)
            face.addColorStop(0, "#ebe5ff"); face.addColorStop(1, "#c4b6fa")
            ctx.beginPath(); ctx.arc(r, r, r - 7, 0, 2 * Math.PI); ctx.fillStyle = face; ctx.fill()
            ctx.translate(r, r)
            for (let i = 0; i < 60; i++) {
                const big = i % 15 === 0, hour = i % 5 === 0
                ctx.beginPath()
                ctx.moveTo(0, -(r - 14))
                ctx.lineTo(0, -(r - 14 - (big ? 13 : hour ? 8 : 3)))
                ctx.lineWidth = big ? 3.2 : hour ? 2 : 1
                ctx.lineCap = "round"
                ctx.strokeStyle = hour ? "#3b2f73" : "rgba(59, 47, 115, 0.4)"
                ctx.stroke()
                ctx.rotate(Math.PI / 30)
            }
        }
    }

    ClockHand { center: c.cx; angle: (c.hh % 12 + c.mm / 60) * 30; len: 44; tail: 6; thick: 5; color: "#3b2f73" }
    ClockHand { center: c.cx; angle: (c.mm + c.ss / 60) * 6; len: 62; tail: 7; thick: 3.5; color: "#3b2f73" }
    ClockHand {
        center: c.cx
        len: 72; tail: 14; thick: 1.6; color: "#8b6cf6"; shadow: false
        angle: c.ss * 6
        Behavior on angle { RotationAnimation { duration: 200; direction: RotationAnimation.Clockwise; easing.type: Easing.OutBack } }
    }
    Rectangle {
        width: 9; height: 9; radius: 4.5
        x: c.cx - 4.5; y: c.cx - 4.5
        color: "#8b6cf6"
        border.width: 2
        border.color: "#3b2f73"
    }

    // Glass dome highlight over the hands
    Canvas {
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d"), w = width
            ctx.reset()
            const g = ctx.createLinearGradient(0, w * 0.06, 0, w * 0.5)
            g.addColorStop(0, "rgba(255, 255, 255, 0.6)"); g.addColorStop(1, "rgba(255, 255, 255, 0)")
            ctx.beginPath(); ctx.ellipse(w * 0.16, w * 0.06, w * 0.68, w * 0.46); ctx.fillStyle = g; ctx.fill()
        }
    }
}
