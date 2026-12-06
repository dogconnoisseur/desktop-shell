import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

// A scratchpad saved to ~/.local/share/deskshell/notes.txt (half a second after you stop typing).
Card {
    signal leave()
    function edit() { area.forceActiveFocus(); area.cursorPosition = area.length }
    id: card
    title: "Notes"

    readonly property string dir: Quickshell.env("HOME") + "/.local/share/deskshell"
    property bool loaded: false

    Process {
        running: true
        command: ["mkdir", "-p", card.dir]
        onExited: file.path = card.dir + "/notes.txt"
    }

    FileView {
        id: file
        printErrors: false
        onLoaded: { area.text = text(); card.loaded = true }
        onLoadFailed: card.loaded = true          // no file yet: start empty
    }

    Timer {
        id: saveTimer
        interval: 500
        onTriggered: file.setText(area.text)
    }

    Label {
        anchors { top: parent.top; right: parent.right; topMargin: 15; rightMargin: 18 }
        parent: card
        text: saveTimer.running ? "Saving…" : "Saved"
        visible: card.loaded && area.activeFocus
        color: Theme.fgDim
        font.pixelSize: Theme.fontSizeSmall
    }

    ScrollView {
        anchors.fill: parent
        clip: true

        TextArea {
            id: area
            placeholderText: "Write something…"
            placeholderTextColor: Theme.fgDim
            color: Theme.fg
            selectionColor: Theme.accent
            selectedTextColor: "white"
            font.family: Theme.font
            font.pixelSize: Theme.fontSize + 1
            wrapMode: TextArea.Wrap
            background: null
            padding: 0
            onTextChanged: if (card.loaded) saveTimer.restart()
            // Esc: back to moving around the widgets with the keys
            Keys.onEscapePressed: card.leave()
        }
    }
}
