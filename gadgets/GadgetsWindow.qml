import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services

// Desktop gadgets, in the spirit of the Windows 7 desktop, island style: your GitHub
// contributions, projects to commit or push, what to wear today and the daylight left. They show
// on an empty workspace only: under windows they'd peek through as you switch workspaces. Drag them anywhere;
// positions are kept in ~/.local/share/islet/gadgets.json.
//
// On a workspace with windows, SUPER+G brings them to the front over dimmed windows, like
// Win+G did. SUPER+G again, Esc or a click outside sends them back.
//   qs ipc -p <shell dir> call gadgets <toggle|front|back|show>
// Cheap: they redraw only when their data changes (every 10 or 30 minutes), nothing runs at rest.
PanelWindow {
    id: win
    screen: Quickshell.screens[0]

    property bool front: false
    // The focused workspace has no windows: they're on the desktop. Gone at once when you leave
    // or a window opens; on arriving they fade in once the switch has settled.
    readonly property bool empty: !Hypr.isOccupied(Hypr.focusedId)
    visible: raised || empty
    onEmptyChanged: if (empty && !raised) { arrive.restart(); projects.refresh() }
    SequentialAnimation {
        id: arrive
        ScriptAction { script: desk.opacity = 0 }
        PauseAnimation { duration: 120 }
        NumberAnimation { target: desk; property: "opacity"; to: 1; duration: Theme.motionMedium; easing.type: Theme.ease }
    }
    // Which layer they're on. Lags `front` while fading, so they fade out above the windows
    // before dropping behind them.
    property bool raised: false
    onFrontChanged: {
        if (front) { arrive.stop(); goBack.stop(); comeForward.restart(); projects.refresh() }
        else { comeForward.stop(); goBack.restart() }
    }
    // In: hide, change layer, give the compositor a couple of frames to restack, then fade and
    // grow into place. Out: the reverse, then drop behind the windows and settle back in.
    SequentialAnimation {
        id: comeForward
        ScriptAction { script: { desk.opacity = 0; desk.scale = Theme.enterScale; win.raised = true } }
        PauseAnimation { duration: 40 }
        ParallelAnimation {
            NumberAnimation { target: desk; property: "opacity"; to: 1; duration: Theme.motionMedium; easing.type: Theme.ease }
            NumberAnimation { target: desk; property: "scale"; to: 1; duration: Theme.motionSlow; easing.type: Theme.easePop }
            NumberAnimation { target: backdrop; property: "opacity"; to: 1; duration: Theme.motionMedium; easing.type: Theme.ease }
        }
    }
    SequentialAnimation {
        id: goBack
        ParallelAnimation {
            NumberAnimation { target: desk; property: "opacity"; to: 0; duration: Theme.motionMedium; easing.type: Theme.easeBoth }
            NumberAnimation { target: desk; property: "scale"; to: Theme.enterScale; duration: Theme.motionMedium; easing.type: Theme.easeIn }
            NumberAnimation { target: backdrop; property: "opacity"; to: 0; duration: Theme.motionMedium; easing.type: Theme.easeBoth }
        }
        ScriptAction { script: win.raised = false }
        PauseAnimation { duration: 40 }
        ParallelAnimation {
            NumberAnimation { target: desk; property: "opacity"; to: 1; duration: Theme.motionMedium; easing.type: Theme.ease }
            NumberAnimation { target: desk; property: "scale"; to: 1; duration: Theme.motionMedium; easing.type: Theme.ease }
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

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "islet-gadgets"
    WlrLayershell.layer: raised ? WlrLayer.Overlay : WlrLayer.Bottom
    // In front, the keyboard is ours (for Esc); behind, never
    WlrLayershell.keyboardFocus: front ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Behind windows only the gadgets take the mouse (the rest of the desktop keeps its icons
    // and selection box); in front the dimmed backdrop does too, so clicking it sends them back.
    mask: Region {
        Region { item: win.front ? backdrop : null }
        Region { item: github.visible ? github : null }
        Region { item: wear.visible ? wear : null }
        Region { item: projects.visible ? projects : null }
        Region { item: daylight.visible ? daylight : null }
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
        path: Quickshell.env("HOME") + "/.local/share/islet/gadgets.json"
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                win.pos = d.pos ?? {}
                win.hidden = d.hidden ?? {}
            } catch (e) {}
        }
    }
    Timer { id: saveTimer; interval: 400; onTriggered: posFile.setText(JSON.stringify({ pos: win.pos, hidden: win.hidden })) }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Qt.alpha(Theme.island, 0.55)
        opacity: 0
        MouseArea { anchors.fill: parent; enabled: win.front; onClicked: win.front = false }
    }

    Item {
        id: desk
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.front = false

        // At first, two columns down the right edge, like the old sidebar; drag them anywhere
        GithubGadget { id: github; store: win; homeX: desk.width - width - 24; homeY: 64 }
        WearGadget { id: wear; store: win; homeX: desk.width - width - 24; homeY: 64 + github.height + 16 }
        DaylightGadget { id: daylight; store: win; homeX: desk.width - width - 24; homeY: wear.y + wear.height + 16 }
        ProjectsGadget { id: projects; store: win; homeX: github.x - width - 16; homeY: 64 }
    }
}
