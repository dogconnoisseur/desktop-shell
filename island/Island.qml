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
    // Shrunk to a dot (SUPER+I): only while resting; pop-ups (notifications, volume, …) still
    // show as usual. The dot takes no clicks, so whatever is under it can be clicked.
    readonly property bool dot: IslandState.dotted && !IslandState.expanded
        && ["idle", "media", "claude", "timer"].includes(mode)
    readonly property Item hitbox: dot ? null : pill

    readonly property string mode: IslandState.mode
    readonly property bool expanded: IslandState.expanded
    // Hovering the resting or playing pill opens the same dashboard
    // (clock, battery/Wi-Fi, media card), so `view` can differ from `mode`.
    readonly property string view: IslandState.dashboard && mode !== "approval" && mode !== "auth" ? "idle"
        : (mode === "media" || mode === "claude" || mode === "timer") && expanded ? "idle" : mode
    readonly property Item current: ({
        idle: idleView, media: mediaView, osd: osdView,
        notification: notifView, status: statusView, launcher: launcherView.item, mirror: mirrorView.item,
        recording: recordingView.item, timer: timerView.item, runerror: runErrorView.item, claude: claudeView,
        approval: approvalView.item, wifi: wifiView.item, bluetooth: btView.item, sound: soundView.item, traymenu: trayMenuView.item, auth: authView.item, schedule: scheduleView.item
    })[view] ?? idleView

    width: pill.width
    height: pill.height

    // Clicking anywhere outside closes the launcher or mirror. The grab starts a moment after
    // opening: activating it in the same instant the island takes the keyboard clears it.
    readonly property bool modal: Launcher.open || Mirror.open || Wifi.open || Bt.open || Sound.open || Tray.open || Shifts.open || IslandState.keyboard
    property bool modalGrab: false
    onModalChanged: {
        modalGrab = false
        if (modal) grabDelay.restart()
    }
    Timer { id: grabDelay; interval: 150; onTriggered: root.modalGrab = root.modal }
    HyprlandFocusGrab {
        windows: [root.window]
        active: root.modalGrab
        onCleared: { Launcher.close(); Mirror.close(); Wifi.close(); Bt.close(); Sound.close(); Tray.close(); Shifts.close(); IslandState.dashboard = false; IslandState.errorFocus = false }
    }

    // Privacy dots in a small capsule just right of the pill: violet = microphone, orchid = camera.
    Rectangle {
        id: privacy
        readonly property bool any: Privacy.mic || Privacy.camera
        x: pill.x + pill.width + 6
        y: (Theme.restHeight - height) / 2
        width: dots.width + 12
        height: 17
        radius: height / 2
        color: Theme.island
        opacity: any && !Screenshot.capturing ? 1 : 0
        scale: any ? 1 : 0.6
        Behavior on opacity { NumberAnimation { duration: 250 } }
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
        Behavior on width { NumberAnimation { duration: 200 } }

        Row {
            id: dots
            anchors.centerIn: parent
            spacing: 4
            Repeater {
                model: [
                    { on: Privacy.mic, color: Theme.micColor },
                    { on: Privacy.camera, color: Theme.cameraColor }
                ]
                Rectangle {
                    required property var modelData
                    visible: modelData.on
                    width: 7
                    height: 7
                    radius: 3.5
                    color: modelData.color
                }
            }
        }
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
        property real animW: root.dot ? dotW : root.current.wantW
        property real animH: root.dot ? dotH : root.current.wantH
        // As a dot (SUPER+I) the pill springs down to a thin glass bar at the top edge
        readonly property real dotW: 72
        readonly property real dotH: 6
        property real minW: root.dot ? dotW : Theme.idleWidth * 0.85
        property real minH: root.dot ? dotH : Theme.restHeight * 0.9
        Behavior on minW { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
        Behavior on minH { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
        width: Math.max(minW, animW)
        height: Math.max(minH, animH)
        y: root.dot ? 1 : 0
        Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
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
            property bool blocked: false     // after collapse(), until the pointer moves in or out
            onHoveredChanged: {
                blocked = false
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
                if (hover.hovered && !hover.counted && !hover.blocked) {
                    hover.counted = true
                    IslandState.hoverCount += 1
                }
            }
        }
        Connections {
            target: IslandState
            function onCollapsed() {
                hoverDelay.stop()
                hover.blocked = true
                if (hover.counted) { hover.counted = false; IslandState.hoverCount -= 1 }
            }
        }
        // Clicking the closed pill opens it and keeps it open (pinned) until you click again or
        // click elsewhere. Clicks while hover already opened it (play, the Claude card, …)
        // don't pin, so moving away still closes it.
        TapHandler {
            onTapped: {
                if (IslandState.pinned) IslandState.pinned = false
                else if (!IslandState.hovered) IslandState.pinned = true
            }
        }

        // The views fade out while the pill shrinks to a dot
        Item {
            anchors.fill: parent
            opacity: root.dot ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 150 } }

            IdleView { id: idleView; shown: root.view === "idle"; expanded: root.expanded }
            MediaView { id: mediaView; shown: root.view === "media"; expanded: root.expanded; restWidth: idleView.restWidth }
            OsdView { id: osdView; shown: root.view === "osd"; expanded: root.expanded }
            NotificationView { id: notifView; shown: root.view === "notification"; expanded: root.expanded }
            StatusView { id: statusView; shown: root.view === "status"; expanded: root.expanded }
            // Rarely up: built only while shown
            LazyView { id: launcherView; shown: root.view === "launcher"; sourceComponent: Component { LauncherView {} } }
            LazyView { id: mirrorView; shown: root.view === "mirror"; sourceComponent: Component { MirrorView {} } }
            LazyView { id: recordingView; shown: root.view === "recording"; sourceComponent: Component { RecordingView { restWidth: idleView.restWidth } } }
            LazyView { id: runErrorView; shown: root.view === "runerror"; sourceComponent: Component { RunErrorView {} } }
            LazyView { id: timerView; shown: root.view === "timer"; sourceComponent: Component { TimerView { restWidth: idleView.restWidth } } }
            LazyView { id: wifiView; shown: root.view === "wifi"; sourceComponent: Component { WifiView {} } }
            LazyView { id: btView; shown: root.view === "bluetooth"; sourceComponent: Component { BluetoothView {} } }
            LazyView { id: soundView; shown: root.view === "sound"; sourceComponent: Component { SoundView {} } }
            LazyView { id: trayMenuView; shown: root.view === "traymenu"; sourceComponent: Component { TrayMenuView {} } }
            LazyView { id: scheduleView; shown: root.view === "schedule"; sourceComponent: Component { ScheduleView {} } }
            LazyView { id: authView; shown: root.view === "auth"; sourceComponent: Component { AuthView {} } }
            LazyView { id: approvalView; shown: root.view === "approval"; sourceComponent: Component { ApprovalView {} } }
            ClaudeView { id: claudeView; shown: root.view === "claude"; restWidth: idleView.restWidth }
        }
    }
}
