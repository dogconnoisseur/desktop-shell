import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

// The split island's second bubble: a short black pill beside the pill, showing the activity
// the pill isn't showing. Clicking it swaps it with the pill's activity.
// It splits off the pill like a drop of liquid: it pushes out of the pill's edge, joined to it
// by a neck (drawn by Island, from `gap` and `link`) that thins and snaps, then it settles
// with a bounce. Going, it's drawn back the same way and the neck grows as it merges.
Rectangle {
    id: b
    property bool shown: false
    // The kind shown, kept while it merges away so its content doesn't vanish first
    property string kind: ""
    readonly property string want: IslandState.bubbleActivity
    onWantChanged: if (want !== "") kind = want

    // Island places the bubble `gap` px right of the pill and draws the neck while `link` > 0
    // (1: thick, as it leaves the pill; 0: snapped)
    property real gap: 0
    property real link: 0
    readonly property real restGap: 6

    readonly property real size: Theme.restHeight
    readonly property Item content: ({ media: media, timer: timer, recording: rec, claude: claude, code: code, download: download, store: store })[kind] ?? null
    // A short pill even when it holds only an icon, never a circle
    width: Math.max(size * 1.8, (content ? content.implicitWidth : 0) + 28)
    height: size
    radius: size / 2
    color: "transparent"    // its black is drawn by Island, in one layer with the pill's and the neck
    Behavior on width { SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.3 } }

    transformOrigin: Item.Left
    scale: 0.45
    opacity: 0
    visible: opacity > 0.01

    onShownChanged: shown ? split() : merge()
    Component.onCompleted: { kind = want; if (shown) split() }
    function split() {
        mergeAnim.stop()
        // From wherever a merge got to, so a quick off-on doesn't jump
        if (opacity < 0.01) { gap = 0; scale = 0.45; link = 1 }
        splitAnim.restart()
    }
    function merge() { splitAnim.stop(); mergeAnim.restart() }

    SequentialAnimation {
        id: splitAnim
        // Pushes out of the pill, the neck stretching thin. Not faded in: it starts small, against
        // the pill's edge, and half-see-through over the neck it would show as a darker patch
        PropertyAction { target: b; property: "opacity"; value: 1 }
        ParallelAnimation {
            NumberAnimation { target: b; property: "gap"; to: 18; duration: 280; easing.type: Easing.OutCubic }
            NumberAnimation { target: b; property: "scale"; to: 1; duration: 280; easing.type: Easing.OutCubic }
            NumberAnimation { target: b; property: "link"; to: 0.3; duration: 280; easing.type: Easing.InQuad }
        }
        // Snaps, and springs back to its place
        ParallelAnimation {
            NumberAnimation { target: b; property: "link"; to: 0; duration: 70; easing.type: Easing.OutQuad }
            NumberAnimation { target: b; property: "gap"; to: b.restGap; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.6 }
        }
    }
    SequentialAnimation {
        id: mergeAnim
        // Drawn back in; the neck forms only once it's close, and the drop shrinks into the pill
        // (not faded: see splitAnim)
        ParallelAnimation {
            NumberAnimation { target: b; property: "gap"; to: 0; duration: 260; easing.type: Easing.InCubic }
            NumberAnimation { target: b; property: "scale"; to: 0.45; duration: 260; easing.type: Easing.InCubic }
            SequentialAnimation {
                PauseAnimation { duration: 110 }
                NumberAnimation { target: b; property: "link"; to: 1; duration: 150; easing.type: Easing.OutQuad }
            }
        }
        NumberAnimation { target: b; property: "scale"; to: 0; duration: 120; easing.type: Easing.InCubic }
        PropertyAction { target: b; property: "opacity"; value: 0 }
        PropertyAction { target: b; property: "link"; value: 0 }
    }

    // A nudge when the bubble's activity changes (a swap, or a new one taking its place)
    onKindChanged: if (shown) nudge.restart()
    SequentialAnimation {
        id: nudge
        NumberAnimation { target: inner; property: "scale"; to: 0.6; duration: 90; easing.type: Easing.InCubic }
        NumberAnimation { target: inner; property: "scale"; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
    }

    // Clickable when it can swap (not while Claude holds the pill), for Neovim's problems,
    // which opens the dashboard with their list, or for a download, which opens the folder
    readonly property bool clickable: IslandState.canSwap || kind === "code" || kind === "download" || kind === "store"
    HoverHandler { id: hover; cursorShape: b.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler {
        onTapped: b.kind === "code" ? IslandState.pinned = true
                : b.kind === "download" ? Downloads.openFolder()
                : b.kind === "store" ? Store.show()
                : IslandState.swapActivities()
    }
    // Slightly lighter under the pointer, so it reads as something to click
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "white"
        opacity: hover.hovered && b.clickable ? 0.08 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionQuick } }
    }

    Item {
        id: inner
        anchors.fill: parent

        // ---- music: the cover (or the site's icon) ----
        Item {
            id: media
            readonly property bool on: b.kind === "media"
            implicitWidth: 0
            anchors.centerIn: parent
            width: 20; height: 20
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusSmall
                color: Theme.surface
                clip: true
                visible: !siteIcon.visible
                Image {
                    anchors.fill: parent
                    source: media.on ? Media.artUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 64
                    sourceSize.height: 64
                }
                Icon {
                    anchors.centerIn: parent
                    text: Theme.icons.music
                    size: Theme.iconSmall
                    color: Theme.icon
                    visible: Media.artUrl === ""
                }
            }
            Image {
                id: siteIcon
                anchors.centerIn: parent
                width: 16; height: 16
                source: media.on ? Media.siteIcon : ""
                sourceSize.width: 32
                sourceSize.height: 32
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                asynchronous: true
                visible: status === Image.Ready
            }
        }

        // ---- a timer: a ring that fills as it runs, and the minutes left ----
        Row {
            id: timer
            readonly property bool on: b.kind === "timer"
            anchors.centerIn: parent
            spacing: 5
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Canvas {
                id: ring
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16
                readonly property real p: timer.on ? Countdown.progress : 0
                onPChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d")
                    c.reset()
                    c.lineWidth = 2.5
                    c.lineCap = "round"
                    c.strokeStyle = Theme.track
                    c.beginPath(); c.arc(8, 8, 6.25, 0, 2 * Math.PI); c.stroke()
                    c.strokeStyle = Countdown.paused ? Theme.fgDim : Theme.accentLight
                    c.beginPath(); c.arc(8, 8, 6.25, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.max(0.001, 1 - p)); c.stroke()
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: timer.on ? b.short(Countdown.left) : ""
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        // ---- recording: the pulsing red dot and how long ----
        Row {
            id: rec
            readonly property bool on: b.kind === "recording"
            anchors.centerIn: parent
            spacing: 6
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: Theme.red
                SequentialAnimation on opacity {
                    running: rec.on && b.shown
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
                    NumberAnimation { to: 1; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: rec.on ? Recorder.fmt(Recorder.elapsed) : ""
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        // ---- Claude: just the spinner ----
        Item {
            id: claude
            readonly property bool on: b.kind === "claude"
            implicitWidth: 0
            anchors.centerIn: parent
            width: 14; height: 16
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1.5
                text: claude.on ? Claude.spark : ""
                color: Claude.state === "waiting" ? Theme.orange : Theme.icon
                font.pixelSize: Theme.iconMedium
            }
        }

        // ---- a browser download: an arrow and how much has come (×2 with more than one) ----
        Row {
            id: download
            readonly property bool on: b.kind === "download"
            anchors.centerIn: parent
            spacing: 5
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.icons.download
                size: Theme.iconSmall
                SequentialAnimation on anchors.verticalCenterOffset {
                    running: download.on && b.shown
                    loops: Animation.Infinite
                    NumberAnimation { from: -1.5; to: 1.5; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
                    NumberAnimation { from: 1.5; to: -1.5; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: !download.on || !Downloads.current ? ""
                    : Downloads.size(Downloads.current.size) + (Downloads.active.length > 1 ? "  ×" + Downloads.active.length : "")
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        // ---- the Software app installing or removing: a package going in, and its name ----
        Row {
            id: store
            readonly property bool on: b.kind === "store"
            anchors.centerIn: parent
            spacing: 6
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.g(Store.job?.action === "remove" ? 0xF03D5 : 0xF03D4)   // a box, arrow in or out
                size: Theme.iconSmall
                SequentialAnimation on opacity {
                    running: store.on && b.shown
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.4; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
                    NumberAnimation { to: 1; duration: Theme.motionPulse; easing.type: Theme.easeLoop }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: store.on && Store.job ? Store.job.title : ""
                font.weight: Font.DemiBold
                width: Math.min(implicitWidth, 120)
                elide: Text.ElideRight
            }
        }

        // ---- Neovim's errors and warnings ----
        Row {
            id: code
            readonly property bool on: b.kind === "code"
            anchors.centerIn: parent
            spacing: 8
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Repeater {
                model: [
                    { n: Nvim.errors, icon: Theme.icons.diagError, color: Theme.red },
                    { n: Nvim.warnings, icon: Theme.icons.diagWarn, color: Theme.warning }
                ]
                Row {
                    required property var modelData
                    visible: modelData.n > 0
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.icon; size: Theme.iconSmall; color: parent.modelData.color }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.n; color: parent.modelData.color; font.weight: Font.DemiBold }
                }
            }
        }
    }

    // 1:05:00 → "1h5", 4:12 → "4m", under a minute → "42s"
    function short(s) {
        if (s >= 3600) return Math.floor(s / 3600) + "h" + Math.floor(s % 3600 / 60)
        if (s >= 60) return Math.ceil(s / 60) + "m"
        return s + "s"
    }
}
