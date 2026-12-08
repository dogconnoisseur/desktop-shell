import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs.config
import qs.services
import qs.components

// Bluetooth picker. Keys: j/k or arrows (Ctrl+j/k too) to move, Enter to connect (disconnect
// a connected device, pair a new one), x twice to forget a device, r to look again, b to turn
// Bluetooth on/off, Esc to close.
View {
    id: v
    readonly property bool listShown: Bt.enabled && Bt.entries.length > 0
    wantW: 440
    cornerRadius: 24
    wantH: 60 + (listShown ? list.implicitHeight + 8 : 40) + 30

    property var confirmForget: null
    onShownChanged: if (shown) keys.forceActiveFocus()
    Connections {
        target: Bt
        function onSelectedChanged() { v.confirmForget = null }
    }
    function forgetSelected() {
        const d = Bt.current
        if (!d?.paired) return
        if (confirmForget === d) { Bt.forget(); confirmForget = null }
        else confirmForget = d
    }

    Item {
        id: keys
        focus: v.shown
        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            const k = event.key
            if (k === Qt.Key_Escape) { if (v.confirmForget) v.confirmForget = null; else Bt.close() }   // a forget waiting first
            else if (k === Qt.Key_J || k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && k === Qt.Key_N)) Bt.move(1)
            else if (k === Qt.Key_K || k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && k === Qt.Key_P)) Bt.move(-1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Bt.activate()
            else if (k === Qt.Key_X || k === Qt.Key_Delete) v.forgetSelected()
            else if (k === Qt.Key_R) { Bt.scan(false); Qt.callLater(() => Bt.scan(true)) }
            else if (k === Qt.Key_B) Bt.setEnabled(!Bt.enabled)
            else return
            event.accepted = true
        }
    }

    // A device's kind, from the icon name BlueZ gives it
    function deviceIcon(d) {
        const i = d?.icon ?? ""
        return /audio-head|headphone|headset/.test(i) ? Theme.icons.headphones
             : /audio|speaker/.test(i) ? Theme.icons.speaker
             : /keyboard/.test(i) ? Theme.icons.keyboard
             : /mouse|tablet/.test(i) ? Theme.icons.mouse
             : /gaming|joystick/.test(i) ? Theme.icons.game
             : /phone/.test(i) ? Theme.icons.phone
             : /computer/.test(i) ? Theme.icons.laptop
             : Theme.icons.bt
    }

    // ---- header: state, look again, on/off ----
    RowLayout {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 18; rightMargin: 18 }
        spacing: 10
        IconBox { icon: !Bt.enabled ? Theme.icons.btOff : Bt.connected.length ? Theme.icons.btConnected : Theme.icons.bt }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { text: "Bluetooth"; font.weight: Font.DemiBold }
            Label {
                Layout.fillWidth: true
                text: !Bt.available ? "Not available · needs BlueZ and the bluetooth service"
                    : Bt.error ? Bt.error
                    : Bt.pairing ? "Pairing with " + Bt.label(Bt.pairing) + "…"
                    : Bt.connecting ? "Connecting to " + Bt.label(Bt.connecting) + "…"
                    : !Bt.enabled ? "Off"
                    : Bt.connected.length ? "Connected to " + Bt.connected.map(d => Bt.label(d)).join(", ")
                    : "Not connected"
                color: Bt.error || !Bt.available ? Theme.red : Theme.fgDim
                font.pixelSize: Theme.fontSmall
                elide: Text.ElideRight
            }
        }
        // Look for devices again (turns while looking)
        IconButton {
            visible: Bt.enabled
            icon: Theme.icons.restart
            iconSize: Theme.iconMedium
            RotationAnimation on rotation { running: Bt.scanning; loops: Animation.Infinite; from: 0; to: 360; duration: 900 }
            onClicked: { Bt.scan(false); Qt.callLater(() => Bt.scan(true)) }
        }
        Toggle { visible: Bt.available; on: Bt.enabled; onToggled: Bt.setEnabled(!Bt.enabled) }
    }

    // ---- devices ----
    Label {
        visible: !v.listShown
        anchors { top: header.bottom; topMargin: 16; horizontalCenter: parent.horizontalCenter }
        text: !Bt.available ? "pacman -S bluez  ·  systemctl enable --now bluetooth"
            : !Bt.enabled ? "Bluetooth is off  ·  b to turn it on"
            : Bt.scanning ? "Looking for devices…" : "No devices found"
        color: Theme.fgDim
    }

    DeviceList {
        id: list
        visible: v.listShown
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 6; leftMargin: 12; rightMargin: 12 }
        height: implicitHeight
        entries: Bt.entries
        selected: Bt.selected
        onHovered: i => Bt.selected = i
        onClicked: i => Bt.activate(i)
        row: d => ({
            icon: v.deviceIcon(d),
            iconColor: Theme.icon,
            name: Bt.label(d),
            bold: d.connected,
            status: v.confirmForget === d ? "x again to forget"
                : d.pairing || Bt.pairing === d ? "Pairing…"
                : d.state === BluetoothDeviceState.Connecting || Bt.connecting === d ? "Connecting…"
                : d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                : d.connected ? (d === Bt.current ? "↵ disconnect"
                                 : "Connected" + (d.batteryAvailable ? ` · ${Math.round(d.battery * 100)}%` : ""))
                : d.paired ? (d === Bt.current ? "↵ connect" : "")
                : d === Bt.current ? "↵ pair" : "",
            statusColor: v.confirmForget === d ? Theme.red : d.connected ? Theme.accentLight : Theme.fgDim
        })
    }

    // ---- key hints ----
    Label {
        anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
        text: "↵ connect  ·  x forget  ·  r look again  ·  b Bluetooth " + (Bt.enabled ? "off" : "on") + "  ·  Esc close"
        color: Qt.alpha(Theme.fgDim, 0.8)
        font.pixelSize: Theme.fontCaption
    }
}
