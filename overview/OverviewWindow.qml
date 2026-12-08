import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// Workspace overview: a glass panel in the top-right corner with a map of every workspace
// (each window as its app's icon, where it sits), and an empty one at the end.
//   click a workspace       go there              click a window    focus it
//   drag a window           move it to another workspace (the overview stays open)
//   middle-click a window   close it
//   h/j/k/l or arrows       pick a workspace      Enter / 1–9       go there
//   Esc, SUPER+N, or a click outside              close
// Only exists while open, so it holds the keyboard only then.
LazyLoader {
    active: Overview.open

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "islet-overview"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // ---- workspaces: every real one, plus the first free id as an empty one ----
        readonly property var spaces: {
            const list = Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)
                .map(w => ({ id: w.id, ws: w }))
            let free = 1
            while (list.some(s => s.id === free)) free++
            list.push({ id: free, ws: null })
            return list
        }
        readonly property int cols: spaces.length <= 4 ? 2 : 3
        readonly property int tileW: spaces.length <= 4 ? 280 : 236
        // The tile has the monitor's shape
        readonly property var mon: Hyprland.focusedMonitor
        readonly property real monW: mon ? mon.width / (mon.scale || 1) : 1920
        readonly property real monH: mon ? mon.height / (mon.scale || 1) : 1080
        readonly property int tileH: Math.round(tileW * monH / monW)

        property int selected: Math.max(0, spaces.findIndex(s => s.id === Hypr.focusedId))
        function move(dx, dy) {
            const n = spaces.length
            let i = selected + dx + dy * cols
            if (dy !== 0 && (i < 0 || i >= n)) return
            selected = Math.max(0, Math.min(n - 1, i))
        }

        // Window positions change while it's open (moves, new windows): keep them current
        Connections {
            target: Hyprland
            function onRawEvent(event) {
                if (/^(openwindow|closewindow|movewindow|changefloatingmode|resizewindow|workspace|createworkspace|destroyworkspace)/.test(event.name))
                    refresh.restart()
            }
        }
        Timer { id: refresh; interval: 60; onTriggered: { Hyprland.refreshToplevels(); Hyprland.refreshWorkspaces() } }

        // ---- dragging a window to another workspace ----
        property var dragging: null        // the HyprlandToplevel being dragged
        property point dragAt: Qt.point(0, 0)
        property int dropIndex: -1
        function tileAt(p) {
            for (let i = 0; i < tiles.count; i++) {
                const t = tiles.itemAt(i)
                const q = t.mapFromItem(panel, p.x, p.y)
                if (q.x >= 0 && q.y >= 0 && q.x < t.width && q.y < t.height) return i
            }
            return -1
        }

        // Click outside the panel closes it
        MouseArea { anchors.fill: parent; onClicked: Overview.close() }

        Rectangle {
            id: panel
            anchors { top: parent.top; right: parent.right; topMargin: 8; rightMargin: 8 }
            width: grid.implicitWidth + 28
            height: header.height + grid.implicitHeight + 40
            radius: Theme.radiusPanel
            color: Theme.island   // solid, like the island and every other surface
            border.width: 1
            border.color: Theme.hairline

            // Comes out of the corner, as every panel opens (Theme.enterScale)
            transformOrigin: Item.TopRight
            opacity: 0
            scale: Theme.enterScale
            Component.onCompleted: { opacity = 1; scale = 1 }
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }

            MouseArea { anchors.fill: parent }   // clicks on the panel don't close it

            focus: true
            Keys.onPressed: e => {
                const dir = ({ [Qt.Key_H]: [-1, 0], [Qt.Key_Left]: [-1, 0], [Qt.Key_L]: [1, 0], [Qt.Key_Right]: [1, 0],
                               [Qt.Key_K]: [0, -1], [Qt.Key_Up]: [0, -1], [Qt.Key_J]: [0, 1], [Qt.Key_Down]: [0, 1],
                               [Qt.Key_Tab]: [1, 0], [Qt.Key_Backtab]: [-1, 0] })[e.key]
                if (dir) win.move(dir[0], dir[1])
                else if (e.key === Qt.Key_Escape) Overview.close()
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)
                    Overview.go(win.spaces[win.selected].id)
                else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) Overview.go(e.key - Qt.Key_0)
                else return
                e.accepted = true
            }

            RowLayout {
                id: header
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14; topMargin: 12 }
                height: 22
                Icon { text: Theme.icons.grid; size: Theme.iconMedium; color: Theme.icon }
                Label { text: "Workspaces"; font.weight: Font.DemiBold }
                Item { Layout.fillWidth: true }
                Label {
                    text: win.dragging ? "Drop on a workspace to move it" : "h/j/k/l · Enter · drag windows"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                }
            }

            Grid {
                id: grid
                anchors { top: header.bottom; left: parent.left; topMargin: 10; leftMargin: 14 }
                columns: win.cols
                spacing: 12

                Repeater {
                    id: tiles
                    model: win.spaces

                    delegate: Item {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property var ws: modelData.ws
                        readonly property bool current: modelData.id === Hypr.focusedId
                        readonly property bool picked: index === win.selected
                        readonly property bool dropHere: win.dragging !== null && win.dropIndex === index
                        readonly property var windows: ws ? ws.toplevels.values : []
                        readonly property var wsMon: ws?.monitor ?? win.mon
                        readonly property real sx: win.tileW / win.monW

                        width: win.tileW
                        height: win.tileH + 22

                        // Clips the wallpaper and windows to its rounded corners
                        ClippingRectangle {
                            id: screenBox
                            width: win.tileW
                            height: win.tileH
                            radius: Theme.radiusLarge   // as the wallpaper tiles in Settings
                            color: Qt.rgba(0, 0, 0, 0.35)
                            scale: tileMouse.containsMouse && !win.dragging ? 1.025 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }

                            // The wallpaper, small
                            Image {
                                anchors.fill: parent
                                source: {
                                    const p = Overview.wallpapers[tile.wsMon?.name ?? ""] ?? Overview.wallpapers[Object.keys(Overview.wallpapers)[0]]
                                    return p ? "file://" + p : ""
                                }
                                sourceSize: Qt.size(win.tileW * 2, win.tileH * 2)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                // Dim unless selected: the light wallpaper in the gaps round a window
                                // would otherwise read as an outline
                                opacity: tile.picked || tile.dropHere ? 0.9 : 0.5
                                Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                            }

                            // An empty workspace at the end: a "+" to go to a fresh one
                            Icon {
                                anchors.centerIn: parent
                                visible: tile.ws === null
                                text: Theme.icons.plus
                                size: Theme.iconHuge
                                color: Theme.icon
                            }

                            // Each window where it sits, as a live picture
                            Repeater {
                                model: tile.windows
                                delegate: Item {
                                    id: winItem
                                    required property var modelData
                                    readonly property var ipc: modelData.lastIpcObject ?? ({})
                                    readonly property var at: ipc.at ?? [0, 0]
                                    readonly property var size: ipc.size ?? [0, 0]
                                    readonly property real ox: tile.wsMon?.x ?? 0
                                    readonly property real oy: tile.wsMon?.y ?? 0
                                    readonly property bool beingDragged: win.dragging === modelData
                                    readonly property string cls: ipc.class ?? modelData.wayland?.appId ?? ""
                                    readonly property var entry: WindowApp.find(cls, ipc.title ?? modelData.title ?? "")
                                    readonly property string iconSrc: Quickshell.iconPath(entry.icon || cls, true)
                                    readonly property string appName: entry.name || cls

                                    visible: size[0] > 0 && !(ipc.hidden ?? false)
                                    x: (at[0] - ox) * tile.sx
                                    y: (at[1] - oy) * tile.sx
                                    width: Math.max(8, size[0] * tile.sx)
                                    height: Math.max(8, size[1] * tile.sx)
                                    z: (ipc.floating ?? false) ? 1 : 0
                                    opacity: beingDragged ? 0.35 : 1

                                    // The window as a card: its app's icon, and its name when there's room
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusSmall
                                        // Solid, like every other surface: the wallpaper doesn't show through
                                        color: winMouse.containsMouse ? Qt.tint(Qt.lighter(Theme.island, 1.5), Qt.alpha(Theme.accent, 0.18))
                                                                      : Qt.lighter(Theme.island, 1.5)
                                        border.width: 1
                                        border.color: Theme.hairline

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 8
                                            spacing: 3
                                            IconImage {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                visible: winItem.iconSrc !== ""
                                                implicitSize: Math.max(10, Math.min(34, winItem.height * 0.42, winItem.width * 0.42))
                                                source: winItem.iconSrc
                                            }
                                            Icon {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                visible: winItem.iconSrc === ""
                                                text: Theme.icons.app
                                                size: Math.max(10, Math.min(26, winItem.height * 0.35))
                                                color: Theme.icon
                                            }
                                            Label {
                                                width: parent.width
                                                visible: winItem.height > 56 && winItem.width > 48
                                                horizontalAlignment: Text.AlignHCenter
                                                text: winItem.appName
                                                color: Theme.fg
                                                font.pixelSize: Theme.fontSmall
                                            }
                                        }
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusSmall
                                        color: "transparent"
                                        // Outlined only under the pointer, so it isn't mistaken for the selection
                                        border.width: Theme.focusWidth
                                        border.color: winMouse.containsMouse ? Theme.focusRing : "transparent"
                                    }

                                    MouseArea {
                                        id: winMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                        cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                        property point pressAt: Qt.point(0, 0)

                                        onPressed: e => {
                                            if (e.button === Qt.MiddleButton) { Overview.closeWindow(winItem.modelData); return }
                                            pressAt = mapToItem(panel, e.x, e.y)
                                        }
                                        onPositionChanged: e => {
                                            if (!(pressedButtons & Qt.LeftButton)) return
                                            const p = mapToItem(panel, e.x, e.y)
                                            if (!win.dragging && Math.hypot(p.x - pressAt.x, p.y - pressAt.y) < 6) return
                                            if (!win.dragging) {
                                                ghost.iconSrc = winItem.iconSrc
                                                ghost.width = Math.min(winItem.width, 110)
                                                ghost.height = Math.min(winItem.height, 70)
                                                win.dragging = winItem.modelData
                                            }
                                            win.dragAt = p
                                            win.dropIndex = win.tileAt(p)
                                        }
                                        onReleased: e => {
                                            if (e.button !== Qt.LeftButton) return
                                            if (win.dragging) {
                                                const target = win.spaces[win.dropIndex]
                                                if (target && target.id !== tile.modelData.id) Overview.moveWindow(win.dragging, target.id)
                                                win.dragging = null
                                                win.dropIndex = -1
                                            } else {
                                                Overview.focusWindow(winItem.modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusLarge
                                color: "transparent"
                                // The selected workspace (or the one a window is dropped on) gets the focus
                                // ring; the rest a hairline, as the cards in Settings
                                border.width: Theme.focusWidth
                                border.color: tile.dropHere || (tile.picked && !win.dragging) ? Theme.focusRing : Theme.hairline
                                Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusLarge
                                visible: tile.dropHere
                                color: Qt.alpha(Theme.accent, 0.25)
                            }
                        }

                        // Under the picture: the number, and how many windows
                        RowLayout {
                            anchors { top: screenBox.bottom; topMargin: 5; left: parent.left; right: parent.right; leftMargin: 2; rightMargin: 2 }
                            spacing: 6
                            Label {
                                text: tile.ws ? String(tile.modelData.id) : "New"
                                color: tile.current || tile.picked ? Theme.accentLight : Theme.fg
                                font.weight: Font.DemiBold
                                font.pixelSize: Theme.fontLabel
                            }
                            Label {
                                Layout.fillWidth: true
                                text: tile.ws === null ? "empty workspace"
                                    : tile.windows.length === 0 ? "empty"
                                    : tile.windows.length === 1 ? (tile.windows[0].title ?? "1 window")
                                    : tile.windows.length + " windows"
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontSmall
                            }
                        }

                        // Under the windows: a click on the empty part goes to the workspace
                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: if (!win.dragging) win.selected = tile.index
                            onClicked: Overview.go(tile.modelData.id)
                        }
                    }
                }
            }

            // What follows the pointer while dragging a window
            Rectangle {
                id: ghost
                property string iconSrc: ""
                visible: win.dragging !== null
                x: win.dragAt.x - width / 2
                y: win.dragAt.y - height / 2
                z: 10
                radius: Theme.radiusMedium
                color: Qt.alpha(Theme.accent, 0.55)
                border.width: 1
                border.color: Theme.accentLight
                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 28
                    source: ghost.iconSrc
                    visible: ghost.iconSrc !== ""
                }
            }
        }
    }
}
