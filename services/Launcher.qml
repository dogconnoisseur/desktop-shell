pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "emoji.js" as Emoji

// Search that opens inside the island (SUPER+Space).
//   (nothing)   every installed app, as a grid: most used first, then A to Z
//   plain text  apps, ranked by match quality, then by how often you launch each one
//   12*7+3      calculator
//   >text       clipboard history (cliphist)          SUPER+SHIFT+V
//   :name       emoji picker                          SUPER+period
//   /name       open windows, Enter focuses one
//   ;text       notes: Enter adds the text as a note; the list filters as you type,
//               Enter copies one, Delete removes it    SUPER+SHIFT+N   (Notes.qml)
//   shift fri 2-10:30   add work shifts; "shift" alone lists them (see Shifts.qml)
//   schedule            the week's shifts, in the island
//   lock, sleep, log out, reboot, shut down appear as results (the last three ask twice)
Singleton {
    id: root

    property bool open: false
    property string query: ""
    property int selected: 0
    readonly property int maxResults: 7

    signal typed(string text)

    function toggle() { open ? close() : show() }
    function show() { Settings.close(); query = ""; selected = 0; pinning = false; openedWith = ""; open = true }
    function close() { open = false; confirming = ""; pinning = false }
    // "Add an app…" on the desktop: the app you pick is put on the desktop, not started
    property bool pinning: false
    function pickForDesktop() { show(); pinning = true }
    // Right-click an app: put it on the desktop
    function pin(index) {
        const item = results[index]
        if (item?.kind !== "app") return
        Desktop.addApp(item.app)
        close()
    }
    function openWith(prefix) {
        if (open && query.startsWith(prefix)) { close(); return }   // same key again closes
        if (!open) show()
        openedWith = prefix
        typed(prefix)
    }
    // Esc: undo one thing at a time, then close: a command waiting for its second Enter, then
    // what you typed (back to how it opened: empty, or the text it was opened with)
    property string openedWith: ""
    function esc() {
        if (confirming) confirming = ""
        else if (query !== openedWith) typed(openedWith)
        else close()
    }

    // "app" | "clip" | "emoji" | "window" | "note", picked by the first character typed
    readonly property string mode: query.startsWith(">") ? "clip" : query.startsWith(":") ? "emoji"
                                 : query.startsWith("/") ? "window" : query.startsWith(";") ? "note" : "app"
    readonly property string term: (mode === "app" ? query : query.slice(1)).trim().toLowerCase()
    // Nothing typed: browse every app in a grid
    readonly property bool browsing: query === ""
    readonly property int gridColumns: 6
    onModeChanged: {
        if (mode === "clip") refreshClips()
        if (mode === "window") refreshWindows()
    }
    onQueryChanged: confirming = ""

    // ---- open windows ----
    property var windows: []      // most recently focused first
    function refreshWindows() { winList.running = true }
    Process {
        id: winList
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.windows = JSON.parse(text)
                        .filter(c => c.mapped !== false && (c.title || c.class))
                        // Most recent first, but the window you're in goes last: Enter flips back like Alt+Tab
                        .sort((a, b) => (a.focusHistoryID === 0) - (b.focusHistoryID === 0) || a.focusHistoryID - b.focusHistoryID)
                        .map(c => {
                            const entry = WindowApp.find(c.class, c.title)
                            return { address: c.address, title: c.title || entry.name || c.class,
                                     app: entry.name || c.class, icon: entry.icon || c.class,
                                     workspace: c.workspace?.name ?? "" }
                        })
                } catch (e) { root.windows = [] }
            }
        }
    }

    // ---- power commands ----
    readonly property var commands: [
        { id: "rec-screen", name: "Record screen", desc: "Screen recording · click the island to stop", words: ["record", "record screen", "screen record"], icon: "record",
          action: () => Recorder.start("screen") },
        { id: "rec-area", name: "Record area", desc: "Pick an area to record", words: ["record area", "record region"], icon: "record",
          action: () => Recorder.start("region") },
        { id: "wifi", name: "Wi-Fi", desc: "Pick a network, turn Wi-Fi on or off", words: ["wifi", "wi-fi", "wireless", "network", "internet"], icon: "wifi4",
          action: () => Wifi.show() },
        { id: "updates", name: "Updates", words: ["updates", "update", "upgrade", "pacman", "yay"], icon: "restart",
          get desc() {
              return Updates.upgrading ? "Updating…"
                  : Updates.count ? `${Updates.count} to install (${Updates.repo} from the repos, ${Updates.aur} from the AUR): upgrade in a terminal`
                  : "Everything's up to date · upgrade anyway in a terminal"
          },
          action: () => Updates.upgrade() },
        { id: "bluetooth", name: "Bluetooth", desc: "Connect headphones and other devices, turn Bluetooth on or off", words: ["bluetooth", "bt", "headphones", "pair"], icon: "bt",
          action: () => Bt.show() },
        { id: "sound", name: "Sound", desc: "Pick the speaker, headphones or microphone", words: ["sound", "audio", "output", "speaker", "speakers", "headphones", "microphone", "mic", "input"], icon: "speaker",
          action: () => Sound.show() },
        { id: "shortcuts", name: "Shortcuts", desc: "Keyboard shortcuts cheat sheet (SUPER+/)", words: ["shortcuts", "keys", "keybinds", "cheat sheet", "hotkeys"], icon: "keyboard",
          action: () => { Shortcuts.open = true } },
        { id: "gadgets", name: "Gadgets", desc: "Add or remove desktop gadgets (SUPER+G shows them)", words: ["gadgets", "widgets", "weather", "wear", "daylight", "projects", "contributions"], icon: "widgets",
          run: ["qs", "ipc", "-p", Quickshell.shellDir, "call", "gadgets", "gallery"] },
        { id: "calendar", name: "Calendar", desc: "This month, with the days you work", words: ["calendar", "month", "date"], icon: "calendar",
          action: () => Shifts.showMonth() },
        { id: "schedule", name: "Schedule", words: ["schedule", "roster", "rota"], icon: "work",
          get desc() {
              const n = Shifts.current ?? Shifts.next
              return "Your work week  ·  " + (Shifts.current ? "on shift until " + Shifts.time(n.end)
                  : n ? "next: " + Shifts.day(n.start) + " " + Shifts.short(n.start) + "–" + Shifts.short(n.end) : "no shifts yet")
          },
          action: () => Shifts.show() },
        { id: "lock", name: "Lock", desc: "Lock the screen", words: ["lock"], icon: "lock",
          action: () => Lock.lock() },
        { id: "sleep", name: "Sleep", desc: "Suspend (locks first)", words: ["sleep", "suspend"], icon: "sleep",
          run: ["systemctl", "suspend"] },
        { id: "logout", name: "Log out", desc: "Quit Hyprland", words: ["log out", "logout", "exit", "sign out"], icon: "logout",
          dispatch: "hl.dsp.exit()", confirm: true },
        { id: "reboot", name: "Reboot", desc: "Restart the computer", words: ["reboot", "restart"], icon: "reboot",
          run: ["systemctl", "reboot"], confirm: true },
        { id: "shutdown", name: "Shut down", desc: "Power off", words: ["shut down", "shutdown", "power off", "poweroff"], icon: "power",
          run: ["systemctl", "poweroff"], confirm: true }
    ]
    property string confirming: ""   // id of a command waiting for a second Enter

    // Timer: "timer 25", "timer 4m tea", "timer 1h30", "pomodoro"; plus controls while one runs
    function timerCommands(q) {
        const out = []
        const cmd = (id, name, desc, icon, action) => ({ id, name, desc, icon, words: [], action })
        const m = /^(?:timer|tim|ti)\b\s*(.*)$/.exec(q)
        if (m) {
            const rest = m[1].trim()
            // Longest leading duration, the rest is a label: "4m tea" -> 4 min, "tea"
            const words = rest.split(/\s+/).filter(w => w)
            let secs = 0, used = 0
            for (let n = Math.min(3, words.length); n > 0 && !secs; n--) {
                secs = Countdown.parse(words.slice(0, n).join(" "))
                if (secs) used = n
            }
            const label = words.slice(used).join(" ")
            if (secs) {
                const name = label ? label.charAt(0).toUpperCase() + label.slice(1) : "Timer"
                out.push(cmd("timer-start", "Start " + Countdown.describe(secs) + " timer" + (label ? " · " + name : ""),
                             Countdown.active ? "Replaces the running timer" : "Counts down in the island",
                             "timer", () => Countdown.start(secs, name)))
            } else if (rest === "") {
                for (const p of [5, 10, 25])
                    out.push(cmd("timer-" + p, p + " min timer", "Counts down in the island", "timer", () => Countdown.start(p * 60, "Timer")))
            }
        }
        if (/^(pom|pomo|pomodoro)/.test(q) || (m && m[1].trim() === ""))
            out.push(cmd("pomodoro", "Pomodoro", "25 min focus, 5 min break, repeating", "timer", () => Countdown.startPomodoro()))
        if (Countdown.active && (m || /^(pom|pause|resume|cancel)/.test(q))) {
            out.push(cmd("timer-toggle", Countdown.paused ? "Resume timer" : "Pause timer", Countdown.label + " · " + Countdown.clock(Countdown.left) + " left",
                         Countdown.paused ? "play" : "pause", () => Countdown.toggle()))
            out.push(cmd("timer-add", "Add 1 minute", Countdown.label, "plus", () => Countdown.add(60)))
            out.push(cmd("timer-cancel", "Cancel timer", Countdown.label + " · " + Countdown.clock(Countdown.left) + " left", "stop", () => Countdown.cancel()))
        }
        return out
    }
    // Shifts: "shift fri 2-10:30, sat 6-2:30" adds them; "shift" / "shifts" / "schedule" lists yours
    function shiftCommands(q) {
        const m = /^(shifts?|work)\b\s*(.*)$/.exec(q)
        if (!m) return []
        const cmd = (id, name, desc, action, confirm) => ({ id, name, desc, icon: "work", words: [], action, confirm: confirm ?? false })
        const rest = m[2].trim()
        if (rest !== "") {
            const list = Shifts.parse(rest)
            if (!list)
                return [cmd("shift-hint", "Add a shift: day, then start-end", "shift fri 2-10:30  ·  shift mon 6-2:30, tue 2-10:30  ·  6a-2:30p", () => {})]
            if (list.length === 1) {
                const s = list[0]
                return [cmd("shift-add", "Add shift · " + Shifts.day(s.start) + ", " + Qt.formatDateTime(new Date(s.start), "MMM d"),
                            Shifts.range(s) + "  ·  " + Shifts.hours(s) + " h", () => Shifts.add(list))]
            }
            const total = list.reduce((t, s) => t + Shifts.hours(s), 0)
            return [cmd("shift-add", "Add " + list.length + " shifts · " + total + " h",
                        list.map(s => Qt.formatDateTime(new Date(s.start), "ddd") + " " + Shifts.short(s.start) + "–" + Shifts.short(s.end)).join("  ·  "),
                        () => Shifts.add(list))]
        }
        const out = Shifts.upcoming.slice(0, maxResults - 1).map(s => cmd(
            "shift-rm-" + s.start,
            Shifts.day(s.start) + "  ·  " + Shifts.range(s),
            (s === Shifts.current ? "Now, until " + Shifts.time(s.end) : Shifts.hours(s) + " h  ·  " + Shifts.until(s.start)) + "  ·  ↵↵ remove",
            () => Shifts.remove(s), true))
        if (out.length === 0)
            out.push(cmd("shift-hint", "No shifts yet", "Type one: shift fri 2-10:30, sat 6-2:30", () => {}))
        else
            out.unshift(cmd("shift-week", "Open schedule", "This week: " + Shifts.weekHours + " h  ·  add more: shift fri 2-10:30", () => Shifts.show()))
        return out
    }
    // USB drives and SD cards: "eject", "usb", "sd", "drive" or a drive's name lists them,
    // to open or eject (services/Drives.qml)
    function driveCommands(q) {
        if (q.length < 2 || !Drives.all.length) return []
        const words = ["eject", "usb", "drive", "sd card", "unmount", "safely remove"]
        const asked = words.some(w => w.startsWith(q))
        const out = []
        const disks = new Set()
        for (const d of Drives.all) {
            if (!asked && !d.name.toLowerCase().startsWith(q)) continue
            const icon = d.card ? "sdCard" : "usb"
            out.push({ id: "drive-open:" + d.dev, name: "Open " + d.name, desc: d.size + (d.mount ? " · " + d.mount : " · not mounted yet"),
                       icon, words: [], action: () => Drives.open(d) })
            if (disks.has(d.disk)) continue
            disks.add(d.disk)
            out.push({ id: "drive-eject:" + d.disk, name: "Eject " + d.name, desc: "Unmount it, so it's safe to pull out",
                       icon: "eject", words: [], action: () => Drives.eject(d) })
        }
        return /^(ej|un|saf)/.test(q) ? out.filter(c => c.id.startsWith("drive-eject")) : out
    }
    function matchCommands(q) {
        if (q.length < 2) return []
        return commands.filter(c => c.words.some(w => w.startsWith(q)))
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle() }
        // Open with text already typed (handy for scripts and testing).
        function search(text: string): void { if (!root.open) root.show(); root.typed(text) }
        // Press Enter on the selected result.
        function activate(): void { if (root.open) root.activate() }
        function clipboard(): void { root.openWith(">") }
        function emoji(): void { root.openWith(":") }
        function windows(): void { root.openWith("/") }
        function notes(): void { root.openWith(";") }
        // SUPER+M: ask before quitting Hyprland (Enter confirms, Esc or SUPER+M again cancels)
        function logout(): void { root.askLogout() }
    }

    function askLogout() {
        if (open && confirming === "logout") { close(); return }
        if (!open) show()
        typed("log out")
        Qt.callLater(() => {
            const i = results.findIndex(x => x.kind === "cmd" && x.cmd.id === "logout")
            if (i < 0) return
            selected = i
            confirming = "logout"
        })
    }

    // ---- launch counts, persisted ----
    readonly property string dataDir: Quickshell.env("HOME") + "/.local/share/islet"
    property var counts: ({})

    Process {
        running: true
        command: ["mkdir", "-p", root.dataDir]
        onExited: countsFile.path = root.dataDir + "/launches.json"
    }
    FileView {
        id: countsFile
        printErrors: false
        onLoaded: { try { root.counts = JSON.parse(text()) } catch (e) { root.counts = {} } }
    }
    function bump(id) {
        const c = Object.assign({}, counts)
        c[id] = (c[id] ?? 0) + 1
        counts = c
        countsFile.setText(JSON.stringify(c))
    }

    // ---- calculator ----
    readonly property string calcResult: {
        const q = query.trim()
        if (!/^[0-9+\-*/().,%^ ]+$/.test(q) || !/[0-9]/.test(q) || !/[+\-*/%^]/.test(q)) return ""
        try {
            const v = Function(`"use strict"; return (${q.replace(/\^/g, "**").replace(/,/g, ".")})`)()
            if (typeof v !== "number" || !isFinite(v)) return ""
            return String(Math.round(v * 1e10) / 1e10)
        } catch (e) { return "" }
    }

    // ---- clipboard history ----
    property var clips: []        // [{ line, text }], newest first
    function refreshClips() { clipList.running = true }
    Process {
        id: clipList
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.clips = text.split("\n").filter(l => l.includes("\t")).slice(0, 300)
                .map(l => ({ line: l, text: l.slice(l.indexOf("\t") + 1) }))
        }
    }
    function deleteClip(item) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist delete', "sh", item.line])
        clips = clips.filter(c => c.line !== item.line)
    }

    // ---- emoji ----
    // Emoticons → emoji (lowercase). Work after ":" and, typed exactly, in the normal search too.
    readonly property var emoticons: ({
        ":)": "🙂", ":-)": "🙂", ":(": "🙁", ":-(": "🙁", ":d": "😄", ":-d": "😄", "xd": "😆",
        ":p": "😛", "xp": "😝", ";)": "😉", ";p": "😜", ":o": "😮", ":3": "😺", ":'(": "😢",
        ":|": "😐", ":/": "😕", ":*": "😘", ":s": "😖", ":>": "😏", "d:": "😧", ">:(": "😠",
        "<3": "❤️", "</3": "💔", "^^": "😊", "^_^": "😊", "-_-": "😑", "o_o": "😳", "t_t": "😭",
        "b)": "😎", "8)": "😎", "uwu": "🥺", "owo": "😳", "lol": "😂", "lmao": "🤣", "o7": "🫡", "zzz": "😴"
    })
    function emoticonItem(text) {
        const c = emoticons[text]
        if (!c) return null
        const e = Emoji.list.find(x => x[0] === c)
        return { kind: "emoji", char: c, name: e ? e[1] : text, alias: text }
    }

    function emojiResults(q) {
        const recent = Object.keys(counts).filter(k => k.startsWith("emoji:"))
            .sort((a, b) => counts[b] - counts[a]).map(k => k.slice(6))
        if (q === "") {
            // Your most used first, then common favourites.
            const popular = ["😂", "❤️", "👍", "😭", "🔥", "😊", "🙏", "😍", "✨", "💀", "🥺", "😅", "🎉", "👀", "🤔", "😎"]
            const order = recent.concat(popular.filter(c => !recent.includes(c)))
            return order.map(c => Emoji.list.find(e => e[0] === c)).filter(e => e)
        }
        // "smile" also finds "smiling"; a few everyday words map to the names Unicode uses.
        const synonyms = { happy: "smiling", sad: "crying", love: "heart", angry: "pouting", mad: "pouting",
                           laugh: "joy", lol: "joy", cry: "crying", thumbs: "thumbs", ok: "ok", yes: "check" }
        const stem = w => synonyms[w] ?? (w.length > 4 ? w.replace(/(ing|es|e|s)$/, "") : w)
        const words = q.split(/\s+/).map(stem)
        return Emoji.list
            .filter(e => words.every(w => e[1].includes(w) || e[2].includes(w)))   // name, then category
            .map(e => {
                const name = e[1], nameWords = name.split(" ")
                let s = name === q ? 6                                   // exact name
                      : nameWords.includes(q) ? 4                        // "heart" in "red heart"
                      : name.startsWith(q) ? 3
                      : nameWords.some(w => w.startsWith(words[0])) ? 2
                      : words.every(w => name.includes(w)) ? 1 : 0       // else matched by category only
                if (recent.includes(e[0])) s += 5
                return { e, s }
            })
            .sort((x, y) => (y.s - x.s) || (x.e[1].length - y.e[1].length))   // ties: simplest name first
            .map(x => x.e)
    }

    // ---- app search ----
    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay && !Config.hiddenApps.includes(a.id))

    function score(app, q) {
        const name = (app.name ?? "").toLowerCase()
        if (name === q) return 100
        if (name.startsWith(q)) return 80
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q))) return 60
        if (name.includes(q)) return 40
        const extra = [app.genericName, app.comment, ...(app.keywords ?? [])].join(" ").toLowerCase()
        if (extra.includes(q)) return 20
        // Loose matches, below every real one, from 3 letters on: a typo in the start of a word
        // ("fierfox": a letter wrong, extra, missing or swapped; two from 7 letters), then the
        // letters in order from the same first one ("ffx" → Firefox)
        if (q.length >= 3) {
            const most = q.length >= 7 ? 2 : 1
            if (q.length >= 4 && name.split(/[\s\-_.]+/).some(w =>
                    [-1, 0, 1].some(d => typoDistance(w.slice(0, q.length + d), q) <= most))) return 15
            if (name[0] === q[0] && inOrder(name, q)) return 10
        }
        return 0
    }
    // Letters apart, counting a swap of two neighbours as one (optimal string alignment)
    function typoDistance(a, b) {
        const d = []
        for (let i = 0; i <= a.length; i++) { d.push([i]); for (let j = 1; j <= b.length; j++) d[i].push(i ? 0 : j) }
        for (let i = 1; i <= a.length; i++)
            for (let j = 1; j <= b.length; j++) {
                const cost = a[i - 1] === b[j - 1] ? 0 : 1
                d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
                if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) d[i][j] = Math.min(d[i][j], d[i - 2][j - 2] + 1)
            }
        return d[a.length][b.length]
    }
    function inOrder(s, q) {
        let i = 0
        for (const ch of s) if (ch === q[i] && ++i === q.length) return true
        return false
    }

    readonly property var results: {
        const q = term
        if (mode === "clip")
            return clips.filter(c => q === "" || c.text.toLowerCase().includes(q))
                        .slice(0, maxResults).map(c => ({ kind: "clip", clip: c }))
        if (mode === "note") {
            // What you typed, to add, then the notes that contain it
            const text = query.slice(1).trim()
            const list = Notes.list.filter(n => q === "" || n.toLowerCase().includes(q))
            const items = list.slice(0, maxResults - (text ? 1 : 0)).map(n => ({ kind: "note", text: n }))
            if (text && !Notes.list.includes(text)) items.unshift({ kind: "note", text, add: true })
            return items
        }
        if (mode === "window")
            return windows.filter(w => q === "" || (w.title + " " + w.app).toLowerCase().includes(q))
                          .slice(0, maxResults).map(w => ({ kind: "window", win: w }))
        if (mode === "emoji") {
            // ":3" is the whole query; "<3" or "xd" is what follows the ":"
            const hit = emoticonItem(query.trim().toLowerCase()) ?? emoticonItem(q)
            const list = emojiResults(q).filter(e => e[0] !== hit?.char)
                .map(e => ({ kind: "emoji", char: e[0], name: e[1] }))
            if (hit) list.unshift(hit)
            return list.slice(0, maxResults)
        }
        const freq = a => counts[a.id] ?? 0
        if (browsing)
            return apps.slice().sort((a, b) => (freq(b) - freq(a)) || a.name.localeCompare(b.name))
                       .map(a => ({ kind: "app", app: a }))
        let list
        if (q === "") {
            list = apps.filter(a => freq(a) > 0).sort((a, b) => freq(b) - freq(a))
        } else {
            list = apps.map(a => ({ a, s: score(a, q) }))
                       .filter(x => x.s > 0)
                       .sort((x, y) => (y.s - x.s) || (freq(y.a) - freq(x.a)) || x.a.name.localeCompare(y.a.name))
                       .map(x => x.a)
        }
        // Power commands go after apps whose name starts with what you typed ("re" → Remmina, then Reboot)
        const cmds = shiftCommands(q).concat(timerCommands(q), driveCommands(q), matchCommands(q)).map(c => ({ kind: "cmd", cmd: c }))
        const appItems = list.slice(0, maxResults - cmds.length).map(a => ({ kind: "app", app: a }))
        const strong = q === "" ? 0 : appItems.filter(x => score(x.app, q) >= 80).length
        const items = appItems.slice(0, strong).concat(cmds, appItems.slice(strong))
        if (calcResult !== "") items.unshift({ kind: "calc", value: calcResult })
        const emoticon = emoticonItem(q)
        if (emoticon) items.unshift(emoticon)
        return items
    }

    onResultsChanged: if (selected >= results.length) selected = Math.max(0, results.length - 1)

    // Delete key in clipboard mode removes the entry from history.
    function removeSelected() {
        const item = results[selected]
        if (item?.kind === "clip") deleteClip(item.clip)
        if (item?.kind === "note" && !item.add) Notes.remove(item.text)
    }

    function move(delta) {
        if (results.length === 0) return
        selected = (selected + delta + results.length) % results.length
    }
    // In the grid: up/down a row, left/right one app (stopping at the edges)
    function moveGrid(dx, dy) {
        if (results.length === 0) return
        const next = selected + dx + dy * gridColumns
        if (dy !== 0 && (next < 0 || next >= results.length)) return
        selected = Math.max(0, Math.min(results.length - 1, next))
    }

    // Run a command (power, timer, …): from here, or the dashboard's power buttons
    function runCommand(c) {
        if (c.action) Qt.callLater(c.action)   // after the launcher has closed
        else if (c.dispatch) Hypr.dispatch(c.dispatch)
        else Quickshell.execDetached(c.run)
    }

    function activate(index) {
        const item = results[index ?? selected]
        if (!item) return
        if (item.kind === "calc") {
            Quickshell.execDetached(["wl-copy", item.value])
        } else if (item.kind === "clip") {
            Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", item.clip.line])
        } else if (item.kind === "note") {
            // Adding keeps the launcher open on your notes, for the next one
            if (item.add) { Notes.add(item.text); typed(";"); selected = 0; return }
            Quickshell.execDetached(["wl-copy", item.text])
        } else if (item.kind === "window") {
            Hypr.dispatch(`hl.dsp.focus({ window = "address:${item.win.address}" })`)
        } else if (item.kind === "cmd") {
            const c = item.cmd
            if (c.confirm && confirming !== c.id) { confirming = c.id; return }   // ask once more
            close()
            runCommand(c)
            return
        } else if (item.kind === "emoji") {
            bump("emoji:" + item.char)
            Quickshell.execDetached(["wl-copy", item.char])
        } else if (pinning) {
            Desktop.addApp(item.app)
        } else {
            bump(item.app.id)
            item.app.execute()
        }
        close()
    }
}
