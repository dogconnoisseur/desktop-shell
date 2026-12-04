import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config

// Desktop gadgets in the spirit of the Vista/7 sidebar: a clock, weather, a slideshow and
// a sticky note, floating just above the wallpaper on every workspace (windows cover
// them). Drag them anywhere; positions are kept in ~/.local/share/deskshell/gadgets.json.
// Hidden on the widget workspace, which has its own layout.
//
// Tiled windows usually cover them, so SUPER+G brings them to the front (like Win+G on
// Windows 7), over dimmed windows. SUPER+G again, Esc or a click outside sends them back.
//   qs ipc -p <shell dir> call gadgets <toggle|front|back>
PanelWindow {
    id: win
    screen: Quickshell.screens[0]

    property bool front: false
    // Which layer they're on. Lags `front` while fading, so they fade out above the windows
    // before dropping behind them (and fade in again there, for an empty workspace).
    property bool raised: false
    onFrontChanged: {
        if (front) { goBack.stop(); comeForward.restart() }
        else { comeForward.stop(); goBack.restart() }
    }
    // In: hide, change layer, give the compositor a couple of frames to restack, then
    // fade and lift into place. Out: the reverse, then drop behind the windows and settle
    // back in (seen only on an empty workspace).
    SequentialAnimation {
        id: comeForward
        ScriptAction { script: { desk.opacity = 0; desk.scale = 0.96; win.raised = true } }
        PauseAnimation { duration: 40 }
        ParallelAnimation {
            NumberAnimation { target: desk; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { target: desk; property: "scale"; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
            NumberAnimation { target: backdrop; property: "opacity"; to: 0.35; duration: 300; easing.type: Easing.OutCubic }
        }
    }
    SequentialAnimation {
        id: goBack
        ParallelAnimation {
            NumberAnimation { target: desk; property: "opacity"; to: 0; duration: 260; easing.type: Easing.InOutCubic }
            NumberAnimation { target: desk; property: "scale"; to: 0.96; duration: 260; easing.type: Easing.InCubic }
            NumberAnimation { target: backdrop; property: "opacity"; to: 0; duration: 260; easing.type: Easing.InOutCubic }
        }
        ScriptAction { script: win.raised = false }
        PauseAnimation { duration: 40 }
        ParallelAnimation {
            NumberAnimation { target: desk; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { target: desk; property: "scale"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        }
    }

    IpcHandler {
        target: "gadgets"
        function toggle(): void { win.front = !win.front }
        function front(): void { win.front = true }
        function back(): void { win.front = false }
        // Bring back any you closed, and show them all in front
        function show(): void { win.hidden = ({}); win.save(); win.front = true }
    }

    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === Quickshell.screens[0]?.name) ?? null
    // Drawn only when they can be seen: in front (SUPER+G), or on a workspace with no windows
    // to cover them. Elsewhere they'd sit hidden behind windows and still cost CPU every
    // second (the clock), so they're switched off.
    readonly property var workspace: monitor?.activeWorkspace ?? null
    readonly property bool uncovered: !!workspace && workspace.id !== Config.widgetWorkspace
                                      && (workspace.toplevels?.values?.length ?? 0) === 0
    visible: Config.gadgets && (raised || uncovered)

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "deskshell-gadgets"
    WlrLayershell.layer: raised ? WlrLayer.Overlay : WlrLayer.Bottom
    // The sticky note takes typing when clicked; in front, the keyboard is ours (for Esc).
    WlrLayershell.keyboardFocus: front ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    // Behind windows only the gadgets take the mouse (the rest of the desktop keeps the
    // selection box); in front the dimmed backdrop does too, so clicking it sends them back.
    mask: Region {
        Region { item: win.front ? backdrop : null }
        Region { item: clock.visible ? clock : null }
        Region { item: weather.visible ? weather : null }
        Region { item: slideshow.visible ? slideshow : null }
        Region { item: note.visible ? note : null }
    }

    // ---- saved positions, and which ones you closed ----
    property var pos: ({})
    property var hidden: ({})
    function place(key, x, y) {
        const p = Object.assign({}, pos)
        p[key] = { x: Math.round(x), y: Math.round(y) }
        pos = p
        save()
    }
    function hide(key) {
        const h = Object.assign({}, hidden)
        h[key] = true
        hidden = h
        save()
    }
    function save() { saveTimer.restart() }
    FileView {
        id: posFile
        path: Quickshell.env("HOME") + "/.local/share/deskshell/gadgets.json"
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                if (d.pos) { win.pos = d.pos; win.hidden = d.hidden ?? {} }
                else win.pos = d                      // older file: positions only
            } catch (e) {}
        }
    }
    Timer { id: saveTimer; interval: 400; onTriggered: posFile.setText(JSON.stringify({ pos: win.pos, hidden: win.hidden })) }

    // Default spots: a column down the right edge, like the old sidebar, with the note
    // beside it. Fits a 1280×720 (scaled) screen; drag them wherever you like.
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: "black"
        opacity: 0
        MouseArea { anchors.fill: parent; enabled: win.front; onClicked: win.front = false }
    }

    Item {
        id: desk
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.front = false

        readonly property real edge: width - 6         // right edge, toolbar gutter included
        readonly property real colX: edge - 280        // the widest gadget (252 + gutter) sets the column

        ClockGadget { id: clock; store: win; homeX: desk.colX + (252 - w) / 2; homeY: 58 }
        WeatherGadget { id: weather; store: win; homeX: desk.colX + (252 - w) / 2; homeY: 244 }
        SlideshowGadget { id: slideshow; store: win; homeX: desk.colX; homeY: 410 }
        NoteGadget { id: note; store: win; homeX: desk.colX - width - 6; homeY: 392 }
    }
}
