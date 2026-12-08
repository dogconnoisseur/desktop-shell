import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.components

// The resting pill while media plays: the resting clock with the album cover in front of it
// (the website's icon when it plays in a browser), which pops out on pause. When a track starts,
// its title shows in place of the clock for a few seconds. Nothing moves all the time (that
// redraws the pill constantly) and there are no icons (they look clickable). Hovering opens the dashboard, which has the real controls.
View {
    id: v
    property real restWidth: Theme.idleWidth   // set by Island to the date/time pill's width
    // The resting pill's padding. From where the icon's slot is going, not where it is mid-way,
    // so the island springs once rather than chasing it.
    wantW: Math.max(Theme.idleWidth, (playingShown ? iconSlotW : 0) + textSwap.width + 32)
    readonly property int iconSlotW: 26   // icon + gap

    // ---- playing, as shown ----
    // Browsers flicker playing → paused → playing as a video starts: a pause counts once it
    // has lasted a moment, so the icon doesn't pop out and back in.
    property bool playingShown: false
    Component.onCompleted: playingShown = Media.playing
    Timer {
        id: pauseDelay
        interval: 600
        onTriggered: {
            v.playingShown = Media.playing
            if (!Media.playing && v.peeking) { v.peeking = false; peekTimer.stop(); swap.restart() }
        }
    }

    // ---- the title first, for a few seconds when a track starts or changes ----
    property bool peeking: false
    function peek() {
        if (!Media.playing || !Media.title) return
        peekTimer.restart()
        if (peeking) return            // already up: a late title just updates in place
        peeking = true
        // Arriving (the pill fading in from the resting clock): with the title already
        // there, not the clock first
        if (v.opacity < 0.5) { swap.stop(); showTitle = true; textSwap.opacity = 1 }
        else swap.restart()
    }
    Timer { id: peekTimer; interval: 4000; onTriggered: { v.peeking = false; swap.restart() } }
    Connections {
        target: Media
        function onTitleChanged() { v.peek() }
        function onPlayingChanged() {
            if (Media.playing) {
                pauseDelay.stop()
                v.playingShown = true
                v.peek()
            } else pauseDelay.restart()
        }
    }

    // One text at a time: the old fades out, the pill resizes, then the new fades in
    property bool showTitle: false
    SequentialAnimation {
        id: swap
        NumberAnimation { target: textSwap; property: "opacity"; to: 0; duration: 110 }
        ScriptAction { script: v.showTitle = v.peeking }
        PauseAnimation { duration: 80 }
        NumberAnimation { target: textSwap; property: "opacity"; to: 1; duration: 160 }
    }

    wantH: Theme.restHeight

    SystemClock { id: mediaClock; precision: SystemClock.Minutes }

    Row {
        id: row
        anchors.centerIn: parent
        // The icon's slot (icon + gap) closes when paused, so the pill shrinks to the plain
        // clock, the same as the resting pill it becomes once the pause has lasted a while
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: v.playingShown ? v.iconSlotW : 0
            height: 18
            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }
            Item {
                width: 18; height: 18
                // Pops out (shrinks and fades) on pause, pops back in on play
                scale: v.playingShown ? 1 : 0
                opacity: v.playingShown ? 1 : 0
                Behavior on scale { NumberAnimation { duration: 260; easing.type: v.playingShown ? Easing.OutBack : Easing.InBack } }
                Behavior on opacity { NumberAnimation { duration: 200 } }
                Image {
                    id: siteIcon
                    anchors.centerIn: parent
                    width: 16; height: 16
                    source: Media.siteIcon
                    sourceSize.width: 32
                    sourceSize.height: 32
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    asynchronous: true
                    visible: status === Image.Ready
                }
                Art {
                    anchors.fill: parent
                    size: 18
                    radius: 5
                    visible: !siteIcon.visible
                }
            }
        }
        // The clock, or the title while peeking (swapped by `swap` above)
        Item {
            id: textSwap
            anchors.verticalCenter: parent.verticalCenter
            width: v.showTitle ? peekText.width : clockRow.implicitWidth
            height: clockRow.implicitHeight
            Label {
                id: peekText
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 260)
                elide: Text.ElideRight
                textFormat: Text.StyledText
                text: `<b>${esc(Media.title)}</b>` + (Media.artist ? `<font color="#b3ffffff">  ·  ${esc(Media.artist)}</font>` : "")
                function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
                visible: v.showTitle
            }
            Row {
                id: clockRow
                anchors.verticalCenter: parent.verticalCenter
                visible: !v.showTitle
                // As in the resting pill: the date goes when Neovim has problems to show
                Label {
                    visible: !Nvim.hasProblems
                    rightPadding: 5
                    text: Qt.formatDateTime(mediaClock.date, "ddd d MMM")
                    color: Qt.rgba(1, 1, 1, 0.8)
                }
                // The island is the only clock, so keep the time visible while playing
                Label {
                    text: Qt.formatDateTime(mediaClock.date, Config.timeFormat)
                    font.weight: Font.DemiBold
                }
            }
        }
    }


    component Art: Rectangle {
        property real size: 20
        implicitWidth: size
        implicitHeight: size
        width: size
        height: size
        color: Theme.surface
        clip: true
        Image {
            anchors.fill: parent
            source: Media.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 128
            sourceSize.height: 128
            visible: status === Image.Ready
        }
        Icon {
            anchors.centerIn: parent
            text: Theme.icons.music
            size: parent.size * 0.55
            color: Theme.icon
            visible: Media.artUrl === ""
        }
    }
}
