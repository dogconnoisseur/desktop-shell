pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The shortcut cheat sheet (SUPER + /), and Settings' Shortcuts page. Hyprland's Lua config doesn't expose readable
// bind descriptions, so this list is written by hand: keep it in sync with
// ~/.config/hypr/hyprland.lua and hypr/shell.lua.
Singleton {
    id: root

    property bool open: false
    function toggle() { open = !open }

    IpcHandler {
        target: "shortcuts"
        function toggle(): void { root.toggle() }
    }

    readonly property var groups: [
        { title: "Apps", items: [
            { keys: ["SUPER", "Q"], text: "Terminal (Alacritty)" },
            { keys: ["SUPER", "E"], text: "Files (Nautilus)" },
            { keys: ["SUPER", "Space"], text: "Launcher (also SUPER+R) · Ctrl+h/j/k/l to move" },
            { keys: ["SUPER", "SHIFT", "V"], text: "Clipboard history" },
            { keys: ["SUPER", "."], text: "Emoji picker" },
            { keys: ["SUPER", "SHIFT", "N"], text: "Notes" },
            { keys: ["SUPER", "G"], text: "Desktop gadgets to the front" },
            { keys: ["SUPER", "A"], text: "Software: install and remove apps" },
            { keys: ["SUPER", "C"], text: "Camera mirror" },
            { keys: ["SUPER", "D"], text: "Dashboard, or the run error (h/j/k/l, Enter, Esc)" },
            { keys: ["SUPER", "B"], text: "Notifications: the one showing, or the history (h/l, Enter, x, j/k, Esc)" },
            { keys: ["SUPER", "I"], text: "Shrink the island to a dot, or bring it back" },
            { keys: ["SUPER", "ALT", "←/→"], text: "Move the island a step left or right" },
            { keys: ["SUPER", "ALT", "↑/↓"], text: "Island at the top or the bottom" },
            { keys: ["SUPER", "Y"], text: "Work schedule · j/k day, h/l week, a add" },
            { keys: ["SUPER", "Tab"], text: "Switch window" },
            { keys: ["SUPER", "L"], text: "Lock screen" },
            { keys: ["SUPER", "M"], text: "Exit Hyprland" },
        ]},
        { title: "Windows", items: [
            { keys: ["SUPER", "W"], text: "Close window" },
            { keys: ["SUPER", "V"], text: "Toggle floating" },
            { keys: ["SUPER", "P"], text: "Pseudo-tile" },
            { keys: ["SUPER", "J"], text: "Toggle split: side by side or stacked" },
            { keys: ["SUPER", "T"], text: "Layout: scrolling, dwindle or master" },
            { keys: ["SUPER", "-/="], text: "Scrolling: column narrower / wider" },
            { keys: ["SUPER", "F"], text: "Scrolling: fit the columns on screen" },
            { keys: ["SUPER", "Arrows"], text: "Move focus" },
            { keys: ["SUPER", "SHIFT", "Arrows"], text: "Swap window" },
            { keys: ["ALT", "TAB"], text: "Window switcher: hold Alt, Tab on (Shift back), let go to switch" },
            { keys: ["SUPER", "Left drag"], text: "Move window" },
            { keys: ["SUPER", "Right drag"], text: "Resize window" },
        ]},
        { title: "Workspaces", items: [
            { keys: ["SUPER", "1–0"], text: "Go to workspace" },
            { keys: ["SUPER", "SHIFT", "1–0"], text: "Move window to workspace" },
            { keys: ["SUPER", "Scroll"], text: "Next / previous workspace" },
            { keys: ["SUPER", "N"], text: "Workspace overview (or the top-right corner) · drag windows" },
            { keys: ["SUPER", "H"], text: "Show the desktop · h/j/k/l, Enter to open" },
            { keys: ["SUPER", "S"], text: "Toggle scratchpad" },
            { keys: ["SUPER", "SHIFT", "S"], text: "Move window to scratchpad" },
        ]},
        { title: "Screenshots & recording", items: [
            { keys: ["Print"], text: "Region" },
            { keys: ["SUPER", "SHIFT", "P"], text: "Region" },
            { keys: ["SHIFT", "Print"], text: "Whole screen" },
            { keys: ["ALT", "Print"], text: "Current window" },
            { keys: ["SUPER", "SHIFT", "R"], text: "Record area (again to stop)" },
            { keys: ["SUPER", "CTRL", "R"], text: "Record screen (again to stop)" },
        ]},
        { title: "Media & hardware", items: [
            { keys: ["Volume keys"], text: "Volume up / down / mute" },
            { keys: ["Mic mute key"], text: "Mute microphone" },
            { keys: ["Brightness keys"], text: "Screen brightness" },
            { keys: ["Media keys"], text: "Play / pause, next, previous" },
        ]},
        { title: "Shell", items: [
            { keys: ["SUPER", "/"], text: "This cheat sheet" },
            { keys: ["SUPER", ","], text: "Settings" },
            { keys: ["SUPER", "SHIFT", "B"], text: "Restart the shell" },
            { keys: ["Hover island"], text: "Clock, battery, Wi-Fi, media" },
            { keys: ["Drag on desktop"], text: "Selection box" },
        ]},
    ]
}
