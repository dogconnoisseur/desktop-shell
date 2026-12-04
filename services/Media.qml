pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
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
    readonly property real length: player?.length ?? 0
    property real position: 0

    // Show in the island while playing, and for a while after pausing.
    property bool lingering: false
    readonly property bool active: player !== null && title !== "" && (playing || lingering)

    onPlayerChanged: {
        if (player?.isPlaying) lastActive = player
        position = player?.position ?? 0      // read once even if paused (the timer only runs while playing)
    }
    onPlayingChanged: {
        position = player?.position ?? 0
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
        onTriggered: root.position = root.player?.position ?? 0
    }

    function toggle() { if (player?.canTogglePlaying) player.togglePlaying() }
    function next() { if (player?.canGoNext) player.next() }
    function previous() { if (player?.canGoPrevious) player.previous() }
    function seek(fraction) {
        if (player?.canSeek && length > 0) {
            player.position = fraction * length
            position = fraction * length
        }
    }
}
