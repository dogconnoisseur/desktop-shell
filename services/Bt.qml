pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import qs.config

// Bluetooth through BlueZ (the bluetooth service must be running): your devices and the ones
// nearby, connect / disconnect / pair / forget, Bluetooth on/off. The picker is in the island
// (the Bluetooth tile, or "bluetooth" in the launcher). Named Bt: Bluetooth is Quickshell's.
// Pairing works for devices that need no PIN (headphones, speakers, most mice); a keyboard
// that asks you to type a code needs bluetoothctl.
//   qs ipc -p <shell dir> call bluetooth <toggle|close>
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property bool scanning: adapter?.discovering ?? false

    // Paired devices first (connected at the top), then named devices nearby
    readonly property var paired: sorted((adapter?.devices.values ?? []).filter(d => d.paired || d.connected))
    readonly property var nearby: sorted((adapter?.devices.values ?? []).filter(d => !d.paired && !d.connected && named(d)))
    readonly property var connected: paired.filter(d => d.connected)
    function sorted(list) {
        return list.slice().sort((a, b) => (b.connected - a.connected) || label(a).localeCompare(label(b)))
    }
    // Devices BlueZ hasn't learned a name for show their address as the name
    function named(d) { return !!d.deviceName && !/^([0-9A-F]{2}[-:]){5}[0-9A-F]{2}$/i.test(d.deviceName) }
    function label(d) { return d?.name || d?.deviceName || d?.address || "" }

    // The picker's rows: section headers and devices. `selected` indexes these.
    readonly property var entries: {
        const out = []
        if (paired.length) { out.push({ header: "My devices" }); for (const d of paired) out.push({ dev: d }) }
        if (nearby.length) { out.push({ header: "Nearby" }); for (const d of nearby) out.push({ dev: d }) }
        return out
    }
    property int selected: 1
    readonly property var current: entries[selected]?.dev ?? null
    onEntriesChanged: {
        // Stay on the same device as the list reorders
        const i = keep ? entries.findIndex(e => e.dev === keep) : -1
        selected = i >= 0 ? i : firstDevice(Math.min(selected, entries.length - 1))
    }
    property var keep: null
    onSelectedChanged: keep = entries[selected]?.dev ?? null
    function firstDevice(from) {
        for (let i = Math.max(0, from); i < entries.length; i++) if (entries[i].dev) return i
        for (let i = Math.max(0, from); i >= 0; i--) if (entries[i]?.dev) return i
        return 0
    }
    function move(d) {
        let i = selected + d
        while (i >= 0 && i < entries.length && !entries[i].dev) i += d
        if (i >= 0 && i < entries.length) selected = i
    }

    property bool open: false
    property string error: ""
    function toggle() { open ? close() : show() }
    function show() {
        Launcher.close(); Mirror.close(); Wifi.close(); Shifts.close(); Sound.close(); Tray.close()
        error = ""
        selected = firstDevice(0)
        open = true
        if (enabled) scan(true)
    }
    function close() {
        open = false
        error = ""
        scan(settingsLooking)
    }
    // Look for devices only while the picker is open: discovery costs power and radio time
    function scan(on) { if (adapter && adapter.enabled && adapter.discovering !== on) adapter.discovering = on }
    function setEnabled(on) {
        if (!adapter) return
        adapter.enabled = on
        if (on && open) Qt.callLater(() => scan(true))
    }

    // ---- actions ----
    function busy(d) {
        return d && (d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting)
    }
    function activate(i) {
        const d = entries[i ?? selected]?.dev
        if (!d || busy(d)) return
        error = ""
        if (d.connected) d.disconnect()
        else if (d.paired) connectTo(d)
        else {
            // Trust it, so it can reconnect by itself next time; connect once paired
            d.trusted = true
            pairing = d
            pairWatch.restart()
            d.pair()
        }
    }
    function connectTo(d) {
        connecting = d
        connectWatch.restart()
        d.connect()
    }
    function forget(i) {
        const d = entries[i ?? selected]?.dev
        if (d?.paired) d.forget()
    }
    // The same, by device (Settings' Wi-Fi & Bluetooth page)
    function use(d) { const i = entries.findIndex(e => e.dev === d); if (i >= 0) activate(i) }
    function forgetDevice(d) { if (d?.paired) d.forget() }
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
    // Look for devices while Settings shows its Bluetooth list too
    property bool settingsLooking: false
    onSettingsLookingChanged: if (!open) scan(settingsLooking)

    // BlueZ reports how a pair or connect went only through the device's state: watch it
    property var pairing: null
    Timer {
        id: pairWatch
        interval: 500
        repeat: true
        property int ticks: 0
        onRunningChanged: if (running) ticks = 0
        onTriggered: {
            const d = root.pairing
            if (!d) { stop(); return }
            if (d.paired) { stop(); root.pairing = null; root.connectTo(d); return }
            if (++ticks > 60 || (ticks > 4 && !d.pairing)) {
                stop(); root.pairing = null
                root.error = "Couldn't pair with " + root.label(d)
            }
        }
    }
    property var connecting: null
    Timer {
        id: connectWatch
        interval: 500
        repeat: true
        property int ticks: 0
        onRunningChanged: if (running) ticks = 0
        onTriggered: {
            const d = root.connecting
            if (!d || d.connected) { stop(); root.connecting = null; return }
            if (++ticks > 40 || (ticks > 4 && d.state === BluetoothDeviceState.Disconnected)) {
                stop(); root.connecting = null
                root.error = "Couldn't connect to " + root.label(d)
            }
        }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle(): void { root.toggle() }
        function close(): void { root.close() }
    }
}
