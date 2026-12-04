pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// What is using the microphone and the camera right now.
//   mic:    PipeWire audio input streams (apps recording audio)
//   camera: processes holding /dev/video* open (polled every 2s)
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

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!camScan.running) camScan.running = true
    }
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
