pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// USB drives and SD cards, from scripts/drives. A drive is mounted as it's plugged in
// (udisks, under /run/media/$USER), shows on the desktop beside the Recycle Bin, and pops up
// on the island (click to open). Eject it from the desktop's menu or the launcher ("eject");
// the island says when it's safe to pull out, or that it was pulled out without ejecting.
Singleton {
    id: root

    // [{ dev, disk, name, size, fstype, mount, uuid, card }], one per filesystem
    property var all: []
    property bool listed: false        // the first list is what was already plugged in: no pop-ups
    property var ejecting: ({})        // disk -> true while it's being ejected
    property var ejectedAt: ({})       // disk -> when; its last list updates aren't "pulled out"
    property string openWhenMounted: ""   // dev

    signal arrived(var drive)
    signal pulled(var drive)           // gone while mounted, without ejecting
    signal ejected(var drive)
    signal failed(var drive, string why)

    function find(dev) { return all.find(d => d.dev === dev) ?? null }
    // Several filesystems on one stick share its disk: ejecting one ejects them all
    function ofDisk(disk) { return all.filter(d => d.disk === disk) }

    function mount(d) { if (!d.mount) Quickshell.execDetached(["udisksctl", "mount", "-b", d.dev]) }
    function open(d) {
        if (d.mount) Quickshell.execDetached(["xdg-open", d.mount])
        else { openWhenMounted = d.dev; mount(d) }
    }
    function eject(d) {
        if (ejecting[d.disk]) return
        ejecting = Object.assign({}, ejecting, { [d.disk]: true })
        const p = ejector.createObject(root, { drive: d })
        p.running = true
    }
    Component {
        id: ejector
        Process {
            id: p
            property var drive
            command: [Quickshell.shellDir + "/scripts/drives", "eject", drive.disk]
            stderr: StdioCollector { id: why }
            onExited: code => {
                const e = Object.assign({}, root.ejecting)
                delete e[p.drive.disk]
                root.ejecting = e
                if (code === 0) {
                    root.ejectedAt = Object.assign({}, root.ejectedAt, { [p.drive.disk]: Date.now() })
                    root.ejected(p.drive)
                }
                else root.failed(p.drive, why.text.trim() || "Couldn't eject it")
                p.destroy()
            }
        }
    }

    Process {
        id: watcher
        running: true
        command: [Quickshell.shellDir + "/scripts/drives", "watch"]
        stdout: SplitParser {
            onRead: line => {
                let m = null
                try { m = JSON.parse(line) } catch (e) { return }
                if (m.drives) root.update(m.drives)
            }
        }
        onExited: restart.start()
    }
    Timer { id: restart; interval: 3000; onTriggered: watcher.running = true }

    function update(now) {
        const before = all
        all = now
        if (!listed) { listed = true; return }
        for (const d of now) {
            if (before.some(b => b.dev === d.dev)) continue
            if (Config.mountDrives) mount(d)
            arrived(d)
        }
        for (const b of before) {
            if (now.some(d => d.dev === b.dev)) continue
            if (b.mount && !ejecting[b.disk] && !(Date.now() - (ejectedAt[b.disk] ?? 0) < 10000)) pulled(b)
        }
        if (openWhenMounted !== "") {
            const d = find(openWhenMounted)
            if (!d) openWhenMounted = ""
            else if (d.mount) { openWhenMounted = ""; open(d) }
        }
    }
}
