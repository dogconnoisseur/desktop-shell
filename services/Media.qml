pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Io
import qs.config

// Picks the most relevant MPRIS player and exposes its track and controls.
Singleton {
    id: root

    readonly property list<MprisPlayer> players: Mpris.players.values
    property MprisPlayer lastActive: null

    readonly property MprisPlayer player:
        players.find(p => p.isPlaying)
        ?? (players.includes(lastActive) ? lastActive : null)
        ?? players[0] ?? null

    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string artUrl: player?.trackArtUrl ?? ""
    // 0 when the player doesn't report one (Firefox, at times): `length` then reads as junk
    readonly property real length: player?.lengthSupported ? player.length : 0
    property real position: 0

    // Playing in a browser: the page's site (www.youtube.com) and its icon, read from
    // Firefox's favicon store by scripts/favicon. Empty for music apps.
    readonly property string url: player?.metadata?.["xesam:url"] ?? ""
    readonly property string site: /^https?:\/\/([^/:?#]+)/.exec(url)?.[1] ?? ""
    property string siteIcon: ""
    onSiteChanged: {
        siteIcon = ""
        if (!site) return
        favicon.command = [Quickshell.shellDir + "/scripts/favicon", url]
        favicon.running = true
    }
    Process {
        id: favicon
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                // Still the same site (it may have changed while this ran)
                if (path && path.includes("/" + root.site + ".")) root.siteIcon = "file://" + path
            }
        }
    }

    // Show in the island while playing, and for a while after pausing.
    property bool lingering: false
    readonly property bool active: player !== null && title !== "" && (playing || lingering)

    onPlayerChanged: {
        if (player?.isPlaying) lastActive = player
        position = player?.position ?? 0      // read once even if paused (the timer only runs while playing)
        aim()
    }
    onPlayingChanged: {
        position = player?.position ?? 0
        aim()
        if (playing) {
            lastActive = player
            lingering = false
            lingerTimer.stop()
        } else {
            lingering = true
            lingerTimer.restart()
        }
    }

    Timer {
        id: lingerTimer
        interval: Config.mediaLinger
        onTriggered: root.lingering = false
    }

    // MPRIS position isn't pushed continuously; sample it while playing (and once on pause).
    Timer {
        running: root.player !== null && root.playing
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: { root.position = root.player?.position ?? 0; root.aim() }
    }

    // Where the progress bars are: from each sample it runs on, evenly, to where the next one
    // should land, so a bar glides instead of stepping once a second. A seek, a pause or a
    // sample that lands elsewhere puts it right back on the real position.
    // Only while the dashboard shows the bar: hidden, a glide still ran every frame the whole
    // time music played, keeping the shell awake for nothing (on a laptop, battery)
    property real shownPosition: 0
    readonly property bool barShown: IslandState.expanded
    onBarShownChanged: aim()
    function aim() {
        glide.stop()
        shownPosition = position
        if (!playing || !barShown) return
        glide.from = position
        glide.to = length > 0 ? Math.min(length, position + 1) : position + 1
        glide.start()
    }
    NumberAnimation { id: glide; target: root; property: "shownPosition"; duration: 1000 }

    function toggle() { if (player?.canTogglePlaying) player.togglePlaying() }
    function next() { if (player?.canGoNext) player.next() }
    function previous() { if (player?.canGoPrevious) player.previous() }
    function seek(fraction) {
        if (player?.canSeek && length > 0) {
            player.position = fraction * length
            position = fraction * length
            aim()
        }
    }
}
