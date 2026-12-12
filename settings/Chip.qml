import QtQuick
import qs.config
import qs.services
import qs.components

// One choice among others (a font): lighter, bold and ticked when it's in use (the tick in the
// corner when there's a note), as a segmented control's choice, not in the accent; the focus
// ring when the keyboard is on it. The text can be in a font of
// its own (a font shows itself), with a quiet note on a line under it.
Rectangle {
    id: chip

    property string text: ""
    property string note: ""
    property string family: ""
    property bool current: false
    property bool picked: false
    signal hovered()
    signal clicked()

    implicitWidth: body.implicitWidth + 24
    implicitHeight: chip.note ? 46 : 32
    radius: Theme.radiusMedium
    color: current ? Theme.surfaceHover : mouse.containsMouse ? Theme.hover : Theme.fill
    border.width: Theme.focusWidth
    border.color: picked ? Theme.focusRing : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
    Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }

    // The text, with a check before it when in use; a note goes on a line of its own under it
    Column {
        id: body
        anchors.centerIn: parent
        spacing: 1
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Icon {
                visible: chip.current && !chip.note   // with a note, the fill says it alone: room for the name
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.icons.check
                size: Theme.iconSmall
                color: Theme.fg
            }
            UiLabel {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.text
                font.family: chip.family || Theme.uiFont
                font.weight: chip.current ? Font.DemiBold : Font.Normal
                color: Theme.fg
            }
        }
        UiLabel {
            visible: chip.note !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: chip.note
            font.pixelSize: Theme.fontLabel
            color: Theme.fgDim
        }
    }
    // In use, with a note: the check in the corner, leaving the name its room
    Icon {
        visible: chip.current && chip.note !== ""
        anchors { right: parent.right; top: parent.top; margins: 6 }
        text: Theme.icons.check
        size: Theme.iconSmall
        color: Theme.fg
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
