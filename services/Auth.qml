pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Polkit

// The polkit agent: when an app asks for admin rights (pkexec, GParted, a systemd unit, a
// package manager, …), the island asks for your password. Only one agent can be registered
// per session, so don't also run polkit-gnome / hyprpolkitagent.
Singleton {
    id: root

    readonly property bool registered: agent.isRegistered
    readonly property var flow: agent.flow
    readonly property bool open: agent.isActive && flow !== null
    signal failed()   // the view shakes

    // Who you authenticate as: usually yourself (wheel), sometimes root
    readonly property string identity: {
        const i = flow?.selectedIdentity
        return i?.displayName ?? i?.name ?? ""
    }

    function submit(text) { if (flow?.isResponseRequired) flow.submit(text) }
    function cancel() { flow?.cancelAuthenticationRequest() }

    PolkitAgent { id: agent }

    Connections {
        target: root.flow
        function onAuthenticationFailed() { root.failed() }
    }
}
