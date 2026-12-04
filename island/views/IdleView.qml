import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

View {
    id: v
    // Hover: clock, plus media controls whenever a player has a track (even paused).
    readonly property bool hasMedia: Media.player !== null && Media.title !== ""
    // Resting width (date + time). The playing pill is this plus Theme.mediaExtraWidth.
    readonly property real restWidth: Math.max(Theme.idleWidth, restRow.implicitWidth + 32)
    readonly property bool hasClaude: Claude.state !== ""
    readonly property real expandedWidth: hasMedia || hasClaude ? 360 : 300
    wantW: expanded ? expandedWidth : restWidth
    wantH: expanded ? hoverCol.implicitHeight + 26 : Theme.restHeight

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ---- resting: date and time ----
    Row {
        id: restRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: (Theme.restHeight - height) / 2   // stays in the top strip while the pill grows
        spacing: 5
        opacity: v.expanded ? 0 : 1
        // Fade out at once when opening; when closing, wait for the big clock to fade first.
        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: restRow.opacity < 0.5 ? 140 : 0 }
                NumberAnimation { duration: Theme.fadeMs }
            }
        }

        Label {
            text: Qt.formatDateTime(clock.date, "ddd d MMM")
            color: Qt.rgba(1, 1, 1, 0.8)
        }
        Label {
            text: Qt.formatDateTime(clock.date, "h:mm AP")
            font.weight: Font.DemiBold
        }
    }

    ColumnLayout {
        id: hoverCol
        anchors.top: parent.top
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        width: v.expandedWidth - 32       // fixed: gets clipped while shrinking, never squeezed
        spacing: 2
        opacity: v.expanded ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fadeMs } }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "h:mm AP")
            font.pixelSize: 30
            font.weight: Font.DemiBold
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            color: Theme.fgDim
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
        }

        // Notification count (click to clear) and a shortcuts button.
        Row {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 6
            spacing: 6

        Rectangle {
            visible: Notifs.count > 0
            implicitWidth: notifRow.implicitWidth + 20
            implicitHeight: 24
            radius: 12
            color: notifMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Theme.surface
            Behavior on color { ColorAnimation { duration: 120 } }

            Row {
                id: notifRow
                anchors.centerIn: parent
                spacing: 6
                Icon { size: 12; text: Theme.icons.bell }
                Label {
                    text: notifMouse.containsMouse
                        ? "Clear all"
                        : `${Notifs.count} notification${Notifs.count > 1 ? "s" : ""}`
                    font.pixelSize: Theme.fontSizeSmall + 1
                }
            }
            MouseArea {
                id: notifMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.clearAll()
            }
        }

        Rectangle {
            implicitWidth: kbRow.implicitWidth + 20
            implicitHeight: 24
            radius: 12
            color: kbMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Theme.surface
            Behavior on color { ColorAnimation { duration: 120 } }
            Row {
                id: kbRow
                anchors.centerIn: parent
                spacing: 6
                Icon { size: 12; text: Theme.icons.keyboard }
                Label { text: "Shortcuts"; font.pixelSize: Theme.fontSizeSmall + 1 }
            }
            MouseArea {
                id: kbMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Shortcuts.open = true
            }
        }
        }

        // ---- battery + wifi tiles ----
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 12
            spacing: 8

            Tile {
                visible: Battery.available
                icon: Theme.batteryIcon(Battery.percent, Battery.charging)
                iconColor: Battery.charging ? Theme.green
                         : Battery.percent <= Config.lowBattery ? Theme.red : Theme.fg
                title: Battery.percent + "%"
                subtitle: Battery.charging ? "Charging" : Battery.full ? "Full" : "On battery"
                progress: Battery.percent / 100
                progressColor: iconColor
            }
            Tile {
                icon: Network.type === "ethernet" ? Theme.icons.ethernet
                    : Network.type === "wifi" ? Theme.wifiIcon(Network.strength)
                    : Theme.icons.wifiOff
                iconColor: Network.connected ? Theme.accent : Theme.fgDim
                title: Network.connected ? Network.name : "Offline"
                subtitle: Network.type === "wifi" ? `Wi-Fi · ${Network.strength}%`
                        : Network.type === "ethernet" ? "Ethernet" : "No connection"
                progress: Network.type === "wifi" ? Network.strength / 100 : -1
                progressColor: Theme.accent
            }
        }

        // ---- media row ----
        Rectangle {
            visible: v.hasMedia
            Layout.fillWidth: true
            Layout.topMargin: 8
            implicitHeight: mediaCol.implicitHeight + 16
            radius: 14
            color: Theme.surface

            ColumnLayout {
                id: mediaCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

            RowLayout {
                id: mediaRow
                Layout.fillWidth: true
                spacing: 10

                ClippingRectangle {
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: 8
                    color: Theme.surface
                    Image {
                        id: idleArt
                        anchors.fill: parent
                        source: Media.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 96
                        sourceSize.height: 96
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: idleArt.status !== Image.Ready
                        text: Theme.icons.music
                        color: Theme.fgDim
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label { Layout.fillWidth: true; text: Media.title; font.weight: Font.DemiBold }
                    Label {
                        Layout.fillWidth: true
                        text: Media.artist || (Media.player?.identity ?? "")
                        color: Theme.fgDim
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }
                IconButton { icon: Theme.icons.prev; iconSize: 16; onClicked: Media.previous() }
                IconButton { icon: Media.playing ? Theme.icons.pause : Theme.icons.play; iconSize: 20; onClicked: Media.toggle() }
                IconButton { icon: Theme.icons.next; iconSize: 16; onClicked: Media.next() }
            }

            // Seek bar
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                visible: Media.length > 0
                spacing: 8
                Label { text: v.fmt(Media.position); color: Theme.fgDim; font.pixelSize: Theme.fontSizeSmall }
                Track {
                    Layout.fillWidth: true
                    implicitHeight: 4
                    value: Media.length > 0 ? Media.position / Media.length : 0
                    interactive: Media.player?.canSeek ?? false
                    onMoved: val => Media.seek(val)
                }
                Label { text: v.fmt(Media.length); color: Theme.fgDim; font.pixelSize: Theme.fontSizeSmall }
            }
            }
        }

        // ---- Claude Code: what it's doing, recent steps; click to jump to its terminal ----
        Rectangle {
            visible: v.hasClaude
            Layout.fillWidth: true
            Layout.topMargin: 8
            implicitHeight: claudeCol.implicitHeight + 18
            radius: 14
            color: claudeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Theme.surface

            ColumnLayout {
                id: claudeCol
                anchors.fill: parent
                anchors.margins: 9
                anchors.leftMargin: 12
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    // Fixed box: the spinner's characters come from fonts of different heights,
                    // and must not resize the card as they change.
                    Item {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        Layout.alignment: Qt.AlignVCenter
                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 1
                            text: Claude.spark
                            color: Qt.lighter(Theme.accent, 1.45)
                            font.pixelSize: 16
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label {
                            Layout.fillWidth: true
                            text: Claude.label
                            color: Claude.state === "waiting" ? Qt.lighter(Theme.accent, 1.45) : Theme.fg
                            font.weight: Font.DemiBold
                        }
                        Label {
                            Layout.fillWidth: true
                            text: "Claude Code  ·  " + (Claude.project || "session") + "  ·  " + Claude.fmt(Claude.elapsed)
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                    Icon {
                        text: Theme.icons.open
                        size: 16
                        color: claudeMouse.containsMouse ? Theme.fg : Theme.fgDim
                    }
                }
                Repeater {
                    model: Claude.recent
                    Label {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: 26
                        text: (modelData.startsWith("Failed") ? "✕  " : "✓  ") + modelData
                        color: modelData.startsWith("Failed") ? Theme.red : Theme.fgDim
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }
            }
            MouseArea {
                id: claudeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Claude.jump()
            }
        }
    }

    function fmt(s) {
        s = Math.max(0, Math.floor(s))
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = String(s % 60).padStart(2, "0")
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${sec}` : `${m}:${sec}`
    }
}
