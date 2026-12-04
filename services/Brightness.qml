pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Backlight brightness. Reads sysfs, reloads on udev backlight events, sets via brightnessctl.
Singleton {
    id: root

    property string device: ""
    property int max: 0
    property int current: 0
    readonly property bool available: device !== "" && max > 0
    readonly property real value: available ? current / max : 0

    signal changed()

    function set(v) {
        const pct = Math.round(Math.max(0.01, Math.min(1, v)) * 100)
        Quickshell.execDetached(["brightnessctl", "-q", "set", pct + "%"])
    }

    Process {
        running: true
        command: ["sh", "-c", "ls /sys/class/backlight | head -n1"]
        stdout: StdioCollector { onStreamFinished: root.device = text.trim() }
    }

    FileView {
        path: root.device ? `/sys/class/backlight/${root.device}/max_brightness` : ""
        onLoaded: root.max = parseInt(text()) || 0
    }

    FileView {
        id: cur
        path: root.device ? `/sys/class/backlight/${root.device}/brightness` : ""
        onLoaded: {
            const v = parseInt(text()) || 0
            if (v !== root.current) {
                root.current = v
                root.changed()
            }
        }
    }

    // sysfs doesn't emit inotify events, but udev does on every backlight change.
    Process {
        running: root.device !== ""
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
        stdout: SplitParser { onRead: cur.reload() }
    }
}
