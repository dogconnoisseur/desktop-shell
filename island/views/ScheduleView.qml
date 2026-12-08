import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Your work week: each day a row, each shift a bar on the day's timeline. One day is picked.
// Keys: j/k or ↑/↓ a day (on into the next or last week), h/l or ←/→ a week, g/G Monday/Sunday,
// Tab the next shift on a day with two, a adds a shift on the picked day, x twice removes its
// shift, t today, Esc closes. Click a day or a bar to pick it.
// m: the month, as a calendar (a dot on days you work): h/l a day, j/k a week, Enter or m back to
// that week. Clicking the dashboard's date opens it there.
View {
    id: v
    readonly property int rowH: 30
    readonly property int dayW: 58          // "Mon 7"
    readonly property int labelW: 92        // "10–6:30 · 8.5h" right of the bars
    wantW: 480
    wantH: col.implicitHeight + 28
    cornerRadius: 24

    onShownChanged: if (shown) keys.forceActiveFocus()

    Item {
        id: keys
        focus: v.shown
        Keys.onPressed: event => {
            const k = event.key, shift = event.modifiers & Qt.ShiftModifier
            const name = k === Qt.Key_Escape ? "esc"
                : k === Qt.Key_J || k === Qt.Key_Down ? "j" : k === Qt.Key_K || k === Qt.Key_Up ? "k"
                : k === Qt.Key_H || k === Qt.Key_Left ? "h" : k === Qt.Key_L || k === Qt.Key_Right ? "l"
                : k === Qt.Key_G ? (shift ? "G" : "g") : k === Qt.Key_Tab || k === Qt.Key_Backtab ? "tab"
                : k === Qt.Key_X || k === Qt.Key_Delete ? "x" : k === Qt.Key_A || k === Qt.Key_N ? "a"
                : k === Qt.Key_T || k === Qt.Key_Home ? "t" : k === Qt.Key_M ? "m"
                : k === Qt.Key_Return || k === Qt.Key_Enter ? "enter" : ""
            event.accepted = Shifts.key(name)
        }
    }

    // The hours the timeline spans: the week's shifts with an hour either side (6am–10pm if none)
    readonly property var span: {
        let lo = 24, hi = 0
        for (const s of Shifts.weekShifts) {
            const d = new Date(s.start)
            const a = d.getHours() + d.getMinutes() / 60
            lo = Math.min(lo, a)
            hi = Math.max(hi, Math.min(24, a + (s.end - s.start) / 3600000))
        }
        if (lo >= hi) return { lo: 6, hi: 22 }
        lo = Math.max(0, Math.floor(lo) - 1)
        hi = Math.min(24, Math.ceil(hi) + 1)
        if (hi - lo < 8) hi = Math.min(24, lo + 8)
        return { lo, hi }
    }
    // The hour ticks: every 2 or 3 hours, depending on the span
    readonly property var ticks: {
        const step = span.hi - span.lo > 12 ? 3 : 2
        const out = []
        for (let h = Math.ceil(span.lo / step) * step; h <= span.hi; h += step) out.push(h)
        return out
    }
    function hourLabel(h) { return h === 0 || h === 24 ? "12a" : h === 12 ? "12p" : h < 12 ? h + "a" : (h - 12) + "p" }

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 18; rightMargin: 18 }
        spacing: 0

        // ---- header: the week, its total, and the arrows ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            IconBox { icon: Shifts.month ? Theme.icons.calendar : Theme.icons.work }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    text: Shifts.month ? Qt.formatDate(Shifts.monthStart, "MMMM yyyy")
                        : Shifts.weekOffset === 0 ? "This week" : Shifts.weekOffset === 1 ? "Next week"
                        : Shifts.weekOffset === -1 ? "Last week"
                        : "Week of " + Qt.formatDateTime(new Date(Shifts.weekStart), "MMM d")
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: Shifts.month ? (Shifts.monthShifts.length === 0 ? "no shifts this month"
                           : Shifts.monthShifts.length + (Shifts.monthShifts.length === 1 ? " shift" : " shifts")
                             + "  ·  " + Shifts.monthTotal + " h")
                        : Qt.formatDateTime(new Date(Shifts.weekStart), "MMM d") + " – "
                        + Qt.formatDateTime(new Date(Shifts.weekStart + 6 * 86400000), "MMM d") + "  ·  "
                        + (Shifts.weekShifts.length === 0 ? "no shifts"
                           : Shifts.weekShifts.length + (Shifts.weekShifts.length === 1 ? " shift" : " shifts")
                             + "  ·  " + Shifts.weekTotal + " h")
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                }
            }
            IconButton { icon: Theme.g(0xF0141); iconSize: Theme.iconMedium; onClicked: Shifts.month ? Shifts.changeMonth(-1) : Shifts.changeWeek(-1) }
            IconButton { icon: Theme.g(0xF0142); iconSize: Theme.iconMedium; onClicked: Shifts.month ? Shifts.changeMonth(1) : Shifts.changeWeek(1) }
        }

        // ---- hour ticks over the timelines ----
        Item {
            visible: !Shifts.month
            Layout.fillWidth: true
            Layout.topMargin: 12
            implicitHeight: 14
            Item {
                id: tickArea
                x: v.dayW
                width: parent.width - v.dayW - v.labelW
                height: parent.height
                Repeater {
                    model: v.ticks
                    Label {
                        required property int modelData
                        x: (modelData - v.span.lo) / (v.span.hi - v.span.lo) * tickArea.width - width / 2
                        text: v.hourLabel(modelData)
                        color: Theme.fgMuted
                        font.pixelSize: Theme.fontCaption
                    }
                }
            }
        }

        // ---- the days ----
        Repeater {
            model: 7
            Item {
                id: day
                required property int index
                readonly property real start: Shifts.dayStart(index)
                readonly property bool picked: index === Shifts.selectedDay
                readonly property date date: new Date(start)
                readonly property bool isToday: date.toDateString() === new Date(Shifts.now).toDateString()
                readonly property bool past: start + 86400000 <= Shifts.now
                visible: !Shifts.month
                Layout.fillWidth: true
                implicitHeight: v.rowH

                // Today's row is tinted; the picked day has a ring
                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: 2
                    anchors.bottomMargin: 2
                    radius: Theme.radiusMedium
                    color: day.isToday ? Qt.alpha(Theme.accent, 0.12) : day.picked ? Theme.hover : "transparent"
                    border.width: day.picked ? Theme.focusWidth : 0
                    border.color: Shifts.confirmRemove ? Theme.dangerLine : Theme.focusRing
                    Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Shifts.pickDay(day.index)
                }

                Label {
                    x: 8
                    width: v.dayW - 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(day.date, "ddd d")
                    color: day.isToday || day.picked ? Theme.accentLight : day.past ? Theme.fgMuted : Theme.fg
                    font.weight: day.isToday || day.picked ? Font.DemiBold : Font.Normal
                }

                // The timeline: faint hour lines, the shift bars, and "now"
                Item {
                    id: line
                    x: v.dayW
                    width: parent.width - v.dayW - v.labelW
                    height: parent.height

                    Repeater {
                        model: v.ticks
                        Rectangle {
                            required property int modelData
                            x: (modelData - v.span.lo) / (v.span.hi - v.span.lo) * line.width
                            y: 8
                            width: 1
                            height: line.height - 16
                            color: Theme.fill
                        }
                    }

                    Repeater {
                        model: Shifts.weekShifts.filter(s => s.start >= day.start && s.start < day.start + 86400000)
                        Rectangle {
                            id: bar
                            required property var modelData
                            readonly property int idx: Shifts.weekShifts.indexOf(modelData)
                            readonly property bool chosen: idx === Shifts.selected
                            readonly property bool done: modelData.end <= Shifts.now
                            readonly property bool now: modelData.start <= Shifts.now && Shifts.now < modelData.end
                            readonly property real a: (modelData.start - day.start) / 3600000
                            readonly property real b: Math.min(v.span.hi, a + (modelData.end - modelData.start) / 3600000)
                            x: (a - v.span.lo) / (v.span.hi - v.span.lo) * line.width
                            width: Math.max(6, (b - a) / (v.span.hi - v.span.lo) * line.width)
                            anchors.verticalCenter: parent.verticalCenter
                            height: 16
                            radius: Theme.radiusMedium
                            color: chosen && Shifts.confirmRemove ? Theme.red
                                 : done ? Qt.alpha(Theme.accent, 0.35) : Theme.accent
                            border.width: chosen && Shifts.dayShifts.length > 1 ? Theme.focusWidth : 0   // which one, on a day with two
                            border.color: Shifts.confirmRemove ? Theme.dangerLine : Theme.focusRing
                            Behavior on color { ColorAnimation { duration: Theme.motionQuick } }

                            // How far through the shift you are
                            Rectangle {
                                visible: bar.now
                                width: parent.width * (Shifts.now - bar.modelData.start) / (bar.modelData.end - bar.modelData.start)
                                height: parent.height
                                radius: parent.radius
                                color: Qt.rgba(1, 1, 1, 0.22)
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Shifts.selectShift(bar.modelData)
                            }
                        }
                    }

                    // Now, on today's row
                    Rectangle {
                        readonly property real h: (Shifts.now - day.start) / 3600000
                        visible: day.isToday && h >= v.span.lo && h <= v.span.hi
                        x: (h - v.span.lo) / (v.span.hi - v.span.lo) * line.width - 1
                        y: 4
                        width: 2
                        height: line.height - 8
                        radius: 1
                        color: Theme.fg
                    }
                }

                // The day's hours, right of the bars
                Label {
                    readonly property var list: Shifts.weekShifts.filter(s => s.start >= day.start && s.start < day.start + 86400000)
                    x: parent.width - v.labelW + 10
                    width: v.labelW - 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: list.map(s => Shifts.short(s.start) + "–" + Shifts.short(s.end)).join(", ")
                    color: day.past ? Theme.fgMuted : Theme.fgDim
                    font.pixelSize: Theme.fontLabel
                }
            }
        }

        // ---- the month: Monday first, today filled, the picked day ringed, a dot on work days ----
        GridLayout {
            visible: Shifts.month
            Layout.fillWidth: true
            Layout.topMargin: 10
            columns: 7
            rowSpacing: 2
            columnSpacing: 2

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                Label {
                    required property string modelData
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Theme.fgMuted
                    font.pixelSize: Theme.fontSmall
                }
            }
            Repeater {
                // Six weeks from the Monday on or before the 1st
                model: {
                    const m = Shifts.monthStart
                    const lead = (m.getDay() + 6) % 7
                    const out = []
                    for (let i = 0; i < 42; i++) out.push(new Date(m.getFullYear(), m.getMonth(), 1 - lead + i))
                    return out
                }
                Item {
                    id: cell
                    required property date modelData
                    readonly property bool inMonth: modelData.getMonth() === Shifts.monthStart.getMonth()
                    readonly property bool isToday: modelData.toDateString() === new Date(Shifts.now).toDateString()
                    readonly property bool picked: modelData.getTime() === Shifts.selectedStart
                    readonly property bool work: Shifts.onDay(modelData)
                    Layout.fillWidth: true
                    implicitHeight: 32

                    Rectangle {
                        anchors.centerIn: parent
                        width: 28; height: 28
                        radius: width / 2
                        color: cell.isToday ? Theme.accent : cellMouse.containsMouse ? Theme.hover : "transparent"
                        border.width: cell.picked ? Theme.focusWidth : 0
                        border.color: Shifts.confirmRemove ? Theme.dangerLine : Theme.focusRing
                    }
                    Label {
                        anchors.centerIn: parent
                        text: cell.modelData.getDate()
                        font.weight: cell.isToday || cell.picked ? Font.DemiBold : Font.Normal
                        color: cell.isToday ? Theme.onAccent : cell.inMonth ? Theme.fg : Theme.fgMuted
                    }
                    // A day you work: a dot under the number
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.verticalCenter
                        anchors.topMargin: 8
                        width: 4; height: 4; radius: 2
                        visible: cell.work
                        color: cell.isToday ? Theme.onAccent : Theme.accentLight
                        opacity: cell.inMonth ? 1 : 0.4
                    }
                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Once to pick it, again to open its week
                        onClicked: cell.picked ? (Shifts.month = false) : Shifts.goTo(cell.modelData.getTime())
                    }
                }
            }
        }

        // ---- the picked shift, in words ----
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 10
            implicitHeight: 38
            radius: Theme.radiusLarge
            color: Shifts.confirmRemove ? Theme.dangerFill : Theme.surface
            Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
            readonly property var s: Shifts.selectedShift

            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                spacing: 8
                WorkIcon { size: Theme.iconMedium }
                Label {
                    Layout.fillWidth: true
                    text: {
                        const s = parent.parent.s
                        if (!s) return Qt.formatDateTime(new Date(Shifts.selectedStart), "dddd, MMM d") + "  ·  day off"
                        if (Shifts.confirmRemove) return "Remove " + Shifts.day(s.start) + " " + Shifts.range(s) + "?  x again"
                        return Qt.formatDateTime(new Date(s.start), "dddd, MMM d") + "  ·  " + Shifts.range(s)
                    }
                    color: Shifts.confirmRemove ? Theme.dangerText : Theme.fg
                    elide: Text.ElideRight
                }
                Label {
                    visible: parent.parent.s === null
                    text: "a to add a shift"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontLabel
                }
                Label {
                    readonly property var s: parent.parent.s
                    visible: s !== null && !Shifts.confirmRemove
                    text: !s ? "" : (s.start <= Shifts.now && Shifts.now < s.end ? "on now"
                                    : s.end <= Shifts.now ? "done" : Shifts.until(s.start)) + "  ·  " + Shifts.hours(s) + " h"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontLabel
                }
            }
        }

        KeyHints {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 10
            hints: Shifts.month
                ? [["h/l", "day"], ["j/k", "week"], ["↵", "open week"], ["a", "add"], ["t", "today"], ["Esc", "close"]]
                : [["j/k", "day"], ["h/l", "week"], ["m", "month"], ["a", "add"], ["x", "remove"], ["t", "today"], ["Esc", "close"]]
        }
    }
}
