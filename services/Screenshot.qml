pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Screenshots with grim (+ slurp for regions). Saves to ~/Pictures/Screenshots and
// copies the image to the clipboard. The island hides itself while capturing.
// Triggered from Hyprland binds via: qs ipc -p <shell dir> call screenshot <region|screen|window>
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    property bool capturing: false     // island hides while true
    property string pendingMode: ""
    property string pendingFile: ""

    signal captured(string path)

    function capture(mode) {
        if (capturing) return
        const stamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss")
        pendingFile = `${dir}/Screenshot_${stamp}.png`
        pendingMode = mode
        capturing = true
        hideDelay.restart()            // give the island a frame to disappear
    }

    Timer {
        id: hideDelay
        interval: 150
        onTriggered: {
            const f = root.pendingFile
            const mon = Hyprland.focusedMonitor?.name ?? ""
            let grab
            if (root.pendingMode === "region")
                grab = `g=$(slurp -d) || exit 1; grim -g "$g" "$F"`
            else if (root.pendingMode === "window")
                grab = `g=$(hyprctl activewindow | awk '/^[[:space:]]*at:/{a=$2} /^[[:space:]]*size:/{s=$2} END{sub(",","x",s); if(a&&s) print a" "s}'); `
                     + `[ -n "$g" ] || exit 1; grim -g "$g" "$F"`
            else
                grab = mon ? `grim -o "${mon}" "$F"` : `grim "$F"`
            shot.environment = { F: f }
            shot.command = ["sh", "-c", `mkdir -p "$(dirname "$F")" && { ${grab}; } && wl-copy --type image/png < "$F"`]
            shot.running = true
        }
    }

    Process {
        id: shot
        onExited: code => {
            root.capturing = false
            if (code === 0) root.captured(root.pendingFile)
        }
    }

    function open(path) { Quickshell.execDetached(["xdg-open", path]) }

    IpcHandler {
        target: "screenshot"
        function region(): void { root.capture("region") }
        function screen(): void { root.capture("screen") }
        function window(): void { root.capture("window") }
    }
}
