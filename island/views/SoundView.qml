import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Sound picker: where sound plays and which microphone records. Keys: j/k or arrows (Ctrl+j/k
// too) to move, Enter to use the selected device, m to mute it, Esc to close.
View {
    id: v
    wantW: 440
    cornerRadius: 24
    wantH: 60 + (Sound.entries.length ? list.implicitHeight + 8 : 40) + 30

    onShownChanged: if (shown) keys.forceActiveFocus()

    Item {
        id: keys
        focus: v.shown
        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            const k = event.key
            const n = Sound.entries[Sound.selected]?.dev
            if (k === Qt.Key_Escape) Sound.close()
            else if (k === Qt.Key_J || k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && k === Qt.Key_N)) Sound.move(1)
            else if (k === Qt.Key_K || k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && k === Qt.Key_P)) Sound.move(-1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Sound.activate()
            else if (k === Qt.Key_M) { if (n?.audio) n.audio.muted = !n.audio.muted }
            else return
            event.accepted = true
        }
    }

    // ---- header: what plays where ----
    RowLayout {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 18; rightMargin: 18 }
        spacing: 10
        IconBox { icon: Sound.output ? Sound.icon(Sound.output) : Theme.icons.volMute }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { text: "Sound"; font.weight: Font.DemiBold }
            Label {
                Layout.fillWidth: true
                text: Sound.output ? "Playing on " + Sound.label(Sound.output) : "No output"
                color: Theme.fgDim
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
            }
        }
    }

    Label {
        visible: !Sound.entries.length
        anchors { top: header.bottom; topMargin: 16; horizontalCenter: parent.horizontalCenter }
        text: "No audio devices"
        color: Theme.fgDim
    }

    DeviceList {
        id: list
        visible: Sound.entries.length > 0
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 6; leftMargin: 12; rightMargin: 12 }
        height: implicitHeight
        entries: Sound.entries
        selected: Sound.selected
        onHovered: i => Sound.selected = i
        onClicked: i => Sound.activate(i)
        row: n => {
            const used = Sound.isDefault(n)
            const muted = n.audio?.muted ?? false
            const current = Sound.entries[Sound.selected]?.dev === n
            return {
                icon: muted ? (n.isSink ? Theme.icons.volMute : Theme.icons.micOff) : Sound.icon(n),
                iconColor: used ? Theme.accentLight : Theme.fg,
                name: Sound.label(n),
                bold: used,
                status: muted ? "Muted" + (current ? " · m to unmute" : "")
                      : used ? `In use · ${Math.round((n.audio?.volume ?? 0) * 100)}%`
                      : current ? "↵ use" : "",
                statusColor: muted ? Theme.red : used ? Theme.accentLight : Theme.fgDim
            }
        }
    }

    // ---- key hints ----
    Label {
        anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
        text: "↵ use  ·  m mute  ·  Esc close"
        color: Qt.alpha(Theme.fgDim, 0.8)
        font.pixelSize: Theme.fontSizeSmall - 1
    }
}
