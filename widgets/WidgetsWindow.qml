import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services

// Widgets on the desktop layer, shown only while this monitor is on the widget
// workspace (Config.widgetWorkspace). Windows opened there cover them as usual.
//
// Three columns of cards and the work week across the top or bottom; where each card goes is
// yours, saved to ~/.local/share/islet/widgets.json. Keys, with no windows open there:
//   h j k l        pick a card                Enter   use it (week: days, notes: type, media: play)
//   H J K L        move the picked card       Esc     back out of a card
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    // Look the monitor up by name from modelData (not `screen`, which changes as the window maps).
    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === modelData.name) ?? null
    readonly property bool shown: (monitor?.activeWorkspace?.id ?? -1) === Config.widgetWorkspace
    visible: shown || content.opacity > 0

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "islet-widgets"
    WlrLayershell.layer: WlrLayer.Bottom
    // On the widget workspace with no windows: the keyboard, for moving around the widgets.
    // Otherwise only when clicked (the notes). Never while the scratchpad is open over it.
    readonly property bool empty: (monitor?.activeWorkspace?.toplevels?.values?.length ?? 0) === 0
    property string special: monitor?.lastIpcObject?.specialWorkspace?.name ?? ""
    property bool lettingGo: false
    WlrLayershell.keyboardFocus: shown && empty && special === "" && !lettingGo
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const f = event.data.split(",")
            // The scratchpad opening or closing on this monitor ("special:name,monitor")
            if (event.name === "activespecial") {
                if (f[1] === win.modelData.name) win.special = f[0]
                return
            }
            // A window opening here (or in the scratchpad) gets the keyboard: Hyprland won't
            // move it off an exclusive layer. Not one opening elsewhere: focusing that would
            // switch workspace.
            if (event.name !== "openwindow" || !win.shown || !content.Window.active) return
            const ws = f[1] ?? ""
            if (ws !== String(win.monitor?.activeWorkspace?.name ?? "") && !ws.startsWith("special")) return
            focusNew.address = "0x" + f[0]
            win.lettingGo = true
            focusNew.restart()
            letGo.restart()
        }
    }
    Timer {
        id: focusNew
        property string address
        interval: 50
        onTriggered: Hypr.dispatch(`hl.dsp.focus({ window = "address:${address}" })`)
    }
    // Long enough for the new window to count as being here (then `empty` keeps it released)
    Timer { id: letGo; interval: 1000; onTriggered: win.lettingGo = false }
    // The island had the keyboard (launcher, a picker, …): Hyprland won't hand it back to a
    // layer that already asked, so ask again once the island lets go.
    readonly property bool islandKeys: Auth.open || Launcher.open || Mirror.open || Wifi.open || Bt.open
        || Sound.open || Tray.open || Shifts.open || IslandState.keyboard
    onIslandKeysChanged: if (!islandKeys) { lettingGo = true; reask.restart() }
    Timer { id: reask; interval: 80; onTriggered: win.lettingGo = false }

    // Only the widget area takes input; the rest of the desktop keeps the selection box.
    mask: Region { item: content }

    Item {
        id: content
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 14
        width: 1060
        height: 650

        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : Theme.enterScale
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }

        readonly property int gap: 14
        readonly property int colW: (width - 2 * gap) / 3
        readonly property int weekH: 150
        readonly property int colsH: height - weekH - gap

        // ---- the arrangement ----
        readonly property var defaultLayout: ({
            cols: [["clock", "media"], ["calendar", "notes"], ["notifications", "github"]],
            week: "bottom"
        })
        property var layout: defaultLayout
        readonly property var names: ["clock", "media", "calendar", "notes", "notifications", "github"]
        // Cards that look right at one height; the rest share what's left of their column
        readonly property var fixedH: ({ clock: 170, calendar: 245, notifications: 215 })

        function valid(l) {
            if (!l || !Array.isArray(l.cols) || l.cols.length !== 3 || !["top", "bottom"].includes(l.week)) return false
            if (l.cols.some(c => !Array.isArray(c) || c.length !== 2)) return false
            const all = [].concat(...l.cols)
            return all.length === names.length && names.every(n => all.includes(n))
        }
        function setLayout(l) {
            layout = l
            store.setText(JSON.stringify(l))
        }
        FileView {
            id: store
            path: Quickshell.env("HOME") + "/.local/share/islet/widgets.json"
            printErrors: false
            onLoaded: {
                try { const l = JSON.parse(text()); if (content.valid(l)) content.layout = l } catch (e) {}
            }
        }

        // name -> { x, y, w, h, col, row }
        readonly property var rects: {
            const out = {}
            const top = layout.week === "top" ? weekH + gap : 0
            layout.cols.forEach((col, c) => {
                const n = col.length
                if (!n) return
                const avail = colsH - gap * (n - 1)
                const fixed = col.filter(x => fixedH[x]).reduce((t, x) => t + fixedH[x], 0)
                const flex = col.filter(x => !fixedH[x]).length
                let hs
                if (flex > 0 && avail - fixed >= 140 * flex)
                    hs = col.map(x => fixedH[x] ?? (avail - fixed) / flex)
                else {
                    // Too full (or nothing flexible): everything scales to fit
                    const nominal = col.map(x => fixedH[x] ?? 200)
                    const sum = nominal.reduce((a, b) => a + b, 0)
                    hs = nominal.map(h => h * avail / sum)
                }
                let y = top
                col.forEach((x, i) => {
                    out[x] = { x: c * (colW + gap), y: y, w: colW, h: hs[i], col: c, row: i }
                    y += hs[i] + gap
                })
            })
            out.week = { x: 0, y: layout.week === "top" ? 0 : colsH + gap, w: width, h: weekH, col: -1, row: -1 }
            return out
        }

        // ---- the cards ----
        readonly property var components: ({
            clock: clockC, media: mediaC, calendar: calendarC, notes: notesC,
            notifications: notificationsC, github: githubC, week: weekC
        })
        Component { id: clockC; ClockWidget {} }
        Component { id: mediaC; MediaWidget {} }
        Component { id: calendarC; CalendarWidget {} }
        Component { id: notesC; NotesWidget { onLeave: nav.forceActiveFocus() } }
        Component { id: notificationsC; NotificationsWidget {} }
        Component { id: githubC; GithubWidget {} }
        Component { id: weekC; WorkWeekWidget { onLeave: nav.forceActiveFocus() } }

        property var cards: ({})
        Repeater {
            model: content.names.concat(["week"])
            Loader {
                id: slot
                required property string modelData
                readonly property var r: content.rects[modelData]
                sourceComponent: content.components[modelData]
                x: r.x; y: r.y; width: r.w; height: r.h
                Behavior on x { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
                Behavior on y { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
                Behavior on width { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
                Behavior on height { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
                onLoaded: { const c = content.cards; c[modelData] = item; content.cards = c }

                // Picked: lit up a little, with Hyprland's focused-window border round it
                // (active_border in hyprland.lua: rgba(ded5ffe6), 2 px)
                readonly property bool picked: content.picking && content.sel === modelData
                Rectangle {
                    anchors { fill: parent; margins: -2 }
                    z: 1
                    radius: Theme.radiusPanel
                    color: Theme.fill
                    border.width: Theme.focusWidth
                    border.color: Theme.focusRing
                    opacity: slot.picked ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
                }
            }
        }

        // ---- picking and moving with the keys ----
        property string sel: "week"
        property int lastCol: 1          // the column you came from, for coming back up from the week
        readonly property bool picking: nav.activeFocus

        function colOf(name) { return layout.cols.findIndex(c => c.includes(name)) }
        function centre(name) { const r = rects[name]; return r ? r.y + r.h / 2 : 0 }

        function go(dx, dy) {
            const cols = layout.cols
            if (sel === "week") {
                const toward = layout.week === "bottom" ? -1 : 1
                if (dy !== toward) return
                let c = lastCol
                if (!cols[c].length) c = cols.findIndex(x => x.length)
                if (c < 0) return
                sel = toward < 0 ? cols[c][cols[c].length - 1] : cols[c][0]
                return
            }
            const c = colOf(sel), i = cols[c].indexOf(sel)
            if (dx) {
                // The next column that has cards, at the card nearest this height
                for (let t = c + dx; t >= 0 && t < 3; t += dx) {
                    if (!cols[t].length) continue
                    const y = centre(sel)
                    sel = cols[t].reduce((best, x) => Math.abs(centre(x) - y) < Math.abs(centre(best) - y) ? x : best)
                    lastCol = t
                    return
                }
                return
            }
            const j = i + dy
            if (j >= 0 && j < cols[c].length) sel = cols[c][j]
            else if ((j < 0 && layout.week === "top") || (j >= cols[c].length && layout.week === "bottom")) {
                lastCol = c
                sel = "week"
            }
        }

        function move(dx, dy) {
            const l = { cols: layout.cols.map(c => c.slice()), week: layout.week }
            if (sel === "week") {
                if (dy < 0) l.week = "top"
                else if (dy > 0) l.week = "bottom"
                else return
            } else {
                const c = colOf(sel), i = l.cols[c].indexOf(sel)
                if (dx) {
                    // Swap places with the card beside it (the nearest in height), so every
                    // column keeps its two cards
                    const t = c + dx
                    if (t < 0 || t > 2) return
                    const y = centre(sel)
                    const other = l.cols[t].reduce((best, x) => Math.abs(centre(x) - y) < Math.abs(centre(best) - y) ? x : best)
                    const j = l.cols[t].indexOf(other)
                    l.cols[t][j] = sel
                    l.cols[c][i] = other
                    lastCol = t
                } else {
                    const j = i + dy
                    if (j < 0 || j >= l.cols[c].length) return
                    l.cols[c][i] = l.cols[c][j]
                    l.cols[c][j] = sel
                }
            }
            setLayout(l)
        }

        function use() {
            const card = cards[sel]
            if (sel === "week") card.focusKeys()
            else if (sel === "notes") card.edit()
            else if (sel === "media") Media.toggle()
        }

        Item {
            id: nav
            focus: true
            Keys.onPressed: e => {
                const k = e.key
                const dx = k === Qt.Key_H || k === Qt.Key_Left ? -1 : k === Qt.Key_L || k === Qt.Key_Right ? 1 : 0
                const dy = k === Qt.Key_K || k === Qt.Key_Up ? -1 : k === Qt.Key_J || k === Qt.Key_Down ? 1 : 0
                if (dx || dy) {
                    if (e.modifiers & Qt.ShiftModifier) content.move(dx, dy)
                    else content.go(dx, dy)
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) content.use()
                else return
                e.accepted = true
            }
        }
    }
}
