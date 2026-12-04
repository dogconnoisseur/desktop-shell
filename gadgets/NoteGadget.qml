import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.config

// A sticky note in pale lilac. Click to type; drag it by the top strip (or the toolbar grip).
// Saved to ~/.local/share/deskshell/sticky.txt half a second after you stop typing.
Gadget {
    id: n
    key: "note"
    w: 200
    h: 200
    gripHeight: 26

    property bool loaded: false
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/share/deskshell/sticky.txt"
        printErrors: false
        onLoaded: { area.text = text(); n.loaded = true }
        onLoadFailed: n.loaded = true
    }
    Timer { id: saveTimer; interval: 500; onTriggered: file.setText(area.text) }

    // Paper, with the bottom-right corner folded over
    Canvas {
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d"), w = width, h = height, f = 22
            ctx.reset()
            const g = ctx.createLinearGradient(0, 0, 0, h)
            g.addColorStop(0, "#e8e1ff"); g.addColorStop(1, "#cdc0fc")
            ctx.beginPath()
            ctx.moveTo(4, 0); ctx.lineTo(w - 4, 0); ctx.quadraticCurveTo(w, 0, w, 4)
            ctx.lineTo(w, h - f); ctx.lineTo(w - f, h); ctx.lineTo(4, h); ctx.quadraticCurveTo(0, h, 0, h - 4)
            ctx.lineTo(0, 4); ctx.quadraticCurveTo(0, 0, 4, 0)
            ctx.fillStyle = g; ctx.fill()
            ctx.beginPath(); ctx.moveTo(w, h - f); ctx.lineTo(w - f + 3, h - f + 3); ctx.lineTo(w - f, h); ctx.closePath()
            ctx.fillStyle = "#a995f2"; ctx.fill()
            ctx.fillStyle = "rgba(139, 108, 246, 0.15)"
            ctx.fillRect(0, 0, w, 26)
        }
    }

    ScrollView {
        anchors { fill: parent; topMargin: 30; leftMargin: 12; rightMargin: 12; bottomMargin: 18 }
        TextArea {
            id: area
            wrapMode: TextArea.Wrap
            color: "#2b2147"
            placeholderText: "Write something…"
            placeholderTextColor: Qt.rgba(0.17, 0.13, 0.28, 0.4)
            selectionColor: Qt.rgba(0.55, 0.42, 0.96, 0.4)
            selectedTextColor: "#2b2147"
            font.family: Theme.font
            font.pixelSize: 14
            background: null
            padding: 0
            onTextChanged: if (n.loaded) saveTimer.restart()
        }
    }
}
