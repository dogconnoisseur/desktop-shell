pragma Singleton
import QtQuick
import Quickshell

// Behaviour knobs.
Singleton {
    readonly property int osdTimeout: 1500        // ms
    readonly property int notifTimeout: 5000
    readonly property int statusTimeout: 2500
    readonly property int focusTimeout: 1200      // window/workspace switch pop-up
    readonly property int shotTimeout: 4000       // screenshot preview
    readonly property int mediaLinger: 4000       // keep showing paused media for this long
    readonly property int lowBattery: 15          // percent
    readonly property bool showFocusEvents: true
    // Desktop gadgets (clock, weather, slideshow, sticky note) behind your windows
    readonly property bool gadgets: true
    readonly property string weatherLocation: ""     // "" = locate by your connection; or e.g. "Boston"
    readonly property string slideshowDir: Quickshell.env("HOME") + "/Pictures"
    readonly property int widgetWorkspace: 10     // SUPER+0: widgets on the desktop
    readonly property int hoverDelay: 300         // ms the pointer must rest on the island before it opens
}
