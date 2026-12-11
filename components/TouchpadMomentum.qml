import QtQuick

// Touchpad scrolling that coasts: lift your fingers mid-swipe and the list glides on and slows
// down, as GTK and browsers do, instead of stopping dead. Put it straight inside a Flickable,
// ListView or GridView:  TouchpadMomentum {}
//
// A view takes wheel events before anything inside it can see them, and scrolls a touchpad swipe
// without any speed of its own to coast on. So this lays itself over the view (a sibling of its
// content, above it) and takes the touchpad's scrolling first: it moves the view itself, keeps a
// running speed, and when the fingers lift (a last event with nothing in it, or a pause) it
// flicks the view at that speed. A mouse wheel (steps, no pixels) and sideways swipes pass on
// to the view as before, and so do clicks: it only listens to the wheel.
//
// Cheap per event: a touchpad sends one about every 8 ms, faster than the screen draws. Events
// only add up how far to go; the view moves once a frame. The speed is a running average,
// no list of samples.
MouseArea {
    id: momentum

    // Declared in a view, an item lands on the view's content item: the view is its parent's
    // parent (or, for a ListView or GridView, sometimes the parent itself)
    property Flickable view: null
    acceptedButtons: Qt.NoButton
    z: 1000

    readonly property real minSpeed: 120      // px/s: slower than this, it just stops
    readonly property real smoothing: 40      // ms: how quickly the speed follows the fingers
    property real pending: 0                  // px still to scroll, applied on the next frame
    property real speed: 0                    // px/s the content is moving (contentY going up: +)
    property real lastTime: 0                 // ms, the last event
    property bool swiping: false
    // Moving the view itself just now: a view that animates its contentY (for keys) turns that
    // off meanwhile, or each move would lag behind and the animation would stop the coasting
    readonly property bool active: swiping || frame.running

    Component.onCompleted: {
        const isView = it => it && typeof it.flick === "function" && it.contentItem !== undefined
        view = isView(parent?.parent) ? parent.parent : isView(parent) ? parent : null
        if (!view) { console.warn("TouchpadMomentum: not straight inside a Flickable, ListView or GridView:", parent); return }
        // Over the view itself, not on its content: it doesn't scroll away with what it scrolls
        parent = view
        anchors.fill = view
    }

    // Once a frame while there's scrolling to do: one move, one layout
    FrameAnimation { id: frame; running: false; onTriggered: momentum.apply() }
    function apply() {
        frame.running = false
        if (!pending) return
        const v = view
        const top = v.originY - v.topMargin
        const bottom = Math.max(top, v.originY + v.contentHeight + v.bottomMargin - v.height)
        v.contentY = Math.max(top, Math.min(bottom, v.contentY + pending))
        pending = 0
    }

    // The swipe is over: lifted is the touchpad's own word for it (its last, empty event), else a
    // pause, which could also be fingers resting, and coasts all the same
    function coast(lifted) {
        liftTimer.stop()
        if (!swiping) return
        // Lifted after holding still a moment: the fingers had stopped, nothing to coast on
        const idle = Date.now() - lastTime
        const s = lifted && idle > 60 ? 0 : speed
        speed = 0
        apply()   // the last move first (still active: no animation), as moving the view stops a flick
        swiping = false
        if (Math.abs(s) < minSpeed) return
        const max = view.maximumFlickVelocity
        // flick() takes the content's speed: contentY going up is the content moving up, the other sign
        view.flick(0, -Math.max(-max, Math.min(max, s)))
    }

    onWheel: w => scroll(w)
    function scroll(w) {
        const dy = w.pixelDelta.y, dx = w.pixelDelta.x
        if (!view || !view.interactive) { w.accepted = false; return }
        // The fingers lifted: the touchpad's last event carries no movement
        if (dy === 0 && dx === 0 && w.angleDelta.y === 0) { if (swiping) coast(true); else w.accepted = false; return }
        // A mouse wheel, or a sideways swipe: the view's own business
        if (dy === 0 || Math.abs(dx) > Math.abs(dy)) { w.accepted = false; return }
        if (view.flicking) view.cancelFlick()
        const now = Date.now()
        // Running speed: each event pulls it toward this one's, more so the longer since the last
        const dt = swiping ? Math.max(1, now - lastTime) : 8
        const k = 1 - Math.exp(-dt / smoothing)
        speed = swiping ? speed + (-dy * 1000 / dt - speed) * k : -dy * 1000 / dt
        lastTime = now
        swiping = true
        pending -= dy
        frame.running = true
        liftTimer.restart()
    }
    // No stop event (some touchpads): a pause means the swipe is over
    Timer { id: liftTimer; interval: 50; onTriggered: momentum.coast(false) }
}
