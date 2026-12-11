pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The Software app (SUPER+A, or "Software" in the launcher): find, install and remove packages
// from the repos and the AUR. scripts/store does the looking up; installing runs here:
//   repos   pkexec pacman -S: the island asks for your password (Islet is the polkit agent), and the
//           bubble beside it shows the install going on, so you can close the window meanwhile
//   AUR     yay in a terminal: you read the build script and answer its questions there
// One job at a time; the next waits. Each one's outcome pops up on the island.
Singleton {
    id: root

    property bool open: false
    function toggle() { open ? close() : show() }
    function show() {
        if (!all.length) load("all")
        if (page === "installed") load("installed")
        open = true
    }
    function close() { open = false; detail = null; inSide = false }

    readonly property string script: Quickshell.shellDir + "/scripts/store"
    readonly property bool hasYay: yayCheck.found
    property bool appstream: true          // archlinux-appstream-data installed (names, icons)

    // ---- pages: every package, the installed ones, the updates. The search filters the page
    // shown; on Packages it brings in the AUR's matches too ----
    readonly property var pages: [
        { id: "packages", name: "Packages", icon: "grid" },
        { id: "installed", name: "Installed", icon: "check" },
        { id: "updates", name: "Updates", icon: "download" }
    ]
    property string page: "packages"
    onPageChanged: {
        detail = null; index = 0
        if (page === "installed") load("installed")
        if (page === "updates" && !updatesLoaded) load("updates")
        if (page === "packages" && words.length) aurDelay.restart()
    }
    function pageBy(dy) {
        const i = pages.findIndex(x => x.id === page), n = pages.length
        page = pages[(i + dy + n) % n].id
    }
    // The page list has the keys (h from the list; l, Enter or Esc back)
    property bool inSide: false

    property var all: []                   // every repo package
    property var installed: []
    property var updates: []
    property bool updatesLoaded: false
    property var aurResults: []
    property bool aurOffline: false
    property string query: ""
    // The words the list is filtered by: the query once typing pauses a moment, so each key
    // doesn't filter thousands of packages (the box itself never waits)
    property string applied: ""
    readonly property var words: applied.toLowerCase().split(/\s+/).filter(w => w)
    onQueryChanged: {
        index = 0; detail = null
        filterDelay.restart()
        if (page === "packages" && query.trim()) aurDelay.restart()
    }
    Timer { id: filterDelay; interval: 80; onTriggered: { root.applied = root.query; root.refilter() } }
    Timer { id: aurDelay; interval: 400; onTriggered: if (root.query.trim()) root.load("aur") }
    property var loading: ({})             // which lists are being fetched
    function isLoading(what) { return !!loading[what] }

    // Each package's text to search, lowercased once as a list arrives (not at every key)
    function prep(list) {
        for (const p of list) {
            p.lname = p.name.toLowerCase()
            p.ltitle = (p.title || "").toLowerCase()
            p.hay = p.lname + " " + p.ltitle + " " + (p.desc || "").toLowerCase()
        }
        return list
    }

    // Packages can leave out what's installed already (Ctrl+H, or the chip above the list; kept)
    readonly property bool hideInstalled: Config.storeHideInstalled
    function toggleHideInstalled() { index = 0; Config.set("storeHideInstalled", !Config.storeHideInstalled) }
    readonly property var base: page === "packages" ? (hideInstalled ? all.filter(p => !p.installed) : all)
        : page === "installed" ? installed : updates
    onBaseChanged: refilter(true)

    // What the list shows: the page's packages, those matching every word typed (in the name, the
    // app's name or the description), best first: the exact name, names starting with it, names
    // with it, the rest; the repos' apps before their other packages; then the AUR's.
    // Typing more of the same word narrows the last matches instead of going through them all.
    property var hits: []
    property var lastWords: []
    property var lastMatched: []
    function rank(p, q) {
        return p.lname === q || p.ltitle === q ? 0 : p.lname.startsWith(q) || p.ltitle.startsWith(q) ? 1
             : p.lname.includes(q) || p.ltitle.includes(q) ? 2 : 3
    }
    function refilter(fresh) {
        const ws = words
        if (!ws.length) { hits = []; lastWords = []; lastMatched = []; return }
        // The same words or more of them, each the same or longer: only the last matches can match
        const narrower = !fresh && lastWords.length && lastWords.length <= ws.length
                         && lastWords.every((w, i) => ws[i].startsWith(w))
        const from = narrower ? lastMatched : base
        const matched = from.filter(p => ws.every(w => p.hay.includes(w)))
        lastWords = ws
        lastMatched = matched
        // Into groups in one pass, not a sort: the list comes apps first, then by name, and each
        // group keeps that order. Groups: the exact name; then repo apps, repo packages and the AUR,
        // each by how the name matches
        const q = ws.join(" ")
        const groups = Array.from({ length: 13 }, () => [])
        for (const p of matched) {
            const r = rank(p, q)
            groups[r === 0 ? 0 : 1 + (p.repo === "aur" ? 8 : p.isApp ? 0 : 4) + r - 1].push(p)
        }
        hits = [].concat(...groups)
    }
    readonly property var flat: {
        const ws = words
        if (!ws.length) return base
        if (page !== "packages" || !aurResults.length) return hits
        // The AUR's (at most 80, so filtered here as you type): names with the words first, then
        // by popularity (the order they came in); an exact name (spotify) first of all
        const q = ws.join(" ")
        const have = new Set(hits.map(p => p.name))
        const aur = aurResults.filter(p => !have.has(p.name) && !(hideInstalled && p.installed) && ws.every(w => p.hay.includes(w)))
            .map((p, i) => ({ p, r: rank(p, q), i }))
        aur.sort((a, b) => a.r - b.r || a.i - b.i)
        return aur.filter(a => a.r === 0).map(a => a.p).concat(hits, aur.filter(a => a.r > 0).map(a => a.p))
    }
    property int index: 0
    readonly property var current: flat[index] ?? null
    property bool keyboardNav: false
    function move(dy) { index = Math.max(0, Math.min(flat.length - 1, index + dy)) }

    // ---- loading lists (one process each, so they run side by side) ----
    function load(what) {
        const l = Object.assign({}, loading); l[what] = true; loading = l
        const p = ({ all: allProc, installed: installedProc, updates: updatesProc, aur: aurSearch })[what]
        if (what === "aur") {
            if (p.running) { if (p.command[2] !== query) aurAgain = true; return }
            p.command = [script, "aur", query]
        }
        p.running = true
    }
    function loaded(what) { const l = Object.assign({}, loading); delete l[what]; loading = l }
    property bool aurAgain: false
    function parse(text) { try { return JSON.parse(text) } catch (e) { return {} } }
    property bool iconsDone: false
    Process {
        id: allProc
        command: [root.script, "all"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text)
                root.all = root.prep(d.packages ?? [])
                root.appstream = d.appstream ?? true
                root.loaded("all")
                // The catalog's icons: converted once in the background, then the list again
                if (root.appstream && !root.iconsDone) { root.iconsDone = true; iconsProc.running = true }
            }
        }
    }
    Process {
        id: iconsProc
        command: [root.script, "icons"]
        stdout: StdioCollector { onStreamFinished: if ((root.parse(text).converted ?? 0) > 0) root.load("all") }
    }
    Process {
        id: installedProc
        command: [root.script, "installed"]
        stdout: StdioCollector { onStreamFinished: { root.installed = root.prep(root.parse(text).installed ?? []); root.loaded("installed") } }
    }
    Process {
        id: updatesProc
        command: [root.script, "updates"]
        stdout: StdioCollector { onStreamFinished: { root.updates = root.prep(root.parse(text).updates ?? []); root.updatesLoaded = true; root.loaded("updates") } }
    }
    Process {
        id: aurSearch
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text)
                root.loaded("aur")
                if (root.aurAgain) { root.aurAgain = false; root.load("aur"); return }
                // An answer for what was typed before: wait for the one for now
                if (!root.query.trim() || aurSearch.command[2] !== root.query) return
                root.aurResults = root.prep(d.results ?? [])
                root.aurOffline = !!d.offline
            }
        }
    }
    Process {
        id: yayCheck
        property bool found: false
        running: true
        command: ["sh", "-c", "command -v yay"]
        onExited: code => found = code === 0
    }

    // ---- details: one package in full (Enter, or a click) ----
    property var detail: null              // the package, then its info once it's come
    property bool detailLoading: false
    function showDetail(p) {
        if (!p) return
        detail = p
        detailLoading = true
        infoProc.command = [script, "info", p.name]
        infoProc.running = true
    }
    Process {
        id: infoProc
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text)
                if (root.detail && d.name === root.detail.name) root.detail = d
                root.detailLoading = false
            }
        }
    }

    // A package as the app shows it now: installed or not changes under it as jobs finish
    function state(p) {
        if (!p?.name) return ""
        if (job && job.name === p.name) return job.action === "install" ? "installing" : "removing"
        if (queue.some(j => j.name === p.name)) return "queued"
        return justInstalled[p.name] ?? (p.installed ? "installed" : "")
    }
    property var justInstalled: ({})       // name -> "installed" | "" (removed), until the lists reload

    // ---- jobs ----
    property var queue: []                 // [{ action, name, title, aur }]
    property var job: null
    property string jobLine: ""            // pacman's latest line
    readonly property bool busy: job !== null
    function title(p) { return p.title || p.name }
    function install(p) { enqueue({ action: "install", name: p.name, title: title(p), aur: p.repo === "aur" }) }
    function remove(p) { enqueue({ action: "remove", name: p.name, title: title(p), aur: false }) }
    function enqueue(j) {
        if (job?.name === j.name || queue.some(q => q.name === j.name)) return
        if (j.aur && !hasYay) { IslandState.pushStatus({ key: "store", icon: Theme.icons.diagError, color: Theme.red, title: "AUR needs yay", subtitle: "Install yay first" }); return }
        queue = queue.concat([j])
        if (!job) next()
    }
    function next() {
        const q = queue.slice()
        job = q.shift() ?? null
        queue = q
        if (!job) return
        jobLine = ""
        if (job.aur) {
            yayProc.command = Config.term({ title: "Installing " + job.title, cmd: ["sh", "-c",
                'yay -S --needed -- "$1"; s=$?; echo; [ $s = 0 ] && printf "Done. " || printf "Failed. "; printf "Press Enter to close."; read _; exit $s', "sh", job.name] })
            yayProc.running = true
        } else {
            pacProc.command = job.action === "install"
                ? ["pkexec", "pacman", "-S", "--needed", "--noconfirm", "--", job.name]
                : ["pkexec", "pacman", "-Rns", "--noconfirm", "--", job.name]
            pacProc.running = true
        }
    }
    Process {
        id: pacProc
        property string err: ""
        stdout: SplitParser { onRead: line => { if (line.trim()) root.jobLine = line.trim() } }
        stderr: SplitParser { onRead: line => { if (line.trim()) { pacProc.err = line.trim(); root.jobLine = line.trim() } } }
        onStarted: err = ""
        onExited: code => root.finished(code, err)
    }
    Process {
        id: yayProc
        onExited: code => root.finished(code, "")
    }
    function finished(code, err) {
        const j = job
        const ok = code === 0
        // pkexec: 126 the password prompt was dismissed, 127 not allowed
        const cancelled = !j.aur && (code === 126 || code === 127)
        if (ok) {
            const m = Object.assign({}, justInstalled); m[j.name] = j.action === "install" ? "installed" : ""; justInstalled = m
        }
        const installing = j.action === "install"
        IslandState.pushStatus({ key: "store", timeout: ok ? 0 : 8000,
            icon: ok ? Theme.icons.check : cancelled ? Theme.icons.close : Theme.icons.diagError,
            color: ok ? Theme.green : cancelled ? Theme.fgDim : Theme.red,
            title: cancelled ? "Cancelled" : ok ? (installing ? "Installed " : "Removed ") + j.title
                 : (installing ? "Couldn't install " : "Couldn't remove ") + j.title,
            subtitle: cancelled ? j.title : ok ? "" : (err.replace(/^error:\s*/, "") || "See the terminal") })
        job = null
        jobLine = ""
        if (queue.length) next()
        else refresh()
    }
    // After the jobs: everything again (what's installed, what's updatable, the details shown)
    function refresh() {
        load("installed")
        load("all")
        if (query.trim() && page === "packages") load("aur")
        if (updatesLoaded) load("updates")
        Updates.check()
        if (detail) showDetail(detail)
        justInstalled = ({})
    }

    // ---- what the window shows for a package ----
    property string armed: ""              // x pressed once on this one: the second press removes it
    function iconSrc(p) {
        if (!p?.icon) return ""
        return p.icon.startsWith("/") ? "file://" + p.icon : Quickshell.iconPath(p.icon, true)
    }
    function sizeText(b) {
        if (!b) return ""
        if (b >= 1 << 30) return (b / (1 << 30)).toFixed(1) + " GB"
        if (b >= 1 << 20) return Math.round(b / (1 << 20)) + " MB"
        return Math.max(1, Math.round(b / 1024)) + " KB"
    }
    // What its button does now, and what it says
    function action(p) {
        const s = state(p)
        if (s === "installing") return { label: "Installing…", busy: true }
        if (s === "removing") return { label: "Removing…", busy: true }
        if (s === "queued") return { label: "Waiting…", busy: true }
        if (s === "installed") return p.app ? { label: "Open", run: () => openApp(p) } : { label: "Installed", dim: true }
        if (!p) return { label: "", dim: true }
        return { label: p.repo === "aur" ? "Get from AUR" : "Install", run: () => install(p), accent: true }
    }
    function removeKey(p) {
        if (!p || state(p) !== "installed") return
        if (armed === p.name) { armed = ""; remove(p) }
        else armed = p.name
    }

    function openApp(p) {
        const id = p?.app
        const e = id ? DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) : null
        if (e) { e.execute(); close() }
    }
    function website(p) { const u = p?.homepage || p?.url; if (u) { Qt.openUrlExternally(u); } }
    // The Updates page: look again (checkupdates fetches fresh package lists each time)
    function checkUpdates() {
        if (isLoading("updates")) return
        load("updates")
        Updates.check()
    }
    function upgradeAll() { Updates.upgrade(); close() }

    // ---- Software in the launcher's apps, and any other launcher ----
    readonly property string desktopEntry: [
        "[Desktop Entry]",
        "Type=Application",
        "Name=Software",
        "GenericName=App Store",
        "Comment=Find, install and remove apps and packages",
        `Exec=qs ipc -p ${Quickshell.shellDir} call store open`,
        "Icon=system-software-install",
        "Terminal=false",
        "Categories=System;PackageManager;",
        "Keywords=store;app store;install;uninstall;remove;packages;pacman;aur;yay;software;updates;",
        "StartupNotify=false",
        ""
    ].join("\n")
    Process {
        running: true
        command: ["sh", "-c", 'f="$HOME/.local/share/applications/islet-software.desktop"; ' +
                  '[ "$(cat "$f" 2>/dev/null)" = "$1" ] || { mkdir -p "${f%/*}" && printf "%s\n" "$1" > "$f"; }',
                  "sh", root.desktopEntry.replace(/\n$/, "")]
    }

    IpcHandler {
        target: "store"
        function toggle(): void { root.toggle() }
        function open(): void { root.show() }
        // Open with a search: qs ipc -p … call store search gimp
        function search(q: string): void { root.show(); root.query = q }
        // Drive it as the keys do (testing): j, k, back, enter, esc, tab, hide (Ctrl+H)
        function key(name: string): void { root.navKey(name) }
        // What it shows, for testing: the page, the list, the details
        function state(): string {
            return JSON.stringify({ page: root.page, query: root.query, index: root.index, count: root.flat.length, inSide: root.inSide, aur: root.aurResults.length, aurOffline: root.aurOffline,
                                    current: root.current?.name ?? "", detail: root.detail?.name ?? "", job: root.job, loading: root.loading })
        }
    }
    signal navKey(string name)
}
