pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Files and app shortcuts on the desktop, Windows-style: whatever is in ~/Desktop.
// Drop files there (or on the desktop), or pin an app from the launcher (right-click it).
// Icon positions are kept in ~/.local/share/islet/desktop.json as { name: [col, row] }.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    property string dir: home + "/Desktop"
    readonly property string dataDir: home + "/.local/share/islet"
    readonly property string lister: Quickshell.shellDir + "/scripts/desktop-list"

    // [{ name, path, dir, exec, app?, icon? }], sorted: the Recycle Bin, USB drives, folders, then A to Z
    readonly property var items: [bin].concat(drives, fileItems)
    property var fileItems: []          // what's in the folder
    // USB drives and SD cards (services/Drives.qml): beside the Recycle Bin while plugged in.
    // Named by their filesystem's UUID, so each keeps its spot on the desktop for next time.
    readonly property var drives: Drives.all.map(d => ({ name: "::drive:" + (d.uuid || d.dev), drive: d,
                                                         path: d.mount, dir: d.mount !== "", exec: false }))
    // The Recycle Bin isn't a file: it's an item of its own, always first
    readonly property string binName: "::recycle-bin"
    readonly property var bin: ({ name: binName, path: "trash:///", bin: true, dir: false, exec: false })
    // Real files only (no Recycle Bin, no drives), for actions on a selection
    function files(list) { return list.filter(i => !i.bin && !i.drive) }
    // Not a file: can't be renamed, trashed or copied
    function special(item) { return !!(item?.bin || item?.drive) }
    // name -> [col, row]
    property var positions: ({})
    property bool loaded: false
    property bool positionsLoaded: false

    // The real Desktop folder (xdg-user-dir), created if missing; then list and watch it.
    Process {
        running: true
        command: ["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -n "$d" ] || d="$HOME/Desktop"; mkdir -p "$d" "$1"; printf %s "$d"', "sh", root.dataDir]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") root.dir = text.trim()
                posFile.path = root.dataDir + "/desktop.json"
                root.refresh()
                watcher.running = true
            }
        }
    }

    FileView {
        id: posFile
        printErrors: false
        onLoaded: { try { root.positions = JSON.parse(text()) } catch (e) { root.positions = {} } root.positionsLoaded = true }
        onLoadFailed: { root.positions = {}; root.positionsLoaded = true }
    }
    function savePositions(p) {
        positions = p
        posFile.setText(JSON.stringify(p))
    }

    function refresh() { if (!list.running) list.running = true; else again = true }
    property bool again: false
    Process {
        id: list
        command: ["python3", root.lister, root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.fileItems = JSON.parse(text)
                        .map(i => Object.assign(i, { path: root.dir + "/" + i.name }))
                        .sort((a, b) => (b.dir - a.dir) || a.name.localeCompare(b.name, undefined, { numeric: true, sensitivity: "base" }))
                } catch (e) { root.fileItems = [] }
                root.loaded = true
            }
        }
        onExited: if (root.again) { root.again = false; running = true }
    }

    // Any change in the folder (from here, a file manager, a download, …) lists it again.
    Process {
        id: watcher
        command: ["gio", "monitor", "-d", root.dir]
        stdout: SplitParser { onRead: settle.restart() }
        onExited: restartWatch.start()   // gio died: try again shortly
    }
    Timer { id: restartWatch; interval: 3000; onTriggered: watcher.running = true }
    Timer { id: settle; interval: 120; onTriggered: root.refresh() }

    // ---- Recycle Bin (the Trash) ----
    property int binCount: 0
    readonly property bool binFull: binCount > 0
    function countBin() { if (!binList.running) binList.running = true }
    Process {
        id: binList
        running: true
        command: ["gio", "list", "trash:///"]
        stdout: StdioCollector { onStreamFinished: root.binCount = text.split("\n").filter(l => l !== "").length }
    }
    // Watches the Trash, so it fills and empties whoever trashes what
    Process {
        id: binWatch
        running: true
        command: ["gio", "monitor", "-d", "trash:///"]
        stdout: SplitParser { onRead: binSettle.restart() }
        onExited: binRestart.start()
    }
    Timer { id: binRestart; interval: 3000; onTriggered: binWatch.running = true }
    Timer { id: binSettle; interval: 150; onTriggered: root.countBin() }
    function openBin() { Quickshell.execDetached(["gio", "open", "trash:///"]) }
    function emptyBin() {
        Quickshell.execDetached(["gio", "trash", "--empty"])
        binSettle.restart()
    }

    // ---- what each item looks like ----
    readonly property var imageExt: ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif"]
    function ext(name) { const m = /\.([^.]+)$/.exec(name); return m ? m[1].toLowerCase() : "" }
    function isImage(item) { return !special(item) && !item.dir && imageExt.includes(ext(item.name)) }
    function isApp(item) { return !special(item) && !item.dir && item.name.endsWith(".desktop") }
    function label(item) { return item.bin ? "Recycle Bin" : item.drive ? item.drive.name : isApp(item) ? (item.app ?? item.name.replace(/\.desktop$/, "")) : item.name }
    // An icon name from the theme
    function iconName(item) {
        if (item.bin) return binFull ? "user-trash-full" : "user-trash"
        if (item.drive) return item.drive.card ? "media-flash-sd-mmc" : "drive-removable-media-usb"
        if (item.dir) return "folder"
        if (isApp(item)) return item.icon || "application-x-executable"
        const e = ext(item.name)
        const by = {
            pdf: "application-pdf", zip: "application-zip", "7z": "application-zip", rar: "application-zip",
            tar: "package-x-generic", gz: "package-x-generic", xz: "package-x-generic", zst: "package-x-generic", bz2: "package-x-generic",
            mp3: "audio-x-generic", flac: "audio-x-generic", wav: "audio-x-generic", ogg: "audio-x-generic", opus: "audio-x-generic", m4a: "audio-x-generic",
            mp4: "video-x-generic", mkv: "video-x-generic", webm: "video-x-generic", mov: "video-x-generic", avi: "video-x-generic",
            doc: "x-office-document", docx: "x-office-document", odt: "x-office-document", rtf: "x-office-document",
            sh: "application-x-shellscript", bash: "application-x-shellscript", zsh: "application-x-shellscript",
            appimage: "application-x-executable",
            txt: "text-x-generic", md: "text-x-generic", log: "text-x-generic"
        }
        if (by[e]) return by[e]
        if (Theme.lang(item.name)) return "text-x-script"
        if (item.exec) return "application-x-executable"
        return "text-x-generic"
    }

    // ---- actions ----
    function open(item) {
        if (item.bin) openBin()
        else if (item.drive) Drives.open(item.drive)
        else if (isApp(item)) Quickshell.execDetached(["gio", "launch", item.path])
        else Quickshell.execDetached(["xdg-open", item.path])
    }
    function trash(paths) {
        if (paths.length) Quickshell.execDetached(["gio", "trash", "--", ...paths])
    }
    // Rename; refuses to overwrite. Its spot on the desktop goes with it.
    function rename(item, newName) {
        if (special(item)) return
        newName = newName.trim()
        if (newName === "" || newName === item.name || newName.includes("/")) return
        if (items.some(i => i.name === newName)) return
        renamedTo = newName
        const p = Object.assign({}, positions)
        if (p[item.name]) { p[newName] = p[item.name]; delete p[item.name]; savePositions(p) }
        Quickshell.execDetached(["mv", "-n", "--", item.path, dir + "/" + newName])
    }
    // "New folder", "New folder 2", …
    function freeName(base, extension) {
        const taken = new Set(items.map(i => i.name))
        let n = base + extension
        for (let k = 2; taken.has(n); k++) n = base + " " + k + extension
        return n
    }
    property string renamedTo: ""  // keeps its spot until the folder listing catches up with the rename
    property string justMade: ""   // the desktop starts renaming this once it shows up
    function newFolder() {
        const n = freeName("New folder", "")
        justMade = n
        Quickshell.execDetached(["mkdir", "--", dir + "/" + n])
    }
    function newTextFile() {
        const n = freeName("New text file", ".txt")
        justMade = n
        Quickshell.execDetached(["touch", "--", dir + "/" + n])
    }
    function openFolder() { Quickshell.execDetached(["xdg-open", dir]) }
    function terminalHere() { Quickshell.execDetached(Config.term({ dir })) }

    // Copy files (paths or file:// URLs) onto the desktop; never overwrites.
    function copyIn(urls) {
        const paths = urls.map(u => decodeURIComponent(String(u).replace(/^file:\/\//, "")))
                          .filter(p => p.startsWith("/") && !p.startsWith(dir + "/"))
        if (paths.length) Quickshell.execDetached(["cp", "-rn", "--", ...paths, dir + "/"])
    }
    // Ctrl+C / Ctrl+V, in the text/uri-list format file managers use
    function copyToClipboard(paths) {
        if (!paths.length) return
        const list = paths.map(p => "file://" + encodeURI(p)).join("\n")
        Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", list])
    }
    function paste() { pasteProc.running = true }
    Process {
        id: pasteProc
        command: ["wl-paste", "--no-newline", "--type", "text/uri-list"]
        stdout: StdioCollector {
            onStreamFinished: root.copyIn(text.split(/\r?\n/).map(l => l.trim()).filter(l => l.startsWith("file://")))
        }
    }

    // Pin an app (a launcher DesktopEntry) to the desktop: copies its .desktop file here.
    function addApp(app) {
        if (!app?.id) return
        const id = app.id.replace(/\.desktop$/, "")
        Quickshell.execDetached(["sh", "-c",
            'for d in "${XDG_DATA_HOME:-$HOME/.local/share}" $(echo "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" | tr : " "); do ' +
            'f="$d/applications/$1.desktop"; [ -f "$f" ] || f="$d/applications/$(echo "$1" | tr - /).desktop"; ' +
            'if [ -f "$f" ]; then cp -n "$f" "$2/$1.desktop" && chmod +x "$2/$1.desktop"; ' +
            'gio set "$2/$1.desktop" metadata::trusted true 2>/dev/null; exit 0; fi; done; exit 1',
            "sh", id, dir])
    }

    IpcHandler {
        target: "desktop"
        function openBin(): void { root.openBin() }
        function refresh(): void { root.refresh() }
        function newFolder(): void { root.newFolder() }
        // Give the desktop the keyboard (SUPER+H), so h/j/k/l work right away
        function focus(): void { root.focusRequested() }
        // SUPER+H: go to the first empty workspace, then take the keyboard
        function reveal(): void { root.show() }
    }
    signal focusRequested()
    function show() {
        Hypr.dispatch('hl.dsp.focus({ workspace = "empty" })')
        grabSoon.restart()   // after the workspace switch, which would let go of the keyboard
    }
    Timer { id: grabSoon; interval: 200; onTriggered: root.focusRequested() }
}
