pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Wi-Fi picker in the island (the Wi-Fi tile, or "wifi" in the launcher): nearby networks,
// connect, disconnect, forget, Wi-Fi on/off. Talks to NetworkManager through nmcli.
// A new network's password goes to nmcli through a private file (passwd-file), never on a
// command line, where other programs could read it.
//   qs ipc -p <shell dir> call wifi <toggle|close>
Singleton {
    id: root

    property bool open: false
    function toggle() { open ? close() : show() }
    function show() {
        Launcher.close(); Mirror.close(); Bt.close(); Sound.close(); Tray.close()
        selected = 0; asking = ""; error = ""
        open = true
        refresh(false)          // what NetworkManager already knows, at once
        rescan()                // then a fresh scan
    }
    function close() { open = false; asking = ""; error = "" }

    property bool enabled: true         // the Wi-Fi radio
    property string device: ""          // e.g. wlan0
    property var networks: []           // { ssid, signal, security, secure, inUse, saved }
    property var savedNames: []
    property int selected: 0
    property bool scanning: false
    property string connecting: ""      // ssid being connected to
    property string asking: ""          // ssid whose password is being typed
    property string error: ""
    property bool settingsLooking: false    // Settings shows the list (its Wi-Fi & Bluetooth page)
    onSettingsLookingChanged: if (settingsLooking) { error = ""; asking = ""; refresh(false); rescan() }

    onNetworksChanged: if (selected >= networks.length) selected = Math.max(0, networks.length - 1)

    // nmcli -t output: fields split on ":", with "\:" and "\\" escaped inside them
    function fields(line) {
        const out = []
        let cur = ""
        for (let i = 0; i < line.length; i++) {
            const c = line[i]
            if (c === "\\" && i + 1 < line.length) cur += line[++i]
            else if (c === ":") { out.push(cur); cur = "" }
            else cur += c
        }
        out.push(cur)
        return out
    }

    function refresh(rescanNow) {
        if (!radioProc.running) radioProc.running = true
        if (!savedProc.running) savedProc.running = true
        listProc.rescanNow = rescanNow
        if (!listProc.running) listProc.running = true
    }
    function rescan() { scanning = true; refresh(true) }

    Process {
        id: radioProc
        // radio state, then the Wi-Fi device's name
        command: ["sh", "-c", "nmcli -t radio wifi; nmcli -t -f DEVICE,TYPE device | grep ':wifi$' | head -1 | cut -d: -f1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [radio, dev] = text.trim().split("\n")
                root.enabled = radio === "enabled"
                root.device = dev ?? ""
            }
        }
    }
    Process {
        id: savedProc
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.savedNames = text.trim().split("\n").map(l => root.fields(l))
                .filter(f => f[1] === "802-11-wireless").map(f => f[0])
        }
    }
    Process {
        id: listProc
        property bool rescanNow: false
        command: ["nmcli", "-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "device", "wifi", "list",
                  "--rescan", rescanNow ? "yes" : "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const best = {}
                for (const line of text.split("\n")) {
                    if (!line) continue
                    const [use, sig, sec, ssid] = root.fields(line)
                    if (!ssid) continue                     // hidden networks
                    const n = { ssid, signal: parseInt(sig) || 0, security: sec, secure: sec !== "" && sec !== "--",
                                inUse: use === "*", saved: root.savedNames.includes(ssid) }
                    const old = best[ssid]
                    if (!old || n.inUse || (!old.inUse && n.signal > old.signal)) best[ssid] = n
                }
                // Connected first, then ones you've used, then by signal
                root.networks = Object.values(best).sort((a, b) =>
                    (b.inUse - a.inUse) || (b.saved - a.saved) || (b.signal - a.signal))
            }
        }
        onExited: if (rescanNow) root.scanning = false
    }
    // Refresh while open as NetworkManager reports changes
    Connections {
        target: Network
        function onConnectedTo() { if (root.open || root.settingsLooking) root.refresh(false) }
        function onDisconnected() { if (root.open || root.settingsLooking) root.refresh(false) }
    }

    // ---- actions ----
    function activate(i) {
        const n = networks[i ?? selected]
        if (!n || connecting) return
        error = ""
        if (n.inUse) { run(["nmcli", "device", "disconnect", device], ""); return }
        if (n.secure && !n.saved) {
            if (/802\.1X/.test(n.security)) { error = "Enterprise network: set it up with nmtui"; return }
            asking = n.ssid
            return
        }
        // Saved or open: nmcli reuses the saved profile
        run(["nmcli", "device", "wifi", "connect", n.ssid], n.ssid)
    }

    function submitPassword(password) {
        const n = networks.find(x => x.ssid === asking)
        if (!n || !password) return
        // WPA3-only networks need SAE; WPA2 (and WPA2/WPA3 mixed) take a PSK
        const keyMgmt = /WPA3/.test(n.security) && !/WPA[12]/.test(n.security) ? "sae" : "wpa-psk"
        const file = Quickshell.env("XDG_RUNTIME_DIR") + "/islet-wifi-" + Date.now()
        passProc.password = password
        passProc.command = ["sh", "-c",
            'f="$1"; ssid="$2"; umask 077\n'
            + 'printf "802-11-wireless-security.psk:" > "$f" && cat >> "$f" || exit 1\n'
            + 'nmcli connection delete id "$ssid" >/dev/null 2>&1\n'
            + 'nmcli connection add type wifi con-name "$ssid" ssid "$ssid" wifi-sec.key-mgmt "$3" >/dev/null || { rm -f "$f"; exit 1; }\n'
            + 'if nmcli connection up id "$ssid" passwd-file "$f"; then rm -f "$f"; else s=$?; rm -f "$f"; nmcli connection delete id "$ssid" >/dev/null 2>&1; exit $s; fi',
            "sh", file, n.ssid, keyMgmt]
        connecting = n.ssid
        asking = ""
        passProc.running = true
    }
    Process {
        id: passProc
        property string password: ""
        stdinEnabled: true
        onStarted: { write(password); password = ""; stdinEnabled = false }
        stderr: StdioCollector { id: passErr }
        onExited: code => {
            stdinEnabled = true
            const ssid = root.connecting
            root.connecting = ""
            if (code !== 0) {
                root.error = /secrets|password|802-11-wireless-security/i.test(passErr.text)
                    ? "Wrong password for " + ssid : "Couldn't connect to " + ssid
                root.asking = /secrets|password/i.test(passErr.text) ? ssid : ""
            }
            root.refresh(false)
        }
    }

    function forget(i) {
        const n = networks[i ?? selected]
        if (!n?.saved) return
        run(["nmcli", "connection", "delete", "id", n.ssid], "")
    }
    function setEnabled(on) { run(["nmcli", "radio", "wifi", on ? "on" : "off"], ""); enabled = on }

    function run(cmd, ssid) {
        actProc.command = cmd
        connecting = ssid
        actProc.running = true
    }
    Process {
        id: actProc
        stderr: StdioCollector { id: actErr }
        onExited: code => {
            const ssid = root.connecting
            root.connecting = ""
            if (code !== 0) {
                // A saved network whose password changed: ask for the new one
                if (ssid && /secrets|password/i.test(actErr.text)) { root.asking = ssid; root.error = "Password needed for " + ssid }
                else root.error = actErr.text.trim().replace(/^Error:\s*/, "").split("\n")[0] || "Failed"
            }
            root.refresh(false)
        }
    }

    function move(d) {
        if (!networks.length) return
        selected = Math.max(0, Math.min(networks.length - 1, selected + d))
    }

    IpcHandler {
        target: "wifi"
        function toggle(): void { root.toggle() }
        function close(): void { root.close() }
    }
}
