import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.island.views

// The black pill. Morphs its size to whichever view is current.
Item {
    id: root
    required property var window
    readonly property Item hitbox: pill

    readonly property string mode: IslandState.mode
    readonly property bool expanded: IslandState.expanded
    // Hovering the resting or playing pill opens the same dashboard
    // (clock, battery/Wi-Fi, media card), so `view` can differ from `mode`.
    readonly property string view: mode === "media" && expanded ? "idle" : mode
    readonly property Item current: ({
        idle: idleView, media: mediaView, osd: osdView,
        notification: notifView, status: statusView
    })[view] ?? idleView

    width: pill.width
    height: pill.height

    // Clicking anywhere outside the island un-pins it.
    HyprlandFocusGrab {
        windows: [root.window]
        active: IslandState.pinned
        onCleared: IslandState.pinned = false
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.current.wantW
        height: root.current.wantH
        radius: Math.min(height / 2, Theme.islandMaxRadius)
        color: Theme.island
        clip: true

        // Hidden (instantly) while a screenshot is taken.
        opacity: Screenshot.capturing ? 0 : 1
        Behavior on width { SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.3 } }
        Behavior on height { SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.3 } }

        // Only count as hovered after the pointer rests on the pill for a moment,
        // so passing over it on the way to a window's tab bar doesn't open it.
        HoverHandler {
            id: hover
            property bool counted: false
            onHoveredChanged: {
                if (hovered) {
                    hoverDelay.restart()
                } else {
                    hoverDelay.stop()
                    if (counted) {
                        counted = false
                        IslandState.hoverCount -= 1
                    }
                }
            }
        }
        Timer {
            id: hoverDelay
            interval: Config.hoverDelay
            onTriggered: {
                if (hover.hovered && !hover.counted) {
                    hover.counted = true
                    IslandState.hoverCount += 1
                }
            }
        }
        TapHandler {
            onTapped: IslandState.pinned = !IslandState.pinned
        }

        IdleView { id: idleView; shown: root.view === "idle"; expanded: root.expanded }
        MediaView { id: mediaView; shown: root.view === "media"; expanded: root.expanded; restWidth: idleView.restWidth }
        OsdView { id: osdView; shown: root.view === "osd"; expanded: root.expanded }
        NotificationView { id: notifView; shown: root.view === "notification"; expanded: root.expanded }
        StatusView { id: statusView; shown: root.view === "status"; expanded: root.expanded }
    }
}
