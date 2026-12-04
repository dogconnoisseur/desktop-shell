pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// App search that opens inside the island (SUPER+Space).
// Results rank by match quality, then by how often you launch each app.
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

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle() }
        // Open with text already typed (handy for scripts and testing).
        function search(text: string): void { if (!root.open) root.show(); root.typed(text) }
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
        const q = query.trim().toLowerCase()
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
        return items
    }

    onResultsChanged: if (selected >= results.length) selected = Math.max(0, results.length - 1)

    function move(delta) {
        if (results.length === 0) return
        selected = (selected + delta + results.length) % results.length
    }

    function activate(index) {
        const item = results[index ?? selected]
        if (!item) return
        if (item.kind === "calc") {
            Quickshell.execDetached(["wl-copy", item.value])
        } else {
            bump(item.app.id)
            item.app.execute()
        }
        close()
    }
}
