pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The forecast, from wttr.in (no account; it finds you by your connection), for the desktop
// gadgets: what to wear, and daylight. One fetch every 30 minutes for both; a minute apart
// until the first works. `data` is wttr.in's JSON (format=j1).
Singleton {
    id: root

    property var data: null
    property bool failed: false
    readonly property bool imperial: Qt.locale().measurementSystem !== Locale.MetricSystem
    readonly property string unit: imperial ? "F" : "C"

    // Today's sunrise and sunset, in minutes after midnight (-1 when unknown)
    function minutes(t) {        // "07:05 AM" → 425
        const m = /(\d+):(\d+)\s*(AM|PM)/i.exec(t || "")
        return m ? (Number(m[1]) % 12 + (m[3].toUpperCase() === "PM" ? 12 : 0)) * 60 + Number(m[2]) : -1
    }
    readonly property var astro: data?.weather?.[0]?.astronomy?.[0] ?? null
    readonly property int sunrise: astro ? minutes(astro.sunrise) : -1
    readonly property int sunset: astro ? minutes(astro.sunset) : -1
    function isNight(mins) { return sunrise >= 0 && sunset >= 0 && (mins % 1440 < sunrise || mins % 1440 >= sunset) }

    Process {
        id: fetch
        command: ["curl", "-sf", "--max-time", "20", "https://wttr.in/?format=j1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.data = JSON.parse(text); root.failed = false } catch (e) { root.failed = true }
            }
        }
        onExited: code => { if (code !== 0) root.failed = true }
    }
    Timer {
        interval: root.data ? 1800000 : 60000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!fetch.running) fetch.running = true
    }
}
