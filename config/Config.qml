pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Behaviour knobs. The island's are set in Settings (the Island page) and kept in
// ~/.local/share/islet/island.json; the rest are fixed here.
Singleton {
    id: root

    // ---- set in Settings: the island ----
    property alias dotted: island.dotted                // the resting island as a dot (SUPER+I)
    property alias hoverDelay: island.hoverDelay        // ms the pointer must rest on the island before it opens
    property alias hotCorner: island.hotCorner          // the top-right corner opens the overview
    // Pop-ups: what the island announces
    property alias showNotifications: island.showNotifications
    property alias showFocusEvents: island.showFocusEvents   // window and workspace switches
    property alias showOsd: island.showOsd              // volume and brightness
    property alias showPower: island.showPower          // charging, on battery, low battery
    property alias showNetwork: island.showNetwork      // connected, disconnected
    property alias showPrivacy: island.showPrivacy      // an app starts using the mic or camera
    property alias showMicMute: island.showMicMute      // the mic mute key
    property alias showCaptures: island.showCaptures    // screenshot and recording previews
    property alias showClaude: island.showClaude        // Claude Code needs you, is done, usage
    property alias showShifts: island.showShifts        // work shift reminders
    // How long things stay up (ms), and when the battery counts as low (percent)
    property alias notifTimeout: island.notifTimeout
    property alias statusTimeout: island.statusTimeout
    property alias shotTimeout: island.shotTimeout      // screenshot preview
    property alias osdTimeout: island.osdTimeout
    property alias lowBattery: island.lowBattery

    function set(key, value) { island[key] = value }

    FileView {
        path: Quickshell.env("HOME") + "/.local/share/islet/island.json"
        blockLoading: true                              // settled before anything reads them
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()                // a change here: save it

        JsonAdapter {
            id: island
            property bool dotted: false
            property int hoverDelay: 300
            property bool hotCorner: true
            property bool showNotifications: true
            property bool showFocusEvents: true
            property bool showOsd: true
            property bool showPower: true
            property bool showNetwork: true
            property bool showPrivacy: true
            property bool showMicMute: true
            property bool showCaptures: true
            property bool showClaude: true
            property bool showShifts: true
            property int notifTimeout: 5000
            property int statusTimeout: 2500
            property int shotTimeout: 4000
            property int osdTimeout: 1500
            property int lowBattery: 15
        }
    }

    // ---- fixed ----
    readonly property int focusTimeout: 1200      // window/workspace switch pop-up
    readonly property int mediaLinger: 4000       // keep showing paused media for this long
    readonly property int widgetWorkspace: 10     // SUPER+0: widgets on the desktop
}
