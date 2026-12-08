pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Camera mirror: the island drops down into a live webcam preview (SUPER+C).
// Closes on SUPER+C again, Esc, a click, or after two minutes so the camera is never left on.
Singleton {
    id: root

    property bool open: false
    function toggle() { open ? close() : show() }
    function show() { open = true }   // closes the other pop-ups: IslandState.opened
    function close() { open = false }

    Timer { running: root.open; interval: 120000; onTriggered: root.close() }

    IpcHandler {
        target: "mirror"
        function toggle(): void { root.toggle() }
    }
}
