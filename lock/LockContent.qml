import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// What the lock screen shows, on every screen: your wallpaper blurred and dimmed; the island,
// locked, in its usual spot with battery and Wi-Fi; the date and time; and one dark pill with your
// picture, the password and an Enter button. Type the password and Enter; Esc clears it.
Item {
    id: root

    // Fades in when the lock comes up. Once the password is right (Lock.unlocking) it clears
    // into the desktop: the blur sharpens and the darkening lifts to your wallpaper as it is,
    // while the clock and pill drift forward and fade. Then the lock lets go.
    property bool arrived: false
    Component.onCompleted: arrived = true
    readonly property bool leaving: Lock.unlocking
    readonly property bool showing: arrived && !leaving
    // 1 locked, 0 cleared: the blur, the darkening and the vignette follow it
    property real veil: leaving ? 0 : 1
    // As long as the content's fade, so the lock lets go (Lock's letGo) the moment both finish
    Behavior on veil { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.easeBoth } }

    // ---- the wallpaper, blurred and dimmed ----
    Rectangle { anchors.fill: parent; color: Theme.island }
    Image {
        id: paper
        anchors.fill: parent
        source: (Settings.wallpaperFile || Settings.wallpaper) ? "file://" + (Settings.wallpaperFile || Settings.wallpaper) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // Full size: it ends sharp, as the desktop shows it
        sourceSize: Qt.size(Math.max(1, width), Math.max(1, height))
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: paper
        // Decoding and blurring takes a moment: ease it in rather than pop
        opacity: paper.status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionSlow; easing.type: Theme.ease } }
        blurEnabled: true
        blur: root.veil
        blurMax: 64
        saturation: 0.35 * root.veil   // the darkening dulls colour: give some back
        autoPaddingEnabled: false
    }
    // Darkened in the island's colour, not tinted grey: the wallpaper's colours stay, deeper
    Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.island, 0.65); opacity: root.veil }
    // A soft vignette, darker at the top and bottom: it frames the clock and the pill, and the
    // island sits in the darker top edge
    Rectangle {
        anchors.fill: parent
        opacity: root.veil
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Theme.island, 0.6) }
            GradientStop { position: 0.3; color: "transparent" }
            GradientStop { position: 0.65; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.alpha(Theme.island, 0.7) }
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: root.showing ? 1 : 0
        // Comes up from slightly smaller, leaves slightly larger: toward you, as if walking through
        scale: root.leaving ? 1.04 : root.arrived ? 1 : Theme.enterScale
        Behavior on opacity { NumberAnimation { duration: root.leaving ? Theme.motionMedium : Theme.motionFast } }
        Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }

        // ---- the island, locked: where it sits (left, centre or right, at the top or the
        // bottom, as SUPER+ALT+arrows put it), with battery and Wi-Fi ----
        Rectangle {
            id: island
            x: Config.position === "left" ? 12 : Config.position === "right" ? parent.width - width - 12
                : (parent.width - width) / 2
            // Slides in from its edge, and stays put when unlocking: the real island takes its place
            y: Config.bottom ? (root.arrived ? parent.height - height - Theme.islandTop - 6 : parent.height)
                : (root.arrived ? Theme.islandTop + 6 : -height)
            Behavior on y { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.easePop } }
            implicitWidth: status.implicitWidth + 32
            implicitHeight: 32
            radius: height / 2
            color: Theme.island
            border.width: 1
            border.color: Theme.hairline

            RowLayout {
                id: status
                anchors.centerIn: parent
                spacing: 14
                Icon { text: Theme.icons.lock; color: Theme.accent; size: Theme.iconSmall }
                RowLayout {
                    visible: Battery.available
                    spacing: 5
                    Icon {
                        text: Theme.batteryIcon(Battery.percent, Battery.charging)
                        color: Battery.percent <= 15 && !Battery.charging ? Theme.red : Theme.icon
                        size: Theme.iconSmall
                    }
                    Label { text: Battery.percent + "%"; color: Theme.fgSoft; font.pixelSize: Theme.fontLabel }
                }
                RowLayout {
                    spacing: 5
                    Icon {
                        text: Network.type === "wifi" ? Theme.wifiIcon(Network.strength)
                            : Network.type === "ethernet" ? Theme.icons.ethernet : Theme.icons.wifiOff
                        color: Network.connected ? Theme.icon : Theme.fgDim
                        size: Theme.iconSmall
                    }
                    Label {
                        text: Network.connected ? Network.name : "Offline"
                        color: Theme.fgSoft
                        font.pixelSize: Theme.fontLabel
                        elide: Text.ElideRight
                        Layout.maximumWidth: 180
                    }
                }
            }
        }

        // ---- the time ----
        SystemClock { id: clock; precision: SystemClock.Minutes }
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.2
            spacing: -6
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                color: Theme.fgSoft
                font.pixelSize: Theme.fontHeading
            }
            // The shell's clock style (the island's): SemiBold, AM/PM dim beside it
            Label {
                id: time
                Layout.alignment: Qt.AlignHCenter
                text: Config.clockDigits(clock.date)
                font.pixelSize: 112
                font.weight: Font.DemiBold
                // Beside the time, not in its width: the time stays centred
                Label {
                    visible: !Config.clock24
                    anchors { left: parent.right; leftMargin: 10; baseline: parent.baseline }
                    text: Qt.formatDateTime(clock.date, "AP")
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontHeading
                    font.weight: Font.DemiBold
                }
            }
        }

        // ---- you and the password, in one pill ----
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.16
            spacing: 12

            Rectangle {
                id: field
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 320
                implicitHeight: 52
                radius: height / 2
                color: Theme.island
                border.width: Theme.focusWidth
                border.color: Lock.message ? Theme.dangerLine : pass.activeFocus ? Theme.focusRing : Theme.hairline
                Behavior on border.color { ColorAnimation { duration: Theme.motionFast } }
                scale: root.showing ? 1 : 0.6
                Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.easePop } }

                transform: Translate { id: shake }
                SequentialAnimation {
                    id: shakeAnim
                    // Quick and small: a shudder, not a swing
                    NumberAnimation { target: shake; property: "x"; to: -5; duration: 40 }
                    NumberAnimation { target: shake; property: "x"; to: 5; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: -4; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: 4; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: -3; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: 2; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: -1; duration: 40 }
                    NumberAnimation { target: shake; property: "x"; to: 0; duration: 30 }
                }
                Connections {
                    target: Lock
                    function onFailed() { shakeAnim.restart(); pass.text = "" }
                }

                Avatar {
                    id: face
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    size: 36
                }

                TextInput {
                    id: pass
                    anchors { left: face.right; right: go.left; leftMargin: 12; rightMargin: 8
                              top: parent.top; bottom: parent.bottom }
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    cursorDelegate: Item {}   // the dots show where you are
                    // It takes the typing; the dots below are drawn on their own, so they can move
                    color: "transparent"
                    selectionColor: "transparent"
                    selectedTextColor: "transparent"
                    font.family: Theme.font
                    font.pixelSize: Theme.fontTitle
                    clip: true
                    focus: true
                    readOnly: Lock.checking || Lock.unlocking
                    Component.onCompleted: forceActiveFocus()
                    onTextChanged: { if (text !== "") Lock.message = ""; dots.follow(text.length) }
                    Keys.onReturnPressed: Lock.submit(text)
                    Keys.onEnterPressed: Lock.submit(text)
                    Keys.onEscapePressed: text = ""

                    // One dot a character. A new one pops in; a deleted one shrinks away and its
                    // gap closes. While the password is checked they breathe in a wave, left to
                    // right; when it's wrong the field shakes and they drop out together.
                    ListModel {
                        id: dots
                        // The dots still standing come first, any shrinking away after them
                        function follow(n) {
                            let standing = 0
                            while (standing < count && !get(standing).gone) standing++
                            for (let i = standing; i < n; i++) insert(i, { gone: false })
                            for (let i = n; i < standing; i++) setProperty(i, "gone", true)
                        }
                    }
                    // 0 to 1, over and over, while checking: the wave's phase
                    property real wave: 0
                    NumberAnimation on wave {
                        running: Lock.checking
                        from: 0; to: 1
                        duration: Theme.motionPulse * 2
                        loops: Animation.Infinite
                    }
                    Item {
                        anchors.fill: parent
                        Row {
                            id: dotRow
                            anchors.verticalCenter: parent.verticalCenter
                            // Past the field's width the row slides left: the newest dot stays in view
                            x: Math.min(0, parent.width - width)
                            Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
                            Repeater {
                                model: dots
                                Item {
                                    id: slot
                                    required property int index
                                    required property bool gone
                                    property bool arrived: false
                                    Component.onCompleted: arrived = true
                                    // Deleted before it had grown at all: nothing to shrink
                                    onGoneChanged: if (gone && dot.scale === 0) dots.remove(index)
                                    width: gone ? 0 : 14
                                    height: 14
                                    Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
                                    Rectangle {
                                        id: dot
                                        anchors.centerIn: parent
                                        width: 8; height: 8
                                        radius: 4
                                        color: Theme.fg
                                        scale: slot.arrived && !slot.gone ? 1 : 0
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: slot.gone ? Theme.motionQuick : Theme.motionFast
                                                easing.type: slot.gone ? Theme.easeIn : Theme.easePop
                                            }
                                        }
                                        opacity: Lock.checking
                                            ? 0.65 + 0.35 * Math.cos(2 * Math.PI * (pass.wave - slot.index * 0.08))
                                            : 1
                                        // Gone once it has shrunk away
                                        onScaleChanged: if (slot.gone && scale === 0) dots.remove(slot.index)
                                    }
                                }
                            }
                        }
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: pass.text === ""
                        text: Lock.checking ? "Checking…" : "Password"
                        color: Theme.fgDim
                        font.pixelSize: Theme.fontBody
                    }
                }

                // Enter, as a button: lights up once there's something to send
                Rectangle {
                    id: go
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    width: 36; height: 36
                    radius: width / 2
                    readonly property bool ready: pass.text !== "" && !Lock.checking
                    color: ready ? Theme.accent : Theme.well
                    Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                    Icon {
                        anchors.centerIn: parent
                        text: Theme.icons.enter
                        color: go.ready ? Theme.onAccent : Theme.fgDim
                        size: Theme.iconMedium
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Lock.submit(pass.text); pass.forceActiveFocus() }
                    }
                }
            }

            // Why it didn't work, else how it works
            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 360
                implicitHeight: Math.max(msg.implicitHeight, hints.implicitHeight)
                Label {
                    id: msg
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    opacity: Lock.message !== "" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                    text: Lock.message
                    color: Theme.dangerText
                    font.pixelSize: Theme.fontLabel
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
                KeyHints {
                    id: hints
                    anchors.horizontalCenter: parent.horizontalCenter
                    opacity: Lock.message === "" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                    hints: [["↵", "unlock"], ["Esc", "clear"]]
                }
            }
        }
    }
}
