import QtQuick
import qs.config
import qs.services
import qs.components

// A set of code colours in Settings: its name and a dot for each of its main colours. The code
// preview above shows them properly. The one in use is filled in the accent with a check, as the
// font and size are (Chip); a ring marks the one picked with the keyboard or the pointer.
Rectangle {
    id: chip

    property var colors: ({})
    property string name: ""
    property bool current: false
    property bool picked: false
    property bool busy: false
    signal hovered()
    signal clicked()

    function c(key, fallback) { return colors?.[key] ?? fallback }

    implicitHeight: 34
    radius: Theme.radiusMedium
    color: current ? Theme.accent : mouse.containsMouse ? Theme.hover : Theme.fill
    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
    border.width: Theme.focusWidth
    border.color: picked ? Theme.focusRing : "transparent"
    Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
    scale: mouse.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motionQuick } }

    Row {
        id: dots
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: -2
        Repeater {
            model: [chip.c("codePurple", "#d79ef0"), chip.c("codeBlue", "#73a0ff"), chip.c("codeGreen", "#9cc5a1"), chip.c("codeOrange", "#f0a45a")]
            Rectangle {
                required property string modelData
                width: 8; height: 8; radius: 4
                color: modelData
                            }
        }
    }

    UiLabel {
        anchors { left: dots.right; leftMargin: 8; right: parent.right; rightMargin: check.visible ? 30 : 10; verticalCenter: parent.verticalCenter }
        text: chip.name
        elide: Text.ElideRight
        font.weight: chip.current ? Font.DemiBold : Font.Normal
        color: chip.current ? Theme.onAccent : Theme.fgSoft
    }

    Icon {
        id: check
        anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
        visible: chip.current || chip.busy
        text: Theme.icons.check
        size: Theme.iconSmall
        color: chip.current ? Theme.onAccent : Theme.accentLight
        opacity: chip.busy ? 0.5 : 1
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: if (!Settings.keyboardNav) chip.hovered()
        onClicked: chip.clicked()
    }
}
