import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// The desktop: a transparent layer just above the wallpaper and below all windows.
// Windows-style icons for what's in ~/Desktop (first monitor only), plus the click-and-drag
// selection box on every monitor.
//   click / Ctrl+click / drag a box   select        double-click or Enter   open
//   drag icons                        move them (onto a folder: move into it; onto the Recycle Bin: trash)
//   right-click                       menu: new folder, new text file, add an app, paste, …
//   h/j/k/l or arrows move the selection (Shift adds) · SUPER+H focuses the desktop
//   F2 rename · Delete to Trash · Ctrl+A/C/V · drop files from a file manager to copy them here
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "islet-desktop"
    // Under the gadgets (they're on the bottom layer too), but over them while the right-click
    // menu shows, so it isn't hidden behind one: until it has faded out
    WlrLayershell.layer: menu.visible ? WlrLayer.Top : WlrLayer.Bottom
    // Takes the keyboard only when you click the desktop (for F2, Delete, Ctrl+C, …)
    WlrLayershell.keyboardFocus: !hasIcons || lettingGo ? WlrKeyboardFocus.None
                               : grabbed ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    // SUPER+H takes the keyboard for the desktop until you open something, press Esc, click,
    // or leave the workspace
    property bool grabbed: false
    // Letting go: give up the keyboard entirely for a moment, so Hyprland hands it back to a
    // window (going straight to on-demand, the desktop keeps it and nothing is focused)
    property bool lettingGo: false
    function release(always) {
        if (!grabbed && !(always && keys.Window.active)) return
        grabbed = false
        lettingGo = true
        letGo.restart()
    }
    Timer { id: letGo; interval: 150; onTriggered: win.lettingGo = false }
    Connections {
        target: Desktop
        function onFocusRequested() {
            if (!win.hasIcons) return
            win.grabbed = true
            keys.forceActiveFocus()
            if (win.selection.length === 0) win.moveSelection(0, 0)   // something to start from
        }
    }
    Connections {
        target: win.monitor
        // Leaving (or coming back to) the desktop starts fresh: nothing selected, no menu open
        function onActiveWorkspaceChanged() {
            win.release(true)
            menu.close()
            if (win.renaming !== "") keys.forceActiveFocus()   // a rename in progress is kept, as on blur
            win.selection = []
            win.cursor = ""
        }
    }
    // A window took focus (opened from the launcher, say): it gets the keyboard
    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { win.release(true) }
    }
    // A window opened while the desktop holds the keyboard (on an empty workspace, after you
    // closed its last window): Hyprland leaves the keyboard here, so hand it to the new window
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "openwindow" || !(win.grabbed || keys.Window.active)) return
            focusNew.address = "0x" + event.data.split(",")[0]
            win.release(true)
            focusNew.restart()
        }
    }
    Timer {
        id: focusNew
        property string address
        interval: 50   // once the desktop has let go of the keyboard
        onTriggered: Hypr.dispatch(`hl.dsp.focus({ window = "address:${address}" })`)
    }

    // Icons live on the first monitor.
    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === modelData.name) ?? null
    readonly property bool hasIcons: modelData === Quickshell.screens[0]
    readonly property bool iconsShown: hasIcons

    // ---- grid ----
    readonly property int cellW: 92
    readonly property int cellH: 100
    readonly property int padLeft: 10
    readonly property int padTop: 8
    readonly property int cols: Math.max(1, Math.floor((width - padLeft * 2) / cellW))
    readonly property int rows: Math.max(1, Math.floor((height - padTop - 10) / cellH))
    function cellX(c) { return padLeft + c * cellW }
    function cellY(r) { return padTop + r * cellH }

    // name -> [col, row] for every item on the desktop
    property var place: ({})
    function layout() {
        if (!hasIcons || !Desktop.loaded || !Desktop.positionsLoaded || width <= 0) return
        const saved = Desktop.positions, out = {}, taken = new Set()
        const key = (c, r) => c + "," + r
        let added = false
        for (const it of Desktop.items) {
            const p = saved[it.name]
            if (p && p[0] < cols && p[1] < rows && !taken.has(key(p[0], p[1]))) {
                out[it.name] = p
                taken.add(key(p[0], p[1]))
            }
        }
        // Newcomers fill the first free spot, top to bottom, then left to right
        let c = 0, r = 0
        for (const it of Desktop.items) {
            if (out[it.name]) continue
            while (taken.has(key(c, r)) && c < cols) { if (++r >= rows) { r = 0; c++ } }
            const spot = c < cols ? [c, r] : [cols - 1, rows - 1]   // a full desktop piles up in the corner
            out[it.name] = spot
            taken.add(key(spot[0], spot[1]))
            added = true
        }
        place = out
        // Forget the spots of files that are gone (but not one that is mid-rename)
        const pending = Desktop.renamedTo
        if (pending !== "" && out[pending]) Desktop.renamedTo = ""
        const keep = pending !== "" && !out[pending] && saved[pending] ? { [pending]: saved[pending] } : {}
        const stale = Object.keys(saved).some(n => !out[n] && !keep[n])
        if (added || stale) Desktop.savePositions(Object.assign(keep, out))
    }
    Connections {
        target: Desktop
        function onItemsChanged() {
            win.layout()
            // Drop names that are gone from the selection; start renaming what you just made
            win.selection = win.selection.filter(n => Desktop.items.some(i => i.name === n))
            if (Desktop.justMade !== "" && Desktop.items.some(i => i.name === Desktop.justMade)) {
                win.selection = [Desktop.justMade]
                win.renaming = Desktop.justMade
                Desktop.justMade = ""
            }
        }
        function onPositionsChanged() { win.layout() }
        function onLoadedChanged() { win.layout() }
        function onPositionsLoadedChanged() { win.layout() }
    }
    onColsChanged: layout()
    onRowsChanged: layout()

    // ---- selection, dragging, renaming ----
    property var selection: []          // names
    property string renaming: ""
    property point dragDelta: Qt.point(0, 0)
    property bool dragging: false
    property string dropFolder: ""      // folder under the pointer while dragging icons

    function isSelected(name) { return selection.includes(name) }
    function itemAt(x, y) {
        const c = Math.floor((x - padLeft) / cellW), r = Math.floor((y - padTop) / cellH)
        return Desktop.items.find(i => { const p = place[i.name]; return p && p[0] === c && p[1] === r }) ?? null
    }
    function selectedItems() { return Desktop.items.filter(i => selection.includes(i.name)) }

    // Put the dragged icons where they were let go, snapping to the grid
    function finishDrag(px, py) {
        const moving = selectedItems()
        if (dropFolder !== "") {
            const folder = Desktop.items.find(i => i.name === dropFolder)
            const paths = Desktop.files(moving).map(i => i.path)
            if (folder?.bin) { Desktop.trash(paths); selection = selection.filter(n => n === Desktop.binName) }
            // Onto a drive: copied, as between drives on any desktop; the desktop keeps its own
            else if (folder?.drive && paths.length) Quickshell.execDetached(["cp", "-rn", "--", ...paths, folder.path + "/"])
            else if (folder && paths.length) Quickshell.execDetached(["mv", "-n", "--", ...paths, folder.path + "/"])
            dropFolder = ""
            if (paths.length) return   // only the Recycle Bin or drives were dragged: they just move
        }
        const key = (c, r) => c + "," + r
        const taken = new Set(Desktop.items.filter(i => !selection.includes(i.name) && place[i.name])
                                          .map(i => key(place[i.name][0], place[i.name][1])))
        const p = Object.assign({}, Desktop.positions)
        const dc = Math.round(dragDelta.x / cellW), dr = Math.round(dragDelta.y / cellH)
        for (const it of moving) {
            const from = place[it.name]
            if (!from) continue
            let c = Math.max(0, Math.min(cols - 1, from[0] + dc))
            let r = Math.max(0, Math.min(rows - 1, from[1] + dr))
            // Taken: the nearest free spot
            if (taken.has(key(c, r))) {
                let best = null, bestD = Infinity
                for (let cc = 0; cc < cols; cc++) for (let rr = 0; rr < rows; rr++) {
                    if (taken.has(key(cc, rr))) continue
                    const d = (cc - c) ** 2 + (rr - r) ** 2
                    if (d < bestD) { bestD = d; best = [cc, rr] }
                }
                if (!best) continue
                ;[c, r] = best
            }
            taken.add(key(c, r))
            p[it.name] = [c, r]
        }
        Desktop.savePositions(p)
    }

    function openSelected() { const list = selectedItems(); release(); for (const it of list) Desktop.open(it) }

    // h/j/k/l or the arrows: select the nearest icon that way (Shift adds it to the selection).
    // (0, 0) picks the icon nearest the top-left.
    property string cursor: ""      // the icon the keys move from
    function moveSelection(dx, dy, extend) {
        const placed = Desktop.items.filter(i => place[i.name])
        if (!placed.length) return
        const from = place[cursor] && selection.includes(cursor) ? place[cursor]
                   : selection.length ? place[selection[selection.length - 1]] : null
        let best = null
        if (!from || (dx === 0 && dy === 0)) {
            best = placed.slice().sort((a, b) => (place[a.name][0] + place[a.name][1]) - (place[b.name][0] + place[b.name][1])
                                                 || place[a.name][0] - place[b.name][0])[0]
        } else {
            let bestScore = Infinity
            for (const it of placed) {
                const p = place[it.name]
                const along = dx ? (p[0] - from[0]) * dx : (p[1] - from[1]) * dy
                const off = dx ? Math.abs(p[1] - from[1]) : Math.abs(p[0] - from[0])
                if (along <= 0) continue
                const score = along + off * 3    // stay in the same row/column when there's one
                if (score < bestScore) { bestScore = score; best = it }
            }
        }
        if (!best) return
        cursor = best.name
        selection = extend ? selection.filter(n => n !== best.name).concat([best.name]) : [best.name]
    }
    function trashSelected() { Desktop.trash(Desktop.files(selectedItems()).map(i => i.path)); selection = [] }
    function copySelected() { Desktop.copyToClipboard(Desktop.files(selectedItems()).map(i => i.path)) }
    function startRename() {
        if (selection.length === 1 && !Desktop.special(Desktop.items.find(i => i.name === selection[0]))) renaming = selection[0]
    }

    // ---- empty desktop: selection box, right-click menu, keys ----
    MouseArea {
        id: area
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        property point start: Qt.point(0, 0)
        property point end: Qt.point(0, 0)
        property var before: []      // selection when the box started (Ctrl adds to it)

        onPressed: e => {
            menu.close()
            win.renaming = ""
            win.grabbed = false   // clicked: the keyboard stays, on demand as usual
            if (win.hasIcons) keys.forceActiveFocus()
            if (e.button === Qt.RightButton) {
                win.selection = []
                menu.openAt(e.x, e.y, null)
                return
            }
            before = (e.modifiers & Qt.ControlModifier) ? win.selection : []
            win.selection = before
            start = Qt.point(e.x, e.y)
            end = start
            box.opacity = 1
        }
        onPositionChanged: e => {
            if (!pressed || box.opacity === 0) return
            end = Qt.point(e.x, e.y)
            if (!win.iconsShown) return
            // Select every icon the box touches
            const x0 = Math.min(start.x, end.x), x1 = Math.max(start.x, end.x)
            const y0 = Math.min(start.y, end.y), y1 = Math.max(start.y, end.y)
            const hit = Desktop.items.filter(i => {
                const p = win.place[i.name]
                if (!p) return false
                const ix = win.cellX(p[0]) + 4, iy = win.cellY(p[1]) + 2
                return ix < x1 && ix + win.cellW - 8 > x0 && iy < y1 && iy + win.cellH - 4 > y0
            }).map(i => i.name)
            win.selection = before.concat(hit.filter(n => !before.includes(n)))
        }
        onReleased: box.opacity = 0
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: e => {
            const ctrl = e.modifiers & Qt.ControlModifier
            const shift = e.modifiers & Qt.ShiftModifier
            const dir = ctrl ? null : ({ [Qt.Key_H]: [-1, 0], [Qt.Key_Left]: [-1, 0], [Qt.Key_L]: [1, 0], [Qt.Key_Right]: [1, 0],
                                         [Qt.Key_K]: [0, -1], [Qt.Key_Up]: [0, -1], [Qt.Key_J]: [0, 1], [Qt.Key_Down]: [0, 1] })[e.key]
            if (dir) win.moveSelection(dir[0], dir[1], shift)
            else if (e.key === Qt.Key_Escape) {   // one thing per press: the menu, a grabbed icon, the selection
                if (menu.opacity > 0) menu.close()
                else if (win.grabbed) win.release()
                else win.selection = []
            }
            else if (e.key === Qt.Key_Delete) win.trashSelected()
            else if (e.key === Qt.Key_F2) win.startRename()
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.openSelected()
            else if (ctrl && e.key === Qt.Key_A) win.selection = Desktop.items.map(i => i.name)
            else if (ctrl && e.key === Qt.Key_C) win.copySelected()
            else if (ctrl && e.key === Qt.Key_V) Desktop.paste()
            else if (ctrl && e.key === Qt.Key_N) Desktop.newFolder()
            else return
            e.accepted = true
        }
    }

    // Files dragged in from a file manager are copied onto the desktop
    DropArea {
        anchors.fill: parent
        enabled: win.iconsShown
        keys: ["text/uri-list"]
        onDropped: d => { if (d.hasUrls) { Desktop.copyIn(d.urls); d.acceptProposedAction() } }
    }

    // ---- the icons ----
    Item {
        id: icons
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.iconsShown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionMedium } }

        Repeater {
            model: win.hasIcons ? Desktop.items : []

            delegate: Item {
                id: icon
                required property var modelData
                readonly property var spot: win.place[modelData.name] ?? null
                readonly property bool selected: win.isSelected(modelData.name)
                readonly property bool moving: win.dragging && selected
                readonly property bool renamingThis: win.renaming === modelData.name
                readonly property bool dropTarget: win.dropFolder === modelData.name

                visible: spot !== null
                width: win.cellW - 8
                height: win.cellH - 4
                x: (spot ? win.cellX(spot[0]) : 0) + 4 + (moving ? win.dragDelta.x : 0)
                y: (spot ? win.cellY(spot[1]) : 0) + 2 + (moving ? win.dragDelta.y : 0)
                z: moving ? 2 : selected ? 1 : 0
                opacity: moving ? 0.75 : 1
                // Glide into place after a drop or a new layout (not while following the pointer)
                Behavior on x { enabled: !win.dragging; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
                Behavior on y { enabled: !win.dragging; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusMedium
                    color: icon.dropTarget ? Qt.alpha(Theme.accent, 0.6)
                         : icon.selected ? Qt.alpha(Theme.accent, 0.5)
                         : iconMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : "transparent"
                    border.width: icon.selected || icon.dropTarget ? 1 : 0
                    border.color: Qt.alpha(Theme.accentLight, 0.7)
                    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                }

                // Picture: a thumbnail for images, else the theme's icon
                Item {
                    id: pic
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 8
                    width: 48; height: 48

                    readonly property string iconName: Desktop.iconName(icon.modelData)
                    readonly property string iconSrc: iconName.startsWith("/") ? "file://" + iconName
                                                    : Quickshell.iconPath(iconName, "text-x-generic")
                    Image {
                        id: thumb
                        anchors.fill: parent
                        visible: Desktop.isImage(icon.modelData) && status === Image.Ready
                        source: Desktop.isImage(icon.modelData)
                            ? "file://" + icon.modelData.path.split("/").map(encodeURIComponent).join("/") : ""
                        sourceSize: Qt.size(96, 96)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                        smooth: true
                    }
                    IconImage {
                        anchors.fill: parent
                        visible: !thumb.visible
                        source: pic.iconSrc
                        asynchronous: true
                    }
                    // Apps get Windows' little shortcut arrow
                    Rectangle {
                        visible: Desktop.isApp(icon.modelData)
                        anchors { left: parent.left; bottom: parent.bottom; leftMargin: -2; bottomMargin: -2 }
                        width: 16; height: 16; radius: 4
                        color: Theme.fg
                        Icon { anchors.centerIn: parent; size: Theme.iconSmall; text: Theme.icons.open; color: Theme.ink }
                    }
                }

                // The name on a small dark glass chip, so it reads on any wallpaper
                Rectangle {
                    visible: !icon.renamingThis
                    anchors { horizontalCenter: name.horizontalCenter; top: name.top; topMargin: -2 }
                    width: name.contentWidth + 10
                    height: name.contentHeight + 4
                    radius: Theme.radiusSmall
                    color: Qt.rgba(0, 0, 0, icon.selected ? 0 : 0.38)
                }
                Text {
                    id: name
                    visible: !icon.renamingThis
                    anchors { top: pic.bottom; topMargin: 7; horizontalCenter: parent.horizontalCenter }
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    text: Desktop.label(icon.modelData)
                    color: "white"
                    font.family: Theme.font
                    font.pixelSize: Theme.fontLabel
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: icon.selected ? 4 : 2
                    elide: Text.ElideRight
                }

                // Inline rename (F2, the menu, or a new folder): Enter keeps it, Esc cancels
                Rectangle {
                    visible: icon.renamingThis
                    anchors { top: pic.bottom; topMargin: 4; horizontalCenter: parent.horizontalCenter }
                    width: win.cellW + 20
                    height: editor.contentHeight + 8
                    radius: Theme.radiusSmall
                    color: Theme.popover
                    border.width: Theme.focusWidth
                    border.color: Theme.focusRing
                    z: 3

                    TextInput {
                        id: editor
                        anchors { fill: parent; margins: 4 }
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: TextInput.WrapAnywhere
                        color: Theme.fg
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.onAccent
                        font.family: Theme.font
                        font.pixelSize: Theme.fontLabel
                        onAccepted: { Desktop.rename(icon.modelData, text); win.renaming = ""; keys.forceActiveFocus() }
                        Keys.onEscapePressed: { win.renaming = ""; keys.forceActiveFocus() }
                        onActiveFocusChanged: if (!activeFocus && icon.renamingThis) { Desktop.rename(icon.modelData, text); win.renaming = "" }
                    }
                }
                onRenamingThisChanged: if (renamingThis) {
                    editor.text = modelData.name
                    editor.forceActiveFocus()
                    // Select the name without its extension, as Windows does
                    const dot = modelData.dir ? -1 : modelData.name.lastIndexOf(".")
                    editor.select(0, dot > 0 ? dot : modelData.name.length)
                }

                MouseArea {
                    id: iconMouse
                    anchors.fill: parent
                    enabled: !icon.renamingThis
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                    property point pressAt: Qt.point(0, 0)
                    property bool wasSelected: false

                    onPressed: e => {
                        menu.close()
                        if (win.renaming !== "" && !icon.renamingThis) win.renaming = ""
                        win.grabbed = false
                        keys.forceActiveFocus()
                        const name = icon.modelData.name
                        win.cursor = name
                        wasSelected = icon.selected
                        if (e.modifiers & Qt.ControlModifier) {
                            win.selection = icon.selected ? win.selection.filter(n => n !== name) : win.selection.concat([name])
                        } else if (!icon.selected) {
                            win.selection = [name]
                        }
                        pressAt = mapToItem(icons, e.x, e.y)
                        if (e.button === Qt.RightButton) {
                            const p = mapToItem(icons, e.x, e.y)
                            menu.openAt(p.x, p.y, icon.modelData)
                        }
                    }
                    onPositionChanged: e => {
                        if (!pressed || !(pressedButtons & Qt.LeftButton) || !icon.selected) return
                        const p = mapToItem(icons, e.x, e.y)
                        const d = Qt.point(p.x - pressAt.x, p.y - pressAt.y)
                        if (!win.dragging && Math.hypot(d.x, d.y) < 6) return
                        win.dragging = true
                        win.dragDelta = d
                        // Over a folder that isn't being dragged: drop into it
                        const under = win.itemAt(p.x, p.y)
                        win.dropFolder = under && (under.dir || under.bin) && !win.isSelected(under.name) ? under.name : ""
                    }
                    onReleased: e => {
                        if (win.dragging) {
                            const p = mapToItem(icons, e.x, e.y)
                            win.finishDrag(p.x, p.y)
                            win.dragging = false
                            win.dragDelta = Qt.point(0, 0)
                        } else if (e.button === Qt.LeftButton && !(e.modifiers & Qt.ControlModifier) && wasSelected) {
                            // A plain click on a selected icon leaves just that one selected
                            win.selection = [icon.modelData.name]
                        }
                    }
                    onDoubleClicked: e => { if (e.button === Qt.LeftButton) Desktop.open(icon.modelData) }
                }
            }
        }
    }

    // Selection box
    Rectangle {
        id: box
        x: Math.min(area.start.x, area.end.x)
        y: Math.min(area.start.y, area.end.y)
        width: Math.abs(area.end.x - area.start.x)
        height: Math.abs(area.end.y - area.start.y)
        radius: 3
        color: Qt.alpha(Theme.selection, 0.25)
        border.width: 1
        border.color: Qt.alpha(Theme.selection, 0.9)
        opacity: 0
        visible: opacity > 0
        Behavior on opacity {
            enabled: box.opacity > 0
            NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease }
        }
    }

    // ---- right-click menu ----
    Rectangle {
        id: menu
        property var target: null      // the icon right-clicked, or null for the empty desktop
        property var entries: []
        property bool confirmEmpty: false   // "Empty Recycle Bin" clicked once

        visible: opacity > 0
        opacity: 0
        scale: opacity > 0 ? 1 : Theme.enterScale
        transformOrigin: Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        z: 10
        width: 210
        height: list.implicitHeight + 10
        radius: Theme.radiusLarge
        color: Theme.popover
        border.width: 1
        border.color: Theme.hairline

        function close() { opacity = 0 }
        function openAt(px, py, item) {
            target = item
            const many = win.selection.length > 1
            const sep = { sep: true }
            confirmEmpty = false
            if (item?.bin && !many) entries = [
                { text: "Open", icon: Theme.icons.open, act: () => Desktop.openBin() },
                sep,
                { id: "empty", text: "Empty Recycle Bin", icon: Theme.icons.close, danger: true, enabled: Desktop.binFull,
                  hint: Desktop.binFull ? Desktop.binCount + (Desktop.binCount === 1 ? " item" : " items") : "empty",
                  // Asks once more, as Windows does
                  act: () => { if (!menu.confirmEmpty) { menu.confirmEmpty = true; return false } Desktop.emptyBin() } }
            ]
            else if (item?.drive && !many) entries = [
                { text: "Open", icon: Theme.icons.open, act: () => Drives.open(item.drive) },
                sep,
                { text: Drives.ejecting[item.drive.disk] ? "Ejecting…" : "Eject", icon: Theme.icons.eject,
                  enabled: !Drives.ejecting[item.drive.disk],
                  hint: item.drive.size, act: () => Drives.eject(item.drive) }
            ]
            else if (item) entries = [
                { text: many ? "Open " + win.selection.length + " items" : "Open", icon: Theme.icons.open, act: () => win.openSelected() },
                ...(many ? [] : [{ text: "Rename", icon: Theme.icons.keyboard, hint: "F2", act: () => win.startRename() }]),
                { text: "Copy", icon: Theme.icons.clipboard, hint: "Ctrl+C", act: () => win.copySelected() },
                sep,
                { text: "Move to Trash", icon: Theme.icons.close, hint: "Del", danger: true, act: () => win.trashSelected() }
            ]
            else entries = [
                { text: "New folder", icon: Theme.icons.plus, hint: "Ctrl+N", act: () => Desktop.newFolder() },
                { text: "New text file", icon: Theme.icons.plus, act: () => Desktop.newTextFile() },
                { text: "Add an app…", icon: Theme.icons.app, act: () => Launcher.pickForDesktop() },
                { text: "Paste", icon: Theme.icons.clipboard, hint: "Ctrl+V", act: () => Desktop.paste() },
                sep,
                { text: "Open Desktop folder", icon: Theme.icons.open, act: () => Desktop.openFolder() },
                { text: "Open terminal here", icon: Theme.icons.console, act: () => Desktop.terminalHere() },
                sep,
                { text: "Gadgets…", icon: Theme.icons.widgets, act: () => Quickshell.execDetached(["qs", "ipc", "-p", Quickshell.shellDir, "call", "gadgets", "gallery"]) }
            ]
            x = Math.min(px, win.width - width - 6)
            y = Math.min(py, win.height - (entries.length * 32 + 20) - 6)
            opacity = 1
        }

        // Clicks on the menu stay on the menu
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        Column {
            id: list
            anchors { fill: parent; margins: 5 }
            Repeater {
                model: menu.entries
                delegate: Item {
                    id: entry
                    required property var modelData
                    // White text: hovered, or "Empty Recycle Bin" waiting for its second click
                    readonly property bool hot: entryMouse.containsMouse || (modelData.id === "empty" && menu.confirmEmpty)
                    width: list.width
                    height: modelData.sep ? 9 : 30

                    Rectangle {
                        visible: entry.modelData.sep === true
                        anchors.centerIn: parent
                        width: parent.width - 16; height: 1
                        color: Theme.hairline
                    }
                    Rectangle {
                        visible: !entry.modelData.sep
                        anchors.fill: parent
                        radius: Theme.radiusMedium
                        opacity: entry.modelData.enabled === false ? 0.4 : 1
                        color: entry.modelData.id === "empty" && menu.confirmEmpty ? Theme.red
                             : entryMouse.containsMouse ? (entry.modelData.danger ? Qt.alpha(Theme.red, 0.55) : Qt.alpha(Theme.accent, 0.55)) : "transparent"

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 10
                            Icon {
                                size: Theme.iconMedium
                                text: entry.modelData.icon ?? ""
                                color: entry.hot ? Theme.onAccent : entry.modelData.danger ? Theme.red : Theme.icon
                            }
                            Label {
                                Layout.fillWidth: true
                                text: entry.modelData.id === "empty" && menu.confirmEmpty ? "Click again to empty" : (entry.modelData.text ?? "")
                                color: entry.hot ? Theme.onAccent : Theme.fg
                            }
                            Label {
                                text: entry.modelData.hint ?? ""
                                color: entry.hot ? Theme.onAccent : Theme.fgDim
                                font.pixelSize: Theme.fontSmall
                            }
                        }
                        MouseArea {
                            id: entryMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor   // as in the tray's menus
                            enabled: !entry.modelData.sep && entry.modelData.enabled !== false
                            // An action that returns false keeps the menu open (a second click confirms)
                            onClicked: { if (entry.modelData.act() !== false) menu.close() }
                        }
                    }
                }
            }
        }
    }
}
