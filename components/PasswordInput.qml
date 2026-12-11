import QtQuick
import qs.config

// A password typed as the lock screen takes it, for every password the shell asks for (the lock,
// polkit, Wi-Fi). One dot a character: a new one pops in, a deleted one shrinks away and its gap
// closes. While it's checked (checking) they breathe in a wave, left to right; when it's wrong,
// clear the text (they drop out together) and play the field's Shake.
TextInput {
    id: root
    property bool checking: false
    property string placeholder: "Password"
    property string checkingText: "Checking…"
    property color dotColor: Theme.fg
    property string placeholderFamily: Theme.font
    property int placeholderSize: Theme.fontBody
    // Polkit sometimes asks for something that may be seen (a user name): plain text then
    property bool reveal: false

    verticalAlignment: TextInput.AlignVCenter
    echoMode: reveal ? TextInput.Normal : TextInput.Password
    cursorDelegate: reveal ? null : empty   // the dots show where you are
    Component { id: empty; Item {} }
    // It takes the typing; the dots are drawn on their own, so they can move
    color: reveal ? dotColor : "transparent"
    selectionColor: reveal ? Theme.textSelection : "transparent"
    selectedTextColor: reveal ? Theme.fg : "transparent"
    font.family: Theme.font
    font.pixelSize: Theme.fontBody
    clip: true
    readOnly: checking
    onTextChanged: dots.follow(reveal ? 0 : text.length)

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
        running: root.checking
        from: 0; to: 1
        duration: Theme.motionPulse * 2
        loops: Animation.Infinite
    }
    Item {
        anchors.fill: parent
        clip: true
        Row {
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
                        color: root.dotColor
                        scale: slot.arrived && !slot.gone ? 1 : 0
                        Behavior on scale {
                            NumberAnimation {
                                duration: slot.gone ? Theme.motionQuick : Theme.motionFast
                                easing.type: slot.gone ? Theme.easeIn : Theme.easePop
                            }
                        }
                        opacity: root.checking
                            ? 0.65 + 0.35 * Math.cos(2 * Math.PI * (root.wave - slot.index * 0.08))
                            : 1
                        // Gone once it has shrunk away
                        onScaleChanged: if (slot.gone && scale === 0) dots.remove(slot.index)
                    }
                }
            }
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        visible: root.text === ""
        text: root.checking ? root.checkingText : root.placeholder
        color: Theme.fgDim
        font.family: root.placeholderFamily
        font.pixelSize: root.placeholderSize
        elide: Text.ElideRight
    }
}
