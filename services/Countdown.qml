pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A countdown timer, shown in the island while it runs. Start one from the launcher
// ("timer 25", "timer 4m tea", "timer 1h30", "pomodoro"). A pomodoro alternates 25 min of
// focus with 5 min breaks (15 min after every fourth) until you cancel it.
//   qs ipc -p <shell dir> call timer <start <seconds> <label>|pause|resume|toggle|add <seconds>|cancel>
Singleton {
    id: root

    property bool active: false
    property bool paused: false
    property string label: ""
    property int total: 0              // seconds
    property real endsAt: 0            // ms since epoch, while running
    property int left: 0               // seconds left, kept current
    readonly property real progress: total > 0 ? 1 - left / total : 0

    // Pomodoro: which round, and whether this is a break
    property bool pomodoro: false
    property int round: 0
    property bool onBreak: false

    signal done(string label, int seconds)

    function start(seconds, name) {
        pomodoro = false
        begin(seconds, name || "Timer")
    }
    function startPomodoro() {
        pomodoro = true
        round = 1
        onBreak = false
        begin(25 * 60, "Focus")
    }
    function begin(seconds, name) {
        label = name
        total = Math.max(1, Math.round(seconds))
        left = total
        endsAt = Date.now() + total * 1000
        paused = false
        active = true
    }
    function pause() { if (active && !paused) { left = Math.max(0, Math.ceil((endsAt - Date.now()) / 1000)); paused = true } }
    function resume() { if (active && paused) { endsAt = Date.now() + left * 1000; paused = false } }
    function toggle() { paused ? resume() : pause() }
    function add(seconds) {
        if (!active) return
        total += seconds
        if (paused) left += seconds
        else { endsAt += seconds * 1000; tick() }
    }
    function cancel() { active = false; paused = false; pomodoro = false }

    function tick() {
        if (!active || paused) return
        left = Math.max(0, Math.ceil((endsAt - Date.now()) / 1000))
        if (left === 0) finish()
    }
    function finish() {
        const name = label, secs = total
        chime.running = true
        if (pomodoro) {
            // Focus -> break -> focus …; every fourth break is a long one
            if (!onBreak) { onBreak = true; begin((round % 4 === 0 ? 15 : 5) * 60, round % 4 === 0 ? "Long break" : "Break") }
            else { onBreak = false; round++; begin(25 * 60, "Focus") }
        } else {
            active = false
        }
        done(name, secs)
    }

    // Ticks on whole seconds, so the display changes in step with the clock
    Timer {
        running: root.active && !root.paused
        interval: 1000 - (Date.now() % 1000) || 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: { root.tick(); interval = 1000 - (Date.now() % 1000) || 1000 }
    }

    Process {
        id: chime
        command: ["pw-play", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]
    }

    // "25", "25m", "90s", "1h", "1h30", "1h30m", "1:30" (min:sec), "2 min" -> seconds, or 0
    function parse(text) {
        const t = String(text).trim().toLowerCase()
        let m
        if ((m = /^(\d+):(\d{1,2})$/.exec(t))) return Number(m[1]) * 60 + Number(m[2])
        if ((m = /^(\d+(?:\.\d+)?)\s*h(?:ours?|rs?)?\s*(?:(\d+)\s*m?(?:in(?:utes?)?)?)?$/.exec(t)))
            return Math.round(Number(m[1]) * 3600 + Number(m[2] ?? 0) * 60)
        if ((m = /^(\d+(?:\.\d+)?)\s*(?:m|min|mins|minutes?)?$/.exec(t))) return Math.round(Number(m[1]) * 60)
        if ((m = /^(\d+)\s*(?:s|sec|secs|seconds?)$/.exec(t))) return Number(m[1])
        return 0
    }
    // 1500 -> "25 min", 90 -> "1 min 30 s", 5400 -> "1 h 30 min"
    function describe(s) {
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60
        return [h ? h + " h" : "", m ? m + " min" : "", sec ? sec + " s" : ""].filter(x => x).join(" ") || "0 s"
    }
    // 1499 -> "24:59", 3700 -> "1:01:40"
    function clock(s) {
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60
        return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(sec).padStart(2, "0")
    }

    IpcHandler {
        target: "timer"
        function start(seconds: int, label: string): void { root.start(seconds, label) }
        function pomodoro(): void { root.startPomodoro() }
        function pause(): void { root.pause() }
        function resume(): void { root.resume() }
        function toggle(): void { root.toggle() }
        function add(seconds: int): void { root.add(seconds) }
        function cancel(): void { root.cancel() }
    }
}
