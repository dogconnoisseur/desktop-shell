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
        notification: notifView, status: statusView, launcher: launcherView
    })[view] ?? idleView

    width: pill.width
    height: pill.height

    // Clicking anywhere outside closes the launcher. The grab starts a moment after
    // opening: activating it in the same instant the island takes the keyboard clears it.
    property bool launcherGrab: false
    Connections {
        target: Launcher
        function onOpenChanged() {
            root.launcherGrab = false
            if (Launcher.open) grabDelay.restart()
        }
    }
    Timer { id: grabDelay; interval: 150; onTriggered: root.launcherGrab = Launcher.open }
    HyprlandFocusGrab {
        windows: [root.window]
        active: root.launcherGrab
        onCleared: Launcher.close()
    }

    // Clicking anywhere outside the island un-pins it.
    HyprlandFocusGrab {
        windows: [root.window]
        active: IslandState.pinned
        onCleared: IslandState.pinned = false
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        // The spring animates animW/animH; the pill never shrinks below a minimum while
        // bouncing, so it can't squash into a thin sliver on overshoot.
        property real animW: root.current.wantW
        property real animH: root.current.wantH
        width: Math.max(Theme.idleWidth * 0.85, animW)
        height: Math.max(Theme.restHeight * 0.9, animH)
        radius: root.current.cornerRadius >= 0
            ? Math.min(height / 2, root.current.cornerRadius)
            : Math.min(height / 2, Theme.islandMaxRadius)
        color: Theme.island
        clip: true

        // Hidden (instantly) while a screenshot is taken.
        opacity: Screenshot.capturing ? 0 : 1
        Behavior on animW { SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.3 } }
        Behavior on animH { SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.3 } }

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
        LauncherView { id: launcherView; shown: root.view === "launcher" }
    }
}
