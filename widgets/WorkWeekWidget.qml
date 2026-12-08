import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// Your work week (Shifts) across the bottom of the widget workspace: each day's shifts and
// hours, today outlined, the shift you're on filling up. Arrows change the week, + adds a
// shift (in the launcher), and clicking a day opens the schedule in the island on that day.
// Keys (Enter on it, from the widget workspace): h/l day, k/j week, t today, Enter opens
// the day in the schedule, a adds a shift on it, Esc goes back to the widgets.
Card {
    id: card

    property int offset: 0   // weeks from this one (its own; the island's schedule keeps its own)
    readonly property real now: Shifts.now
    readonly property real weekStart: {
        const t = new Date(now)
        return new Date(t.getFullYear(), t.getMonth(), t.getDate() - (t.getDay() + 6) % 7 + offset * 7).getTime()
    }
    function dayStart(i) {
        const d = new Date(weekStart)
        return new Date(d.getFullYear(), d.getMonth(), d.getDate() + i).getTime()   // DST-safe
    }
    readonly property var days: {
        const out = []
        const today = new Date(now).toDateString()
        for (let i = 0; i < 7; i++) {
            const a = dayStart(i), b = dayStart(i + 1)
            out.push({
                index: i,
                start: a,
                shifts: Shifts.shifts.filter(s => s.start >= a && s.start < b),
                isToday: new Date(a).toDateString() === today,
                past: b <= now
            })
        }
        return out
    }
    readonly property real total: days.reduce((t, d) => t + d.shifts.reduce((h, s) => h + Shifts.hours(s), 0), 0)

    // The day the keys are on
    property int sel: todayIndex
    readonly property int todayIndex: (new Date(now).getDay() + 6) % 7
    readonly property bool keyboard: keys.activeFocus
    function focusKeys() { keys.forceActiveFocus() }
    function moveDay(d) {
        let i = sel + d
        if (i < 0) { offset--; i = 6 } else if (i > 6) { offset++; i = 0 }
        sel = i
    }
    function addOn(i) {
        Shifts.weekOffset = offset
        Shifts.pickDay(i)
        Shifts.addInLauncher()
    }
    signal leave()
    Item {
        id: keys
        Keys.onPressed: e => {
            const k = e.key
            if (k === Qt.Key_H || k === Qt.Key_Left) card.moveDay(-1)
            else if (k === Qt.Key_L || k === Qt.Key_Right) card.moveDay(1)
            else if (k === Qt.Key_K || k === Qt.Key_Up) card.offset--
            else if (k === Qt.Key_J || k === Qt.Key_Down) card.offset++
            else if (k === Qt.Key_T) { card.offset = 0; card.sel = card.todayIndex }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) card.openDay(card.sel)
            else if (k === Qt.Key_A) card.addOn(card.sel)
            else if (k === Qt.Key_Escape) card.leave()
            else return
            e.accepted = true
        }
    }

    function openDay(i) {
        Shifts.show()
        Shifts.weekOffset = offset
        Shifts.pickDay(i)
    }
    function hoursText(h) { return (Math.round(h * 10) / 10) + " h" }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // ---- header: the week, its hours, what's next ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            WorkIcon { size: Theme.iconMedium }
            Label { text: "Work week"; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
            Label {
                text: {
                    const a = new Date(card.weekStart), b = new Date(card.dayStart(6))
                    return a.getMonth() === b.getMonth()
                        ? a.getDate() + " – " + Qt.formatDate(b, "d MMM")
                        : Qt.formatDate(a, "d MMM") + " – " + Qt.formatDate(b, "d MMM")
                }
                color: Theme.fgDim
                // Click: back to this week
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.offset = 0 }
            }
            Label {
                visible: card.total > 0
                text: "·  " + card.hoursText(card.total)
                color: Theme.fgDim
            }
            Item { Layout.fillWidth: true }
            Label {
                text: Shifts.current ? "On shift until " + Shifts.time(Shifts.current.end)
                    : Shifts.next ? "Next: " + Shifts.day(Shifts.next.start) + " " + Shifts.range(Shifts.next) + "  ·  " + Shifts.until(Shifts.next.start)
                    : "No shifts coming up"
                color: Shifts.current ? Theme.accentLight : Theme.fgDim
                elide: Text.ElideRight
                Layout.maximumWidth: 420
            }
            IconButton { icon: Theme.icons.chevronLeft; iconSize: Theme.iconMedium; onClicked: card.offset-- }
            IconButton { icon: Theme.icons.chevronRight; iconSize: Theme.iconMedium; onClicked: card.offset++ }
            IconButton {
                icon: Theme.icons.plus; iconSize: Theme.iconMedium
                // On the day: today this week, else the week's Monday
                onClicked: card.addOn(card.offset === 0 ? card.todayIndex : 0)
            }
        }

        // ---- the seven days ----
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Repeater {
                model: card.days
                Rectangle {
                    id: cell
                    required property var modelData
                    readonly property var d: modelData
                    readonly property bool working: d.shifts.length > 0
                    readonly property var onNow: d.shifts.find(s => s.start <= card.now && s.end > card.now) ?? null
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    radius: Theme.radiusLarge
                    color: cellMouse.containsMouse ? Theme.surfaceHover
                         : working ? Theme.fill : Theme.well
                    readonly property bool picked: card.keyboard && d.index === card.sel
                    border.width: picked ? Theme.focusWidth : d.isToday ? 1.5 : 0
                    border.color: picked ? Theme.focusRing : Qt.alpha(Theme.accentLight, 0.8)
                    opacity: d.past && !d.isToday && !picked ? 0.5 : 1
                    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }

                    ColumnLayout {
                        anchors { fill: parent; margins: 10; topMargin: 8; bottomMargin: 8 }
                        spacing: 2
                        // "Mon 1"
                        Row {
                            spacing: 5
                            Label {
                                text: Qt.formatDate(new Date(cell.d.start), "ddd")
                                font.weight: Font.DemiBold
                                color: cell.d.isToday ? Theme.accentLight : Theme.fg
                            }
                            Label {
                                text: new Date(cell.d.start).getDate()
                                color: Theme.fgDim
                            }
                        }
                        Item { Layout.fillHeight: true }
                        // Each shift: "9 – 5:45"
                        Repeater {
                            model: cell.d.shifts
                            Label {
                                required property var modelData
                                Layout.fillWidth: true
                                text: Shifts.short(modelData.start) + " – " + Shifts.short(modelData.end)
                                font.pixelSize: Theme.fontTitle
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                        }
                        Label {
                            visible: !cell.working
                            text: "Off"
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontTitle
                        }
                        Label {
                            visible: cell.working
                            text: card.hoursText(cell.d.shifts.reduce((h, s) => h + Shifts.hours(s), 0))
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontSmall
                        }
                        // On shift now: how far through
                        Track {
                            visible: cell.onNow !== null
                            Layout.fillWidth: true
                            implicitHeight: 3
                            interactive: false
                            value: cell.onNow ? (card.now - cell.onNow.start) / (cell.onNow.end - cell.onNow.start) : 0
                            fill: Theme.accent
                        }
                    }
                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { card.sel = cell.d.index; card.openDay(cell.d.index) }
                    }
                }
            }
        }
    }
}
