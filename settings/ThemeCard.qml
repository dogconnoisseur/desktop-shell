import QtQuick
import qs.config
import qs.services
import qs.components

// A theme in Settings: a tiny terminal drawn in the theme's own colours, its palette as tags in
// the title bar, its name underneath. With `code`, code colours instead: the lines and tags in
// those (over the theme in use).
// A check marks the one in use; a ring marks the one picked with the keyboard or the pointer.
Item {
    id: card

    property var colors: ({})
    property string name: ""
    property bool current: false
    property bool picked: false
    property bool busy: false
    property bool code: false
    signal hovered()
    signal clicked()

    function c(key, fallback) { return colors?.[key] ?? fallback }

    implicitWidth: 112
    implicitHeight: 112

    // The palette, shown as tags in the title bar
    readonly property var swatches: code
        ? [c("codePurple", "#d79ef0"), c("codeBlue", "#73a0ff"), c("codeGreen", "#9cc5a1"), c("codeOrange", "#f0a45a")]
        : [c("accent", "#8b6cf6"), c("accentLight", "#b49dff"), c("accentPalest", "#ded5ff"), c("grey4", "#6e6880")]

    Rectangle {
        id: preview
        width: parent.width
        height: 80
        radius: Theme.radiusLarge
        color: card.c("bg", "#26232e")
        border.width: Theme.focusWidth
        border.color: card.picked ? Theme.focusRing : Theme.hairline
        Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
        scale: mouse.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: Theme.motionQuick } }

        // Title bar, a darker shade like the terminal's tab bar, with the palette as tags
        Rectangle {
            x: 2; y: 2
            width: parent.width - 4; height: 16
            topLeftRadius: 10; topRightRadius: 10
            color: card.c("bgDarkest", "#201d27")
            Row {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: card.swatches
                    Rectangle {
                        required property string modelData
                        width: 16; height: 8; radius: 4
                        color: modelData
                    }
                }
            }
        }
        // A prompt and a few lines of "code"
        Column {
            x: 10; y: 26
            spacing: 6
            Row {
                spacing: 4
                Rectangle { width: 22; height: 5; radius: 2.5; color: card.code ? card.c("codePurple", "#d79ef0") : card.c("accentLight", "#b49dff") }
                Rectangle { width: 30; height: 5; radius: 2.5; color: card.code ? card.c("codeBlue", "#73a0ff") : card.c("grey4", "#6e6880") }
            }
            Rectangle { width: 64; height: 5; radius: 2.5; color: card.code ? card.c("codeGreen", "#9cc5a1") : card.c("text", "#c0bccc") }
            Rectangle { width: 44; height: 5; radius: 2.5; color: card.code ? card.c("codeOrange", "#f0a45a") : card.c("accentPale", "#c6a8ff") }
            Rectangle { width: 54; height: 5; radius: 2.5; color: card.code ? card.c("codeComment", "#7d7790") : card.c("grey5", "#7d7790") }
        }
        // The accent itself
        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom; margins: 9 }
            width: 20; height: 20; radius: 10
            color: card.c("accent", "#8b6cf6")
            Icon {
                anchors.centerIn: parent
                visible: card.current || card.busy
                text: Theme.icons.check
                size: Theme.iconSmall
                color: "white"
                opacity: card.busy ? 0.5 : 1
            }
        }
    }

    UiLabel {
        anchors { top: preview.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
        text: card.name
        font.weight: card.current ? Font.DemiBold : Font.Normal
        color: card.current ? Theme.fg : Theme.fgSoft
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: if (!Settings.keyboardNav) card.hovered()
        onClicked: card.clicked()
    }
}
