pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config

// Display and power, for Settings' Display & Power page: the battery's details, the night light
// (hyprsunset), the power mode (power-profiles-daemon), and applying what's set in Config:
// idle times go to hypridle and the scale to Hyprland, through scripts/power.
Singleton {
    id: root

    readonly property string script: Quickshell.shellDir + "/scripts/power"

    // ---- what's installed ----
    property bool hasSunset: false
    property bool hasProfiles: false
    Process {
        running: true
        command: ["sh", "-c", "command -v hyprsunset >/dev/null && echo sunset; command -v powerprofilesctl >/dev/null && echo profiles"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.hasSunset = text.includes("sunset")
                root.hasProfiles = text.includes("profiles")
            }
        }
    }

    // ---- battery ----
    readonly property var battery: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
    readonly property int health: battery?.healthSupported ? Math.round(battery.healthPercentage) : -1
    readonly property int timeToEmpty: Battery.dev?.timeToEmpty ?? 0       // seconds
    readonly property int timeToFull: Battery.dev?.timeToFull ?? 0
    readonly property real watts: Math.abs(Battery.dev?.changeRate ?? 0)
    property int chargeLimit: -1                                           // percent, from the firmware
    Process {
        running: true
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -n1"]
        stdout: StdioCollector { onStreamFinished: root.chargeLimit = parseInt(text) || -1 }
    }
    function duration(s) {
        if (s <= 0) return ""
        const h = Math.floor(s / 3600), m = Math.round(s % 3600 / 60)
        return h ? h + " h " + m + " min" : m + " min"
    }

    // ---- power mode: power-profiles-daemon if it's there, else read the firmware's ----
    property string profile: ""
    property var profiles: []
    FileView {
        path: "/sys/firmware/acpi/platform_profile"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.profile = text().trim()
    }
    FileView {
        path: "/sys/firmware/acpi/platform_profile_choices"
        printErrors: false
        onLoaded: root.profiles = text().trim().split(/\s+/).filter(p => p)
    }
    function setProfile(p) {
        if (!hasProfiles) return
        // The firmware says low-power; power-profiles-daemon says power-saver
        Quickshell.execDetached(["powerprofilesctl", "set", p === "low-power" ? "power-saver" : p])
    }

    // ---- night light: hyprsunset runs while it's on ----
    Process {
        id: sunset
        running: Config.nightLight && root.hasSunset
        command: ["hyprsunset", "-t", String(Config.nightTemp)]
    }
    Connections {
        target: Config
        // A new temperature: start it again with it
        function onNightTempChanged() { if (sunset.running) { sunset.running = false; sunset.running = true } }
        function onIdleDimChanged() { idleApply.restart() }
        function onIdleScreenOffChanged() { idleApply.restart() }
        function onIdleLockChanged() { idleApply.restart() }
        function onIdleSuspendChanged() { idleApply.restart() }
        function onScaleChanged() { scaleApply.restart() }
        // Keyboard & Touchpad
        function onKbLayoutChanged() { inputApply.restart() }
        function onKbLayout2Changed() { inputApply.restart() }
        function onKbSwitchChanged() { inputApply.restart() }
        function onKbCapsChanged() { inputApply.restart() }
        function onRepeatDelayChanged() { inputApply.restart() }
        function onRepeatRateChanged() { inputApply.restart() }
        function onTapToClickChanged() { inputApply.restart() }
        function onNaturalScrollChanged() { inputApply.restart() }
        function onTypingDisablesTouchpadChanged() { inputApply.restart() }
        function onTapAndDragChanged() { inputApply.restart() }
        function onClickFingersChanged() { inputApply.restart() }
        function onTouchpadScrollChanged() { inputApply.restart() }
        function onPointerSpeedChanged() { inputApply.restart() }
        function onPointerAccelChanged() { inputApply.restart() }
        function onTrackpointSpeedChanged() { inputApply.restart() }
    }

    // ---- applying: a moment after the last change, so stepping through choices runs it once ----
    Timer {
        id: idleApply
        interval: 600
        onTriggered: Quickshell.execDetached([root.script, "idle"])
    }
    Timer {
        id: inputApply
        interval: 400
        onTriggered: Quickshell.execDetached([Quickshell.shellDir + "/scripts/input"])
    }
    Timer {
        id: scaleApply
        interval: 800
        onTriggered: Quickshell.execDetached([root.script, "scale"])
    }
}
