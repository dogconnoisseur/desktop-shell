pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Workspace overview in the top-right corner: a map of every workspace: its windows as app icons, where they sit.
// Opens from the hot corner (rest the pointer in the very top-right corner); from the keyboard,
// SUPER+Tab shows the workspaces in the island instead.
Singleton {
    id: root

    property bool open: false
    function toggle() { open ? close() : show() }
    function show() {
        if (open) return
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()   // window positions, for the previews
        refreshWallpapers()
        open = true
    }
    function close() { open = false }

    // Go to a workspace, or focus one window, and close
    function go(id) {
        Hypr.dispatch(`hl.dsp.focus({ workspace = ${id} })`)
        close()
    }
    function address(toplevel) {
        const a = String(toplevel?.address ?? "")
        return a.startsWith("0x") ? a : "0x" + a
    }
    function focusWindow(toplevel) {
        Hypr.dispatch(`hl.dsp.focus({ window = "address:${address(toplevel)}" })`)
        close()
    }
    // Move a window to another workspace without following it (the overview stays open)
    function moveWindow(toplevel, id) {
        Hypr.dispatch(`hl.dsp.window.move({ workspace = ${id}, window = "address:${address(toplevel)}", follow = false })`)
        Qt.callLater(() => Hyprland.refreshToplevels())
    }
    function closeWindow(toplevel) {
        Hypr.dispatch(`hl.dsp.window.close({ window = "address:${address(toplevel)}" })`)
    }

    // Wallpaper per monitor (hyprpaper), drawn behind each preview
    property var wallpapers: ({})
    function refreshWallpapers() { if (!papers.running) papers.running = true }
    Process {
        id: papers
        command: ["hyprctl", "hyprpaper", "listactive"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}
                for (const line of text.split("\n")) {
                    const m = /^\s*([^:\s]+)\s*:\s*(\/.+?)\s*$/.exec(line)
                    if (m) out[m[1]] = m[2]
                }
                root.wallpapers = out
            }
        }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { root.toggle() }
    }
}
