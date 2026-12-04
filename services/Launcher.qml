pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "emoji.js" as Emoji

// Search that opens inside the island (SUPER+Space).
//   plain text  apps, ranked by match quality, then by how often you launch each one
//   12*7+3      calculator
//   >text       clipboard history (cliphist)          SUPER+SHIFT+V
//   :name       emoji picker                          SUPER+period
Singleton {
    id: root

    property bool open: false
    property string query: ""
    property int selected: 0
    readonly property int maxResults: 7

    signal typed(string text)

    function toggle() { open ? close() : show() }
    function show() { query = ""; selected = 0; open = true }
    function close() { open = false }
    function openWith(prefix) {
        if (open && query.startsWith(prefix)) { close(); return }   // same key again closes
        if (!open) show()
        typed(prefix)
    }

    // "app" | "clip" | "emoji", picked by the first character typed
    readonly property string mode: query.startsWith(">") ? "clip" : query.startsWith(":") ? "emoji" : "app"
    readonly property string term: (mode === "app" ? query : query.slice(1)).trim().toLowerCase()
    onModeChanged: if (mode === "clip") refreshClips()

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle() }
        // Open with text already typed (handy for scripts and testing).
        function search(text: string): void { if (!root.open) root.show(); root.typed(text) }
        function clipboard(): void { root.openWith(">") }
        function emoji(): void { root.openWith(":") }
    }

    // ---- launch counts, persisted ----
    readonly property string dataDir: Quickshell.env("HOME") + "/.local/share/deskshell"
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
    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay)

    function score(app, q) {
        const name = (app.name ?? "").toLowerCase()
        if (name === q) return 100
        if (name.startsWith(q)) return 80
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q))) return 60
        if (name.includes(q)) return 40
        const extra = [app.genericName, app.comment, ...(app.keywords ?? [])].join(" ").toLowerCase()
        if (extra.includes(q)) return 20
        return 0
    }

    readonly property var results: {
        const q = term
        if (mode === "clip")
            return clips.filter(c => q === "" || c.text.toLowerCase().includes(q))
                        .slice(0, maxResults).map(c => ({ kind: "clip", clip: c }))
        if (mode === "emoji") {
            // ":3" is the whole query; "<3" or "xd" is what follows the ":"
            const hit = emoticonItem(query.trim().toLowerCase()) ?? emoticonItem(q)
            const list = emojiResults(q).filter(e => e[0] !== hit?.char)
                .map(e => ({ kind: "emoji", char: e[0], name: e[1] }))
            if (hit) list.unshift(hit)
            return list.slice(0, maxResults)
        }
        const freq = a => counts[a.id] ?? 0
        let list
        if (q === "") {
            list = apps.filter(a => freq(a) > 0).sort((a, b) => freq(b) - freq(a))
        } else {
            list = apps.map(a => ({ a, s: score(a, q) }))
                       .filter(x => x.s > 0)
                       .sort((x, y) => (y.s - x.s) || (freq(y.a) - freq(x.a)) || x.a.name.localeCompare(y.a.name))
                       .map(x => x.a)
        }
        const items = list.slice(0, maxResults).map(a => ({ kind: "app", app: a }))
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
    }

    function move(delta) {
        if (results.length === 0) return
        selected = (selected + delta + results.length) % results.length
    }

    function activate(index) {
        const item = results[index ?? selected]
        if (!item) return
        if (item.kind === "calc") {
            Quickshell.execDetached(["wl-copy", item.value])
        } else if (item.kind === "clip") {
            Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", item.clip.line])
        } else if (item.kind === "emoji") {
            bump("emoji:" + item.char)
            Quickshell.execDetached(["wl-copy", item.char])
        } else {
            bump(item.app.id)
            item.app.execute()
        }
        close()
    }
}
