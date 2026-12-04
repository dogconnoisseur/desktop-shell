import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config

// Widgets on the desktop layer, shown only while this monitor is on the widget
// workspace (Config.widgetWorkspace). Windows opened there cover them as usual.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    // Look the monitor up by name from modelData (not `screen`, which changes as the window maps).
    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === modelData.name) ?? null
    readonly property bool shown: (monitor?.activeWorkspace?.id ?? -1) === Config.widgetWorkspace
    visible: shown || content.opacity > 0

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "deskshell-widgets"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand   // notes take the keyboard when clicked

    // Only the widget area takes input; the rest of the desktop keeps the selection box.
    mask: Region { item: content }

    Item {
        id: content
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 14
        width: 1060
        height: 520

        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: 220 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        readonly property int gap: 14
        readonly property int colW: (width - 2 * gap) / 3

        // Left column: clock, media
        ClockWidget {
            x: 0; y: 0
            width: content.colW; height: 180
        }
        MediaWidget {
            x: 0; y: 180 + content.gap
            width: content.colW; height: content.height - y
        }
        // Middle column: calendar, notes
        CalendarWidget {
            x: content.colW + content.gap; y: 0
            width: content.colW; height: 260
        }
        NotesWidget {
            x: content.colW + content.gap; y: 260 + content.gap
            width: content.colW; height: content.height - y
        }
        // Right column: notifications, GitHub
        NotificationsWidget {
            x: 2 * (content.colW + content.gap); y: 0
            width: content.colW; height: 230
        }
        GithubWidget {
            x: 2 * (content.colW + content.gap); y: 230 + content.gap
            width: content.colW; height: content.height - y
        }
    }
}
