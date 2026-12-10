pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Browser downloads into ~/Downloads (Firefox's .part, Chromium's .crdownload), from
// scripts/downloads. While any run, the island's bubble shows how far it's got; a finished
// one pops up (click to open it).
Singleton {
    id: root

    property var active: []            // [{ name, size, speed }]
    readonly property bool running: active.length > 0
    readonly property var current: active[0] ?? null
    signal finished(string path)

    // 35651584 → "34 MB"
    function size(b) {
        if (b >= 1 << 30) return (b / (1 << 30)).toFixed(1) + " GB"
        if (b >= 1 << 20) return Math.round(b / (1 << 20)) + " MB"
        if (b >= 1 << 10) return Math.round(b / (1 << 10)) + " KB"
        return b + " B"
    }
    function openFolder() { Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/Downloads"]) }

    Process {
        id: watcher
        running: Config.showDownloads
        command: [Quickshell.shellDir + "/scripts/downloads"]
        stdout: SplitParser {
            onRead: line => {
                let m = null
                try { m = JSON.parse(line) } catch (e) { return }
                if (m.active) root.active = m.active
                if (m.done) root.finished(m.done)
            }
        }
        onRunningChanged: if (!running) root.active = []
    }
}
