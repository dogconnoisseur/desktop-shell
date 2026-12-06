pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config

// Which speaker / headphones play, and which microphone records: the PipeWire defaults.
// The picker is in the island (the sound tile, or "sound" in the launcher). Apps follow the
// default unless you've pinned them to a device yourself (pavucontrol).
//   qs ipc -p <shell dir> call sound <toggle|close>
Singleton {
    id: root

    readonly property var devices: (Pipewire.nodes.values ?? []).filter(n => n.audio && !n.isStream)
    readonly property var outputs: devices.filter(n => n.isSink)
    readonly property var inputs: devices.filter(n => !n.isSink)
    readonly property PwNode output: Pipewire.defaultAudioSink
    readonly property PwNode input: Pipewire.defaultAudioSource

    // Volume and mute state of every device, needed only while the picker shows them
    PwObjectTracker { objects: root.open ? root.devices : [] }

    function label(n) { return n?.description || n?.nickname || n?.name || "" }
    function isDefault(n) { return n === output || n === input }
    function bluetooth(n) { return (n?.name ?? "").startsWith("bluez_") }
    function icon(n) {
        const name = n?.name ?? ""
        if (bluetooth(n)) return Theme.icons.headphones
        if (!n?.isSink) return Theme.icons.mic
        if (/hdmi|displayport/i.test(name + label(n))) return Theme.icons.monitor
        if (/headphone|headset/i.test(label(n))) return Theme.icons.headphones
        return Theme.icons.speaker
    }

    // The picker's rows: section headers and devices. `selected` indexes these.
    readonly property var entries: {
        const out = []
        if (outputs.length) { out.push({ header: "Output" }); for (const n of outputs) out.push({ dev: n }) }
        if (inputs.length) { out.push({ header: "Input" }); for (const n of inputs) out.push({ dev: n }) }
        return out
    }
    property int selected: 1
    onEntriesChanged: if (!entries[selected]?.dev) selected = firstDevice(Math.min(selected, entries.length - 1))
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
    function toggle() { open ? close() : show() }
    function show() {
        Launcher.close(); Mirror.close(); Wifi.close(); Shifts.close(); Bt.close(); Tray.close()
        // Start on the output in use
        const i = entries.findIndex(e => e.dev && e.dev === output)
        selected = i >= 0 ? i : firstDevice(0)
        open = true
    }
    function close() { open = false }

    function activate(i) {
        const n = entries[i ?? selected]?.dev
        if (!n) return
        if (n.isSink) Pipewire.preferredDefaultAudioSink = n
        else Pipewire.preferredDefaultAudioSource = n
    }

    IpcHandler {
        target: "sound"
        function toggle(): void { root.toggle() }
        function close(): void { root.close() }
    }
}
