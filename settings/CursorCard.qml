import QtQuick
import qs.config
import qs.services
import qs.components

// A cursor theme in Settings: four of its cursors (the arrow, the hand, the text beam, busy) as
// scripts/cursors drew them, its name underneath. A check marks the one in use; a ring marks the
// one picked with the keyboard or the pointer, as on the theme cards.
Item {
    id: card

    property var images: []
    property string name: ""
    property bool current: false
    property bool picked: false
    signal hovered()
    signal clicked()

    implicitWidth: 156
    implicitHeight: 112

    Item {
        id: preview
        width: parent.width
        height: 80
        scale: mouse.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: Theme.motionQuick } }

        CardFill { color: Theme.surface }

        Row {
            anchors.centerIn: parent
            spacing: 6
            Repeater {
                model: card.images
                Image {
                    required property string modelData
                    width: 28; height: 28
                    source: "file://" + modelData
                    sourceSize: Qt.size(56, 56)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    cache: false   // drawn again when the theme's files change
                }
            }
        }
        // In use: a check in the corner, in the accent
        Rectangle {
            visible: card.current
            anchors { right: parent.right; bottom: parent.bottom; margins: 7 }
            width: 18; height: 18; radius: 9
            color: Theme.accent
            Icon {
                anchors.centerIn: parent
                text: Theme.icons.check
                size: Theme.iconSmall
                color: Theme.onAccent
            }
        }

        CardRing { on: card.picked }
    }

    UiLabel {
        anchors { top: preview.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
        width: Math.min(implicitWidth, card.width)
        elide: Text.ElideRight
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
