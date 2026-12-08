import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.components

// Desktop gadgets, in the spirit of the Windows 7 desktop, island style: your GitHub
// contributions, projects to commit or push, what to wear today and the daylight left. They show
// on an empty workspace only: under windows they'd peek through as you switch workspaces. Drag them anywhere;
// positions are kept in ~/.local/share/islet/gadgets.json.
//
// On a workspace with windows, SUPER+G brings them to the front over dimmed windows, like
// Win+G did. SUPER+G again, Esc or a click outside sends them back.
// The gallery (right-click the desktop → Gadgets…, or "gadgets" in the launcher) brings them to
// the front with a panel listing every gadget: add or remove one, or reset where they sit.
//   qs ipc -p <shell dir> call gadgets <toggle|front|back|gallery>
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
    // From the gallery the gadgets stay put: only the backdrop and the panel move.
    property bool still: false
    onFrontChanged: {
        if (front) { arrive.stop(); goBack.stop(); stillBack.stop(); (still ? stillForward : comeForward).restart(); projects.refresh() }
        else { comeForward.stop(); stillForward.stop(); (still ? stillBack : goBack).restart(); gallery = false }
    }
    SequentialAnimation {
        id: stillForward
        ScriptAction { script: { desk.opacity = 1; desk.scale = 1; win.raised = true } }
        NumberAnimation { target: backdrop; property: "opacity"; to: 1; duration: Theme.motionMedium; easing.type: Theme.ease }
    }
    SequentialAnimation {
        id: stillBack
        NumberAnimation { target: backdrop; property: "opacity"; to: 0; duration: Theme.motionMedium; easing.type: Theme.easeBoth }
        ScriptAction { script: { win.raised = false; win.still = false } }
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
        function gallery(): void { win.openGallery() }
        function show(): void { win.openGallery() }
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
    property var ignored: []           // projects you dismissed, by path
    function ignore(path) { if (!ignored.includes(path)) { ignored = ignored.concat([path]); save() } }
    function unignoreAll() { ignored = []; save() }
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

    // ---- the gallery ----
    property bool gallery: false
    property int pick: 0               // the keyboard's tile
    readonly property var catalog: [
        { key: "github", name: "GitHub", desc: "Your contributions", icon: Theme.icons.github },
        { key: "projects", name: "Projects", desc: "Repos to commit or push", icon: Theme.icons.git },
        { key: "wear", name: "What to wear", desc: "From today's weather", icon: "\u{F02C8}" },
        { key: "daylight", name: "Daylight", desc: "The sun and light left", icon: "\u{F0599}" }
    ]
    function openGallery() {
        pick = 0
        if (!front) still = true    // already in front (SUPER+G): leave them as they are
        gallery = true
        front = true
    }
    function flip(key) {
        const h = Object.assign({}, hidden)
        if (h[key]) delete h[key]; else h[key] = true
        hidden = h
        save()
    }
    function resetPositions() { pos = ({}); save() }
    FileView {
        id: posFile
        path: Quickshell.env("HOME") + "/.local/share/islet/gadgets.json"
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                win.pos = d.pos ?? {}
                win.hidden = d.hidden ?? {}
                win.ignored = d.ignored ?? []
            } catch (e) {}
        }
    }
    Timer { id: saveTimer; interval: 400; onTriggered: posFile.setText(JSON.stringify({ pos: win.pos, hidden: win.hidden, ignored: win.ignored })) }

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
        // In the gallery: h/l (or arrows, Tab) pick a gadget, Enter or Space adds or removes it,
        // r resets positions. Esc sends everything back.
        Keys.onPressed: e => {
            const k = e.key
            if (k === Qt.Key_Escape) win.front = false
            else if (!win.gallery) return
            else if (k === Qt.Key_H || k === Qt.Key_Left || k === Qt.Key_Backtab) win.pick = Math.max(0, win.pick - 1)
            else if (k === Qt.Key_L || k === Qt.Key_Right || k === Qt.Key_Tab) win.pick = Math.min(win.catalog.length - 1, win.pick + 1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) win.flip(win.catalog[win.pick].key)
            else if (k === Qt.Key_R) win.resetPositions()
            else return
            e.accepted = true
        }

        // At first, one slim column down the right edge, like the old sidebar, so the middle of
        // the wallpaper stays clear; a removed one leaves no gap. Drag them anywhere.
        // Projects goes last: it's the one that grows.
        function below(g) { return g.homeY + (g.visible ? g.height + 12 : 0) }
        GithubGadget { id: github; store: win; homeX: desk.width - width - 20; homeY: 52 }
        WearGadget { id: wear; store: win; homeX: desk.width - width - 20; homeY: desk.below(github) }
        DaylightGadget { id: daylight; store: win; homeX: desk.width - width - 20; homeY: desk.below(wear) }
        ProjectsGadget { id: projects; store: win; homeX: desk.width - width - 20; homeY: desk.below(daylight) }
    }

    // The gallery's panel, rising from the bottom edge
    Rectangle {
        id: panel
        visible: win.raised
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.gallery ? parent.height - height - 36 : parent.height + 8
        Behavior on y { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
        width: panelCol.implicitWidth + 36
        height: panelCol.implicitHeight + 32
        radius: Theme.radiusPanel
        color: Theme.island
        border.width: 1
        border.color: Theme.hairline
        MouseArea { anchors.fill: parent }   // clicks here stay here, not on the backdrop

        ColumnLayout {
            id: panelCol
            anchors.centerIn: parent
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Icon { text: Theme.icons.widgets; size: Theme.iconMedium; color: Theme.icon }
                Label { Layout.fillWidth: true; text: "Gadgets"; font.weight: Font.DemiBold }
                // Reset positions
                Rectangle {
                    implicitWidth: resetRow.implicitWidth + 20
                    implicitHeight: 26
                    radius: height / 2
                    color: resetMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    Row {
                        id: resetRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: Theme.icons.resets; size: Theme.iconSmall; color: Theme.iconMuted }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: "Reset positions"; font.pixelSize: Theme.fontLabel }
                    }
                    MouseArea { id: resetMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.resetPositions() }
                }
            }

            Row {
                spacing: 10
                Repeater {
                    model: win.catalog
                    Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool on: !win.hidden[modelData.key]
                        width: 132
                        height: 118
                        radius: Theme.radiusLarge
                        color: tileMouse.containsMouse ? Theme.surfaceHover : on ? Qt.alpha(Theme.accent, 0.14) : Theme.surface
                        border.width: index === win.pick ? Theme.focusWidth : 0
                        border.color: Theme.focusRing
                        Behavior on color { ColorAnimation { duration: Theme.motionQuick } }

                        Column {
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                            spacing: 8
                            IconBox { icon: tile.modelData.icon }
                            Column {
                                width: parent.width
                                spacing: 1
                                Label { width: parent.width; text: tile.modelData.name; font.weight: Font.DemiBold; font.pixelSize: Theme.fontLabel; elide: Text.ElideRight }
                                Label { width: parent.width; text: tile.modelData.desc; color: Theme.fgDim; font.pixelSize: Theme.fontCaption; elide: Text.ElideRight }
                            }
                        }
                        Label {
                            anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
                            text: tile.on ? "On the desktop" : "Add"
                            color: tile.on ? Theme.accentLight : Theme.fgDim
                            font.pixelSize: Theme.fontCaption
                        }
                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { win.pick = tile.index; win.flip(tile.modelData.key) }
                        }
                    }
                }
            }

            KeyHints {
                Layout.alignment: Qt.AlignHCenter
                hints: [["h/l", "pick"], ["↵", "add / remove"], ["r", "reset positions"], ["Esc", "close"]]
            }
        }
    }
}
