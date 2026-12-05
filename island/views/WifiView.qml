import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Wi-Fi picker. Keys: j/k or arrows (Ctrl+j/k too) to move, Enter to connect (or disconnect the
// connected one), x twice to forget a saved network, r to rescan, w to turn Wi-Fi on/off,
// Esc to close. A secured network you haven't used asks for its password in its row.
View {
    id: v
    readonly property int rowH: 44
    readonly property int askH: 44                 // the password field under a row (34 + 10 below)
    readonly property int visibleRows: Math.min(7, Wifi.networks.length)
    readonly property bool listShown: Wifi.enabled && Wifi.networks.length > 0
    wantW: 440
    cornerRadius: 24
    wantH: 60 + (listShown ? visibleRows * rowH + (Wifi.asking ? askH : 0) + 8 : 40) + 30

    property string confirmForget: ""
    onShownChanged: if (shown) keys.forceActiveFocus()
    Connections {
        target: Wifi
        function onAskingChanged() { if (!Wifi.asking) keys.forceActiveFocus() }
        function onSelectedChanged() { v.confirmForget = "" }
    }

    function forgetSelected() {
        const n = Wifi.networks[Wifi.selected]
        if (!n?.saved) return
        if (confirmForget === n.ssid) { Wifi.forget(); confirmForget = "" }
        else confirmForget = n.ssid
    }

    Item {
        id: keys
        focus: v.shown && !Wifi.asking
        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            const k = event.key
            if (k === Qt.Key_Escape) Wifi.close()
            else if (k === Qt.Key_J || k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && k === Qt.Key_N)) Wifi.move(1)
            else if (k === Qt.Key_K || k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && k === Qt.Key_P)) Wifi.move(-1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Wifi.activate()
            else if (k === Qt.Key_X || k === Qt.Key_Delete) v.forgetSelected()
            else if (k === Qt.Key_R) Wifi.rescan()
            else if (k === Qt.Key_W) Wifi.setEnabled(!Wifi.enabled)
            else return
            event.accepted = true
        }
    }

    // ---- header: state, rescan, on/off ----
    RowLayout {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 18; rightMargin: 18 }
        spacing: 10
        IconBox { icon: Wifi.enabled ? Theme.wifiIcon(Network.type === "wifi" ? Network.strength : 100) : Theme.icons.wifiOff }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { text: "Wi-Fi"; font.weight: Font.DemiBold }
            Label {
                Layout.fillWidth: true
                text: Wifi.connecting ? "Connecting to " + Wifi.connecting + "…"
                    : Wifi.error ? Wifi.error
                    : !Wifi.enabled ? "Off"
                    : Network.type === "wifi" ? "Connected to " + Network.name
                    : Network.type === "ethernet" ? "On Ethernet · " + Network.name
                    : "Not connected"
                color: Wifi.error && !Wifi.connecting ? Theme.red : Theme.fgDim
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
            }
        }
        // Rescan (turns while scanning)
        IconButton {
            visible: Wifi.enabled
            icon: Theme.icons.restart
            iconSize: 15
            rotation: Wifi.scanning ? 360 : 0
            RotationAnimation on rotation { running: Wifi.scanning; loops: Animation.Infinite; from: 0; to: 360; duration: 900 }
            onClicked: Wifi.rescan()
        }
        // On/off switch
        Rectangle {
            implicitWidth: 38; implicitHeight: 22; radius: 11
            color: Wifi.enabled ? Theme.accent : Qt.rgba(1, 1, 1, 0.16)
            Behavior on color { ColorAnimation { duration: 160 } }
            Rectangle {
                width: 18; height: 18; radius: 9; y: 2
                x: Wifi.enabled ? parent.width - width - 2 : 2
                color: "white"
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Wifi.setEnabled(!Wifi.enabled) }
        }
    }

    // ---- networks ----
    Label {
        visible: !v.listShown
        anchors { top: header.bottom; topMargin: 16; horizontalCenter: parent.horizontalCenter }
        text: !Wifi.enabled ? "Wi-Fi is off  ·  w to turn it on" : Wifi.scanning ? "Scanning…" : "No networks found"
        color: Theme.fgDim
    }

    ListView {
        id: list
        visible: v.listShown
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 10; leftMargin: 12; rightMargin: 12 }
        height: v.visibleRows * v.rowH + (Wifi.asking ? v.askH : 0)
        clip: true
        model: Wifi.networks
        currentIndex: Wifi.selected
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        // The selection slides to the selected network
        highlight: Rectangle {
            width: list.width
            height: list.currentItem?.height ?? v.rowH   // with its password field, when asking
            y: list.currentItem?.y ?? 0
            radius: 12
            color: Qt.rgba(1, 1, 1, 0.12)
            Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        }

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool asking: Wifi.asking === modelData.ssid
            width: list.width
            height: v.rowH + (asking ? v.askH : 0)

            MouseArea {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: v.rowH
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: Wifi.selected = row.index
                onClicked: Wifi.activate(row.index)
            }

            RowLayout {
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 12 }
                height: v.rowH
                spacing: 10
                Icon {
                    text: Theme.wifiIcon(row.modelData.signal)
                    size: 16
                    color: row.modelData.inUse ? Qt.lighter(Theme.accent, 1.35) : Theme.fg
                }
                Label {
                    Layout.fillWidth: true
                    text: row.modelData.ssid
                    font.weight: row.modelData.inUse || row.index === Wifi.selected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }
                Label {
                    text: Wifi.connecting === row.modelData.ssid ? "Connecting…"
                        : v.confirmForget === row.modelData.ssid ? "x again to forget"
                        : row.modelData.inUse ? (row.index === Wifi.selected ? "↵ disconnect" : "Connected")
                        : row.modelData.saved ? "Saved" : ""
                    color: v.confirmForget === row.modelData.ssid ? Theme.red
                         : row.modelData.inUse ? Qt.lighter(Theme.accent, 1.35) : Theme.fgDim
                    font.pixelSize: Theme.fontSizeSmall
                }
                Icon { visible: row.modelData.secure; text: Theme.icons.lock; size: 12; color: Theme.fgDim }
            }

            // Password for a new secured network
            Rectangle {
                visible: row.asking
                // Inside the selected row, lined up with its contents
                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: v.rowH - 2; leftMargin: 10; rightMargin: 10 }
                height: v.askH - 10
                radius: 9
                color: Qt.rgba(0, 0, 0, 0.3)
                border.width: 1
                border.color: Qt.alpha(Theme.accent, 0.6)
                TextInput {
                    id: pass
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 1
                    clip: true
                    focus: row.asking
                    onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                    Keys.onReturnPressed: { Wifi.submitPassword(text); text = "" }
                    Keys.onEnterPressed: { Wifi.submitPassword(text); text = "" }
                    Keys.onEscapePressed: { text = ""; Wifi.asking = "" }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: pass.text === ""
                        text: "Password  ·  ↵ to join, Esc to cancel"
                        color: Theme.fgDim
                        font.pixelSize: Theme.fontSize
                    }
                }
            }
        }
    }

    // ---- key hints ----
    Label {
        anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
        text: "↵ connect  ·  x forget  ·  r rescan  ·  w Wi-Fi " + (Wifi.enabled ? "off" : "on") + "  ·  Esc close"
        color: Qt.alpha(Theme.fgDim, 0.8)
        font.pixelSize: Theme.fontSizeSmall - 1
    }
}
