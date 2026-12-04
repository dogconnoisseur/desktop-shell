pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// NetworkManager state via nmcli. `nmcli monitor` drives refreshes.
Singleton {
    id: root

    property string type: ""        // "wifi" | "ethernet" | ""
    property string name: ""        // SSID or connection name
    property int strength: 0        // wifi signal 0-100
    readonly property bool connected: type !== ""

    signal connectedTo(string type, string name)
    signal disconnected(string lastName)

    property bool initialized: false

    function refresh() { devProc.running = true }

    // `nmcli monitor` prints a line on every state change; debounce them.
    Process {
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser { onRead: debounce.restart() }
    }
    Timer { id: debounce; interval: 600; onTriggered: root.refresh() }
    // `nmcli monitor` reports changes; this only catches signal strength drifting
    Timer { interval: 60000; running: true; repeat: true; onTriggered: root.refresh() }

    Process {
        id: devProc
        running: true
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let found = null
                for (const line of text.trim().split("\n")) {
                    const [t, state, ...rest] = line.split(":")
                    if (state !== "connected" || (t !== "wifi" && t !== "ethernet")) continue
                    const conn = { type: t, name: rest.join(":").replace(/\\:/g, ":") }
                    if (!found || t === "ethernet") found = conn
                }
                const prevName = root.name
                const wasConnected = root.connected
                root.type = found?.type ?? ""
                root.name = found?.name ?? ""

                if (root.initialized) {
                    if (found && (!wasConnected || prevName !== root.name))
                        root.connectedTo(root.type, root.name)
                    else if (!found && wasConnected)
                        root.disconnected(prevName)
                }
                root.initialized = true
                if (root.type === "wifi") sigProc.running = true
            }
        }
    }

    Process {
        id: sigProc
        command: ["nmcli", "-t", "-f", "IN-USE,SIGNAL", "device", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.split("\n").find(l => l.startsWith("*:"))
                root.strength = line ? parseInt(line.split(":")[1]) || 0 : 0
            }
        }
    }
}
