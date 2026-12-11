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
    wantH: 60 + (listShown ? visibleRows * rowH + (Wifi.asking || Wifi.trying ? askH : 0) + 8 : 40) + 30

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
            if (k === Qt.Key_Escape) { if (v.confirmForget) v.confirmForget = ""; else Wifi.close() }   // a forget waiting first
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
                font.pixelSize: Theme.fontSmall
                elide: Text.ElideRight
            }
        }
        // Rescan (turns while scanning)
        IconButton {
            visible: Wifi.enabled
            icon: Theme.icons.restart
            iconSize: Theme.iconMedium
            rotation: Wifi.scanning ? 360 : 0
            RotationAnimation on rotation { running: Wifi.scanning; loops: Animation.Infinite; from: 0; to: 360; duration: 900 }
            onClicked: Wifi.rescan()
        }
        Toggle { on: Wifi.enabled; onToggled: Wifi.setEnabled(!Wifi.enabled) }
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
        TouchpadMomentum {}   // touchpad swipes coast on
        visible: v.listShown
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 10; leftMargin: 12; rightMargin: 12 }
        height: v.visibleRows * v.rowH + (Wifi.asking || Wifi.trying ? v.askH : 0)
        clip: true
        // The networks, kept up to date in place: a new list moves, adds and drops rows rather
        // than making them all again, so nothing flickers and the selection stays put
        model: ListModel { id: nets }
        function sync() {
            const fresh = Wifi.networks
            for (let i = 0; i < fresh.length; i++) {
                const n = fresh[i]
                const row = { ssid: n.ssid, strength: n.signal, secure: n.secure, inUse: n.inUse, saved: n.saved }
                let at = -1
                for (let j = i; j < nets.count; j++) if (nets.get(j).ssid === n.ssid) { at = j; break }
                if (at < 0) { nets.insert(i, row); continue }
                if (at !== i) nets.move(at, i, 1)
                const old = nets.get(i)
                for (const k in row) if (old[k] !== row[k]) nets.setProperty(i, k, row[k])
            }
            if (nets.count > fresh.length) nets.remove(fresh.length, nets.count - fresh.length)
            // Moving rows nudges the view's own index: back to the picked one
            currentIndex = Qt.binding(() => Wifi.selected)
        }
        Component.onCompleted: sync()
        Connections { target: Wifi; function onNetworksChanged() { list.sync() } }
        currentIndex: Wifi.selected
        // Rows coming, going and changing places glide rather than jump
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.motionFast } }
        remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.motionFast } }
        move: Transition { NumberAnimation { property: "y"; duration: Theme.motionMedium; easing.type: Theme.ease } }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: Theme.motionMedium; easing.type: Theme.ease }
            NumberAnimation { property: "opacity"; to: 1; duration: Theme.motionFast }
        }
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        // The selection slides to the selected network
        highlight: Rectangle {
            width: list.width
            height: list.currentItem?.height ?? v.rowH   // with its password field, when asking
            y: list.currentItem?.y ?? 0
            radius: Theme.radiusLarge
            color: Theme.selected
            Behavior on y { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
            Behavior on height { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        }

        delegate: Item {
            id: row
            required property int index
            required property string ssid
            required property int strength
            required property bool secure
            required property bool inUse
            required property bool saved
            // Typing its password, or waiting to hear if it was right
            readonly property bool asking: Wifi.asking === ssid || Wifi.trying === ssid
            width: list.width
            height: v.rowH + (asking ? v.askH : 0)
            // Opening its password field, the row makes room smoothly (and gives it back)
            Behavior on height { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
            // A wrong password: the lock screen's shudder, on the network's row
            transform: Shake { id: rowShake }
            Connections {
                target: Wifi
                function onWrongPassword(ssid) { if (ssid === row.ssid) rowShake.play() }
            }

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
                    text: Theme.wifiIcon(row.strength)
                    size: Theme.iconMedium
                    color: Theme.icon
                }
                Label {
                    Layout.fillWidth: true
                    text: row.ssid
                    font.weight: row.inUse || row.index === Wifi.selected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }
                Label {
                    readonly property bool wrong: Wifi.error === "Wrong password for " + row.ssid
                    text: Wifi.connecting === row.ssid ? "Connecting…"
                        : wrong ? "↵ try again"
                        : v.confirmForget === row.ssid ? "x again to forget"
                        : row.inUse ? (row.index === Wifi.selected ? "↵ disconnect" : "Connected")
                        : row.saved ? "Saved" : ""
                    color: v.confirmForget === row.ssid || wrong ? Theme.red
                         : row.inUse ? Theme.accentLight : Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                }
                Icon { visible: row.secure; text: Theme.icons.lock; size: Theme.iconSmall; color: Theme.fgDim }
            }
        }
    }

    // Password for a new secured network, as the lock screen takes it. One field over the
    // list, not one in it: a refresh makes the rows again, and the list hands the keyboard to
    // its current row whenever they change. The field has to keep both what you typed and the
    // keyboard. It sits in the asking row's room, under its name, scrolling with it.
    Rectangle {
        id: field
        readonly property string ssid: Wifi.trying || Wifi.asking
        // The network it's under, kept while it closes so it shrinks away where it was
        property string held: ""
        readonly property int at: Wifi.networks.findIndex(n => n.ssid === held)
        // Pops in as the lock screen's pill arrives, and shrinks away (FieldPop)
        opacity: 0
        visible: list.visible && held !== "" && at >= 0 && opacity > 0
        FieldPop { id: pop; target: field }
        property bool isOpen: false
        onSsidChanged: {
            if (!ssid) { isOpen = false; pop.close(); return }
            held = ssid
            if (isOpen) return
            isOpen = true
            pass.text = ""; pop.open(); pass.forceActiveFocus()
        }
        onOpacityChanged: if (opacity === 0 && !ssid) held = ""
        x: list.x + 10
        width: list.width - 20
        y: list.y + at * v.rowH + v.rowH - 2 - list.contentY
        height: v.askH - 10
        radius: height / 2
        color: Theme.sunken
        border.width: Theme.focusWidth
        border.color: Wifi.error && !pass.checking && pass.text === "" ? Theme.dangerLine : Theme.focusRing
        Behavior on border.color { ColorAnimation { duration: Theme.motionFast } }
        Connections {
            target: Wifi
            // The field has closed by now (its row shakes instead): the keys go back to the list
            function onWrongPassword(ssid) { pass.text = ""; keys.forceActiveFocus() }
        }
        PasswordInput {
            id: pass
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            checking: Wifi.trying !== ""
            checkingText: "Connecting…"
            onTextChanged: if (text !== "") Wifi.error = ""
            Keys.onReturnPressed: Wifi.submitPassword(text)
            Keys.onEnterPressed: Wifi.submitPassword(text)
            Keys.onEscapePressed: { text = ""; Wifi.asking = "" }
            // Moving gives up the password and goes on through the list (letters are typed)
            Keys.onPressed: e => {
                const ctrl = e.modifiers & Qt.ControlModifier, k = e.key
                const d = k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && (k === Qt.Key_J || k === Qt.Key_N)) ? 1
                    : k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && (k === Qt.Key_K || k === Qt.Key_P)) ? -1 : 0
                if (!d || pass.checking) return
                text = ""; Wifi.asking = ""; Wifi.move(d)
                e.accepted = true
            }
            placeholder: ""
            KeyHints {
                anchors.verticalCenter: parent.verticalCenter
                visible: pass.text === "" && !pass.checking
                hints: [["Password"], ["↵", "join"], ["↑↓", "move"], ["Esc", "cancel"]]
                font.pixelSize: Theme.fontBody
            }
        }
    }

    // ---- key hints ----
    KeyHints {
        anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
        hints: [["↵", "connect"], ["x", "forget"], ["r", "rescan"], ["w", "Wi-Fi " + (Wifi.enabled ? "off" : "on")], ["Esc", "close"]]
    }
}
