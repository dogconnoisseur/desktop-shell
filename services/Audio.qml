pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default output volume via PipeWire.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false

    signal changed()

    PwObjectTracker { objects: [root.sink] }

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
}
