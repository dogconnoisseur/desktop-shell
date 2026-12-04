pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// What is using the microphone and the camera right now.
//   mic:    PipeWire audio input streams (apps recording audio)
//   camera: processes holding /dev/video* open. Finding them means searching every process's
//           open files, so that search runs only while a camera is awake: USB cameras sleep
//           when unused, and their power state is one small file (checked every 2s).
Singleton {
    id: root

    // Recording streams that aren't really "listening to you": audio visualizers and mixers.
    readonly property var ignoredMicApps: ["cava", "pavucontrol", "easyeffects", "quickshell"]

    readonly property var micStreams: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioInStream)
    PwObjectTracker { objects: root.micStreams }

    readonly property var micApps: {
        // Streams capturing speaker output (screen recorders, visualizers) aren't the microphone.
        const names = micStreams.filter(n => String(n.properties?.["stream.capture.sink"]) !== "true").map(n => n.properties?.["application.name"] || n.description || n.name || "An app")
        return [...new Set(names)].filter(n => !ignoredMicApps.includes(n.toLowerCase()))
    }
    readonly property bool mic: micApps.length > 0

    property var cameraApps: []
    readonly property bool camera: cameraApps.length > 0

    // The power-state files of the cameras' USB devices ("active" / "suspended"), found once.
    // If none can be found (or a camera never sleeps), fall back to searching every 2s.
    property var powerFiles: []
    property bool powerKnown: false
    property bool cameraAwake: true
    Process {
        running: true
        command: ["sh", "-c", 'for v in /sys/class/video4linux/video*; do p=$(readlink -f "$v/device"); '
                  + 'while [ "$p" != / ] && ! [ -f "$p/idVendor" ]; do p=$(dirname "$p"); done; '
                  + '[ "$(cat "$p/power/control" 2>/dev/null)" = auto ] && echo "$p/power/runtime_status"; done | sort -u']
        stdout: StdioCollector {
            onStreamFinished: {
                root.powerFiles = text.split("\n").filter(s => s !== "")
                root.powerKnown = root.powerFiles.length > 0
            }
        }
    }
    // Read in-process (no program started), one reader per camera device
    property var awake: ({})
    Variants {
        id: powerReaders
        model: root.powerFiles
        FileView {
            required property string modelData
            path: modelData
            printErrors: false
            onLoaded: {
                const a = Object.assign({}, root.awake)
                a[modelData] = text().trim() === "active"
                root.awake = a
                root.cameraAwake = Object.values(a).some(v => v)
            }
        }
    }
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.powerKnown) for (const r of powerReaders.instances) r.reload()
            if ((!root.powerKnown || root.cameraAwake) && !camScan.running) camScan.running = true
        }
    }
    onCameraAwakeChanged: if (!cameraAwake && cameraApps.length) cameraApps = []
    Process {
        id: camScan
        // Every process with a camera device open, by name.
        command: ["sh", "-c", "find /proc/[0-9]*/fd -lname '/dev/video*' -printf '%h\\n' 2>/dev/null | cut -d/ -f3 | sort -u | while read p; do cat /proc/$p/comm 2>/dev/null; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const names = [...new Set(text.split("\n").filter(s => s !== ""))]
                    .map(n => n === "qs" || n === "quickshell" ? "Camera mirror" : n)
                if (JSON.stringify(names) !== JSON.stringify(root.cameraApps)) root.cameraApps = names
            }
        }
    }
}
