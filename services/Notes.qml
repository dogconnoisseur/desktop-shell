pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Quick notes, one per line in ~/.local/share/islet/notes.txt, newest first. Kept in the
// launcher: type ";" (or SUPER+SHIFT+N), then a note and Enter to add it; the list below
// filters as you type, Enter copies one, Delete removes it.
Singleton {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.local/share/islet/notes.txt"
    readonly property var list: file.text().split("\n").map(l => l.trim()).filter(l => l !== "")

    function add(text) {
        const t = text.replace(/\s*\n\s*/g, " ").trim()
        if (t === "") return
        save([t].concat(list.filter(l => l !== t)))   // the same note again moves it to the top
    }
    function remove(text) { save(list.filter(l => l !== text)) }
    function save(lines) { file.setText(lines.join("\n") + (lines.length ? "\n" : "")) }

    FileView {
        id: file
        path: root.path
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
}
