pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Your work shifts, typed in by hand from the launcher, saved to ~/.local/share/islet/shifts.json
// (outside the repository: it's yours, not the shell's).
//   shift fri 2-10:30              one shift
//   shift mon 6-2:30, tue 2-10:30  several at once (the week's schedule)
//   shift 12/24 6a-2:30p           a date; a/p when the guess would be wrong
//   shift                          your coming shifts (Enter twice on one removes it)
// Times without am/pm are read the way retail shifts usually run: 5–11 is morning, 12–4 is
// afternoon, and the end is the first matching time after the start. 24-hour times work too.
// The island reminds you an hour before a shift, and again 15 minutes before.
Singleton {
    id: root

    property var shifts: []           // [{ start, end }] in ms, sorted
    signal reminder(var shift, int minutes)
    signal added(int count)

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property real now: clock.date.getTime()

    readonly property var upcoming: shifts.filter(s => s.end > now)
    readonly property var current: upcoming.find(s => s.start <= now) ?? null
    readonly property var next: upcoming.find(s => s.start > now) ?? null
    // On shift now, or one that starts later today: the resting pill shows it
    readonly property var today: current ?? (next && new Date(next.start).toDateString() === new Date(now).toDateString() ? next : null)

    // ---- the schedule viewer (island, see ScheduleView) ----
    // A week at a time, one day picked: j/k or ↑/↓ move a day (on into the next or last week),
    // h/l or ←/→ a week, Tab the next shift on a day with two, a adds a shift on the picked day
    // (in the launcher), x twice removes its shift, t today, Esc closes. m switches to the month
    // (the calendar: clicking the dashboard's date, or "calendar" in the launcher, opens it there):
    // h/l a day, j/k a week, Enter or m back to that week.
    property bool open: false
    property bool month: false
    property int weekOffset: 0         // weeks from this one
    property int selectedDay: 0        // 0 = Monday
    property int pick: 0               // which of the day's shifts, when it has more than one
    property bool confirmRemove: false
    function show() {
        today_()
        month = false
        open = true
    }
    function showMonth() {
        today_()
        month = true
        open = true
    }
    function close() { open = false; confirmRemove = false }
    function toggle() { open ? close() : show() }

    // Monday 00:00 of the week shown
    readonly property real weekStart: {
        const t = new Date(now)
        return new Date(t.getFullYear(), t.getMonth(), t.getDate() - (t.getDay() + 6) % 7 + weekOffset * 7).getTime()
    }
    readonly property var weekShifts: shifts.filter(s => s.start >= weekStart && s.start < weekStart + 7 * 86400000)
    readonly property real weekTotal: Math.round(weekShifts.reduce((t, s) => t + hours(s), 0) * 10) / 10

    // The picked day: its midnight, its shifts, and the picked shift
    function dayStart(i) {
        const d = new Date(weekStart)
        return new Date(d.getFullYear(), d.getMonth(), d.getDate() + i).getTime()   // DST-safe
    }
    readonly property real selectedStart: dayStart(selectedDay)
    readonly property var dayShifts: weekShifts.filter(s => s.start >= selectedStart && s.start < dayStart(selectedDay + 1))
    readonly property var selectedShift: dayShifts[Math.min(pick, dayShifts.length - 1)] ?? null
    readonly property int selected: weekShifts.indexOf(selectedShift)   // for the bars

    function pickDay(i) { selectedDay = i; pick = 0; confirmRemove = false }
    function today_() { weekOffset = 0; pickDay((new Date(now).getDay() + 6) % 7) }
    function thisWeek() { today_() }
    function changeWeek(delta) { weekOffset += delta; pick = 0; confirmRemove = false }
    // A day at a time, rolling over into the next or last week
    function moveDay(delta) {
        let d = selectedDay + delta
        if (d > 6) { weekOffset++; d = 0 }
        else if (d < 0) { weekOffset--; d = 6 }
        pickDay(d)
    }
    // Any number of days, across weeks and months (DST-safe)
    function moveDays(n) {
        const d = new Date(selectedStart)
        goTo(new Date(d.getFullYear(), d.getMonth(), d.getDate() + n).getTime())
    }
    // The same day of another month (the 31st becomes the 30th, or the 28th)
    function changeMonth(n) {
        const d = new Date(selectedStart)
        const last = new Date(d.getFullYear(), d.getMonth() + n + 1, 0).getDate()
        goTo(new Date(d.getFullYear(), d.getMonth() + n, Math.min(d.getDate(), last)).getTime())
    }
    // The month around the picked day: its first day, and its shifts
    readonly property date monthStart: { const d = new Date(selectedStart); return new Date(d.getFullYear(), d.getMonth(), 1) }
    readonly property var monthShifts: {
        const a = monthStart.getTime(), b = new Date(monthStart.getFullYear(), monthStart.getMonth() + 1, 1).getTime()
        return shifts.filter(s => s.start >= a && s.start < b)
    }
    readonly property real monthTotal: Math.round(monthShifts.reduce((t, s) => t + hours(s), 0) * 10) / 10
    function cycleShift() {
        confirmRemove = false
        if (dayShifts.length > 1) pick = (pick + 1) % dayShifts.length
    }
    function selectShift(s) {
        const d = new Date(s.start)
        pickDay(Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - weekStart) / 86400000))
        pick = Math.max(0, dayShifts.indexOf(s))
    }
    function removeSelected() {
        const s = selectedShift
        if (!s) return
        if (!confirmRemove) { confirmRemove = true; return }
        confirmRemove = false
        remove(s)
        pick = 0
    }
    // The viewer's keys, by name (the view maps real keys to these; also `qs ipc call shifts key j`)
    function key(name) {
        if (!open) return false
        if (month) switch (name) {
        case "j": moveDays(7); return true
        case "k": moveDays(-7); return true
        case "h": moveDays(-1); return true
        case "l": moveDays(1); return true
        case "g": case "G": return false
        case "m": case "enter": month = false; return true
        }
        switch (name) {
        case "m": month = true; break
        case "j": moveDay(1); break
        case "k": moveDay(-1); break
        case "h": changeWeek(-1); break
        case "l": changeWeek(1); break
        case "g": pickDay(0); break
        case "G": pickDay(6); break
        case "tab": cycleShift(); break
        case "x": removeSelected(); break
        case "a": addInLauncher(); break
        case "t": thisWeek(); break
        case "esc": if (confirmRemove) confirmRemove = false; else close(); break   // a removal waiting first
        default: return false
        }
        return true
    }
    // Adding happens in the launcher, with "shift 12/7 " (the picked day) typed for you. When the
    // launcher closes (added, or Esc) the schedule comes back, on the new shift's day; not if you
    // typed something else there instead (opened an app).
    property bool returning: false
    function addInLauncher() {
        const d = new Date(selectedStart)
        close()
        Launcher.openWith("shift " + (d.getMonth() + 1) + "/" + d.getDate() + " ")
        returning = true
    }
    Connections {
        target: Launcher
        function onOpenChanged() {
            if (Launcher.open || !root.returning) return
            root.returning = false
            if (/^\s*(shifts?|work)\b/i.test(Launcher.query)) Qt.callLater(() => { root.open = true })
        }
    }
    // Show the week and day of a time
    function goTo(ms) {
        const monday = t => { const d = new Date(t); return new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7) }
        weekOffset = Math.round((monday(ms) - monday(now)) / (7 * 86400000))
        selectShift(shifts.find(s => s.start === ms) ?? { start: ms })
    }

    // ---- storage ----
    readonly property string dir: Quickshell.env("HOME") + "/.local/share/islet"
    Process {
        running: true
        command: ["mkdir", "-p", root.dir]
        onExited: file.path = root.dir + "/shifts.json"
    }
    FileView {
        id: file
        printErrors: false
        watchChanges: true                 // edit the file by hand and it's picked up
        onFileChanged: reload()
        onLoaded: {
            try {
                const list = JSON.parse(text())
                root.shifts = list.filter(s => s.start < s.end).sort((a, b) => a.start - b.start)
            } catch (e) { root.shifts = [] }
        }
    }
    function save(list) {
        const cutoff = Date.now() - 60 * 86400000          // forget shifts older than 60 days
        shifts = list.filter(s => s.end > cutoff).sort((a, b) => a.start - b.start)
        file.setText(JSON.stringify(shifts, null, 1))
    }

    function add(list) {
        // A shift starting at the same time as one you have replaces it (a corrected end time)
        const starts = new Set(list.map(s => s.start))
        save(shifts.filter(s => !starts.has(s.start)).concat(list))
        if (list.length) goTo(list[0].start)     // the schedule, if it's open (or coming back), shows it
        added(list.length)
    }
    function remove(shift) { save(shifts.filter(s => s.start !== shift.start)) }

    // ---- reminders ----
    readonly property var reminderMinutes: [60, 15]
    property var reminded: ({})        // "start:minutes" already shown
    onNowChanged: {
        for (const s of upcoming) {
            const left = (s.start - now) / 60000
            if (left <= 0) continue
            for (const m of reminderMinutes) {
                const key = s.start + ":" + m
                // In the minute it comes due (not hours late after a suspend)
                if (left <= m && left > m - 5 && !reminded[key]) {
                    reminded[key] = true
                    reminder(s, Math.round(left))
                    return
                }
            }
        }
    }

    // ---- formatting ----
    // 14:00 -> "2", 14:30 -> "2:30"
    function short(ms) {
        const d = new Date(ms), h = d.getHours() % 12 || 12, m = d.getMinutes()
        return h + (m ? ":" + String(m).padStart(2, "0") : "")
    }
    function time(ms) { return Qt.formatDateTime(new Date(ms), Config.timeFormat) }
    // "2:00 – 10:30 PM", or "6:00 AM – 2:30 PM"
    function range(s) {
        const a = time(s.start), b = time(s.end)
        return a.slice(-2) === b.slice(-2) ? a.slice(0, -3) + " – " + b : a + " – " + b
    }
    function hours(s) { return Math.round((s.end - s.start) / 360000) / 10 }
    function day(ms) {
        const d = new Date(ms), t = new Date(now)
        const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(t.getFullYear(), t.getMonth(), t.getDate())) / 86400000)
        return days === 0 ? "Today" : days === 1 ? "Tomorrow" : Qt.formatDateTime(d, days < 7 ? "dddd" : "ddd, MMM d")
    }
    // "in 3 h", "in 2 days"
    function until(ms) {
        const min = Math.round((ms - now) / 60000)
        if (min < 60) return "in " + min + " min"
        if (min < 24 * 60) return "in " + Math.round(min / 60) + " h"
        const d = Math.round(min / 1440)
        return "in " + d + (d === 1 ? " day" : " days")
    }
    function onDay(date) {
        const a = new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime()
        return shifts.some(s => s.start >= a && s.start < a + 86400000)
    }
    // Hours scheduled Monday–Sunday of this week
    readonly property real weekHours: {
        const t = new Date(now)
        const mon = new Date(t.getFullYear(), t.getMonth(), t.getDate() - (t.getDay() + 6) % 7).getTime()
        return shifts.filter(s => s.start >= mon && s.start < mon + 7 * 86400000)
                     .reduce((sum, s) => sum + hours(s), 0)
    }

    // ---- parsing ----
    readonly property var weekdays: ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    readonly property var months: ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

    // "fri", "tomorrow", "12/24", "dec 24" -> midnight of that day, or null
    function parseDay(text) {
        const t = new Date(now)
        const today = new Date(t.getFullYear(), t.getMonth(), t.getDate())
        const w = text.trim().toLowerCase().replace(/\.$/, "")
        if (/^(today|tod|tdy)$/.test(w)) return today
        if (/^(tomorrow|tmr|tom|tmrw)$/.test(w)) return new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1)
        // "fr", "fri", "friday", "thurs", …: the next one (today counts)
        const wd = w.length >= 2 ? weekdays.findIndex(d => d.startsWith(w)) : -1
        if (wd >= 0) return new Date(today.getFullYear(), today.getMonth(), today.getDate() + (wd - today.getDay() + 7) % 7)
        let m = /^(\d{1,2})\/(\d{1,2})$/.exec(w)
        let mon = -1, dd = 0
        if (m) { mon = +m[1] - 1; dd = +m[2] }
        else if ((m = /^([a-z]{3})[a-z]*\s+(\d{1,2})$/.exec(w))) { mon = months.indexOf(m[1]); dd = +m[2] }
        else if ((m = /^(\d{1,2})\s+([a-z]{3})[a-z]*$/.exec(w))) { mon = months.indexOf(m[2]); dd = +m[1] }
        if (mon < 0 || mon > 11 || dd < 1 || dd > 31) return null
        let d = new Date(today.getFullYear(), mon, dd)
        if (d < today - 60 * 86400000) d = new Date(today.getFullYear() + 1, mon, dd)   // "1/3" in December: next year
        return d
    }

    // "2-10:30", "6a-2:30p", "14-22:30" -> { start, end } in hours from midnight, or null
    function parseRange(text) {
        const m = /^(\d{1,2})(?::(\d{2}))?\s*(a|am|p|pm)?\s*(?:-|–|to)\s*(\d{1,2})(?::(\d{2}))?\s*(a|am|p|pm)?$/.exec(text.trim().toLowerCase())
        if (!m) return null
        const h1 = +m[1], m1 = +(m[2] ?? 0), h2 = +m[4], m2 = +(m[5] ?? 0)
        if (h1 > 23 || h2 > 24 || m1 > 59 || m2 > 59) return null
        const ap = (h, s) => s.startsWith("p") ? h % 12 + 12 : h % 12
        let start
        if (m[3]) start = ap(h1, m[3])
        else if (h1 >= 13 || h1 === 0) start = h1
        else if (h1 === 12) start = 12
        else start = h1 >= 5 ? h1 : h1 + 12         // 5–11 morning, 1–4 afternoon
        start += m1 / 60
        let end
        if (m[6]) {
            end = ap(h2, m[6]) + m2 / 60
            if (end <= start) end += 24
        } else if (h2 >= 13 || h2 === 0) {
            end = (h2 === 0 ? 24 : h2) + m2 / 60
            if (end <= start) end += 24
        } else {
            // The first of h, h+12, h+24 after the start
            end = [h2 % 12, h2 % 12 + 12, h2 % 12 + 24].map(h => h + m2 / 60).find(h => h > start)
        }
        if (end - start > 16) return null              // not a shift
        return { start, end }
    }

    // "fri 2-10:30, sat 6-2:30" -> [{ start, end }], or null if any part doesn't read
    function parse(text) {
        const parts = text.split(/[,;]/).map(p => p.trim()).filter(p => p)
        if (parts.length === 0) return null
        const out = []
        for (const p of parts) {
            const m = /^(.+?)\s+(\d{1,2}(?::\d{2})?\s*(?:a|am|p|pm)?\s*(?:-|–|to)\s*\d{1,2}(?::\d{2})?\s*(?:a|am|p|pm)?)$/i.exec(p)
            if (!m) return null
            const d = parseDay(m[1]), r = parseRange(m[2])
            if (!d || !r) return null
            const ms = h => d.getTime() + Math.round(h * 3600000)
            out.push({ start: ms(r.start), end: ms(r.end) })
        }
        return out
    }

    IpcHandler {
        target: "shifts"
        function open(): void { root.show() }
        function calendar(): void { root.showMonth() }
        function toggle(): void { root.toggle() }
        function key(name: string): void { root.key(name) }
        // qs ipc call shifts add "fri 2-10:30, sat 6-2:30"
        function add(text: string): string {
            const list = root.parse(text)
            if (!list) return "Couldn't read that: try \"fri 2-10:30\""
            root.add(list)
            return list.map(s => root.day(s.start) + " " + root.range(s)).join("\n")
        }
        function list(): string {
            return root.upcoming.map(s => root.day(s.start) + "  " + root.range(s) + "  (" + root.hours(s) + " h)").join("\n")
        }
    }
}
