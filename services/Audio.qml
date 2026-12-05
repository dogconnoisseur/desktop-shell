pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default output volume, and whether the microphone is muted, via PipeWire.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false

    // The default microphone (wpctl set-mute @DEFAULT_AUDIO_SOURCE@, the mic mute key)
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool micMuted: source?.audio?.muted ?? false

    signal changed()

    PwObjectTracker { objects: [root.sink, root.source] }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() { root.changed() }
        function onMutedChanged() { root.changed() }
    }

    function setVolume(v) {
        if (sink?.audio) sink.audio.volume = Math.max(0, Math.min(1, v))
    }
    function toggleMute() {
        if (sink?.audio) sink.audio.muted = !sink.audio.muted
    }
    function toggleMicMute() {
        if (source?.audio) source.audio.muted = !source.audio.muted
    }
}
