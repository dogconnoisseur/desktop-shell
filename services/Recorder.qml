pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Screen recording with wf-recorder: H.264 on the GPU (VA-API) plus system audio.
// Saves to ~/Videos/Recordings. While recording, the island shows a red dot and the
// elapsed time; click it (or press the same key again) to stop.
//   qs ipc -p <shell dir> call recorder <region|screen|stop>
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/Videos/Recordings"
    property bool recording: false
    property bool starting: false      // picking a region / waiting for the first frame
    property string file: ""
    property real startedAt: 0
    property int elapsed: 0            // seconds

    signal saved(string path, int seconds)

    function start(mode) {
        if (recording || starting) { stop(); return }    // the same key stops
        const stamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss")
        file = `${dir}/Recording_${stamp}.mp4`
        const mon = Hyprland.focusedMonitor?.name ?? ""
        const where = mode === "region"
            ? `g=$(slurp -d) || exit 1; set -- -g "$g"`
            : `set -- ${mon ? '-o "' + mon + '"' : ""}`
        // exec, so stopping signals wf-recorder itself. Falls back to the CPU encoder
        // if the GPU one can't start.
        proc.environment = { F: file }
        proc.command = ["sh", "-c",
            `mkdir -p "$(dirname "$F")" && ${where}; `
            + `A="$(pactl get-default-sink 2>/dev/null).monitor"; `
            + `if wf-recorder --help 2>&1 | grep -q vaapi && [ -e /dev/dri/renderD128 ]; then `
            + `exec wf-recorder "$@" -f "$F" --audio="$A" -c h264_vaapi -d /dev/dri/renderD128 -y; `
            + `else exec wf-recorder "$@" -f "$F" --audio="$A" -y; fi`]
        starting = true
        proc.running = true
    }
    function stop() {
        if (proc.running) proc.signal(2)     // SIGINT: wf-recorder finishes the file cleanly
    }

    Process {
        id: proc
        // wf-recorder reports on stderr once frames are flowing
        stderr: SplitParser {
            onRead: line => {
                if (root.starting && /recording|Output|frame|Using/i.test(line)) root.begin()
            }
        }
        onRunningChanged: if (running) beginFallback.restart()
        onExited: code => {
            const secs = root.elapsed
            const wasRecording = root.recording
            root.recording = false
            root.starting = false
            beginFallback.stop()
            if (wasRecording) thumb.make(root.file, secs)
        }
    }
    // If wf-recorder prints nothing recognisable, count it as started once the region is picked.
    Timer { id: beginFallback; interval: 1200; onTriggered: if (root.starting && proc.running) root.begin() }

    function begin() {
        starting = false
        recording = true
        startedAt = Date.now()
        elapsed = 0
    }
    Timer {
        running: root.recording
        interval: 250
        repeat: true
        onTriggered: root.elapsed = Math.floor((Date.now() - root.startedAt) / 1000)
    }

    // First frame of the saved video, for the island's "Recording saved" preview.
    readonly property string thumbPath: Quickshell.env("HOME") + "/.cache/deskshell/recording-thumb.jpg"
    Process {
        id: thumb
        property string path: ""
        property int secs: 0
        function make(p, s) {
            path = p; secs = s
            command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" && ffmpeg -loglevel error -y -ss 0.5 -i "$1" -frames:v 1 -vf scale=320:-1 "$2"',
                       "sh", p, root.thumbPath]
            running = true
        }
        onExited: root.saved(path, secs)
    }

    function open(path) { Quickshell.execDetached(["xdg-open", path]) }

    function fmt(s) {
        const m = Math.floor(s / 60), sec = s % 60
        return m >= 60 ? `${Math.floor(m / 60)}:${String(m % 60).padStart(2, "0")}:${String(sec).padStart(2, "0")}`
                       : `${m}:${String(sec).padStart(2, "0")}`
    }

    IpcHandler {
        target: "recorder"
        function region(): void { root.start("region") }
        function screen(): void { root.start("screen") }
        function stop(): void { root.stop() }
    }
}
