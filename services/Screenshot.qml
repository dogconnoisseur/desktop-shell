pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Screenshots with grim (+ slurp for regions). Saves to ~/Pictures/Screenshots and
// copies the image to the clipboard. The island hides itself only for the moment of the
// shot, after the region is picked: a region picker that never returns can't hide it.
// Triggered from Hyprland binds via: qs ipc -p <shell dir> call screenshot <region|screen|window>
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    property bool capturing: false     // island hides while true
    property bool picking: false       // choosing a region (the island stays)
    property string pendingMode: ""
    property string pendingFile: ""
    property string pendingGeometry: ""

    signal captured(string path)

    function capture(mode) {
        if (capturing || picking) return
        const stamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss")
        pendingFile = `${dir}/Screenshot_${stamp}.png`
        pendingMode = mode
        pendingGeometry = ""
        if (mode === "region") { picking = true; pick.running = true }   // then shoot
        else shoot()
    }
    function shoot() {
        capturing = true
        hideDelay.restart()            // give the island a frame to disappear
    }

    // Pick the region first; given up after two minutes, or with Esc
    Process {
        id: pick
        // Empty stdin: slurp reads boxes to offer from stdin when it isn't a terminal, and the
        // pipe a Process gets never closes, so it would wait there instead of showing up
        command: ["sh", "-c", "exec timeout 120 slurp -d < /dev/null"]
        stdout: StdioCollector { id: pickOut }
        onExited: code => {
            root.picking = false
            const g = pickOut.text.trim()
            if (code === 0 && g) { root.pendingGeometry = g; root.shoot() }
        }
    }

    Timer {
        id: hideDelay
        interval: 150
        onTriggered: {
            const f = root.pendingFile
            const mon = Hyprland.focusedMonitor?.name ?? ""
            let grab
            if (root.pendingMode === "region")
                grab = `grim -g "$G" "$F"`
            else if (root.pendingMode === "window")
                grab = `g=$(hyprctl activewindow | awk '/^[[:space:]]*at:/{a=$2} /^[[:space:]]*size:/{s=$2} END{sub(",","x",s); if(a&&s) print a" "s}'); `
                     + `[ -n "$g" ] || exit 1; grim -g "$g" "$F"`
            else
                grab = mon ? `grim -o "${mon}" "$F"` : `grim "$F"`
            shot.environment = { F: f, G: root.pendingGeometry }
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
    // The file manager, with the screenshot selected
    function reveal(path) {
        Quickshell.execDetached(["dbus-send", "--session", "--dest=org.freedesktop.FileManager1",
            "--type=method_call", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems",
            "array:string:file://" + path, "string:"])
    }
    function trash(path) { Quickshell.execDetached(["gio", "trash", "--", path]) }

    // Draw on it: satty or swappy, when installed. Saved over the file and copied again.
    property string editor: ""
    Process {
        running: true
        command: ["sh", "-c", "command -v satty || command -v swappy || true"]
        stdout: StdioCollector { onStreamFinished: root.editor = text.trim().split("/").pop() }
    }
    function edit(path) {
        if (editor === "satty")
            Quickshell.execDetached(["satty", "--filename", path, "--output-filename", path,
                                     "--copy-command", "wl-copy --type image/png", "--early-exit"])
        else if (editor === "swappy")
            Quickshell.execDetached(["swappy", "-f", path, "-o", path])
    }

    IpcHandler {
        target: "screenshot"
        function region(): void { root.capture("region") }
        function screen(): void { root.capture("screen") }
        function window(): void { root.capture("window") }
    }
}
