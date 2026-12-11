import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// Alt+Tab (services/Switcher.qml), laid out as Windows does it: a card for each window, the one
// you were last in first, with its app's icon and window title along the top and the icon large
// below; the picked card outlined as keyboard focus is everywhere. Keys, while Alt is held: Tab or l
// on, Shift+Tab or h back; Enter goes there, Esc stays where you are. Letting go of Alt goes
// there too (hypr/shell.lua watches it). A click on one goes to it.
View {
    id: v
    readonly property int cardW: 196
    readonly property int cardH: 124
    readonly property int gap: 10
    readonly property int visibleCount: Math.min(4, Switcher.windows.length)
    wantW: Math.max(320, visibleCount * (cardW + gap) - gap + 28)
    wantH: 14 + cardH + 14
    cornerRadius: 20

    onShownChanged: if (shown) keys.forceActiveFocus()

    Item {
        id: keys
        focus: v.shown
        Keys.onPressed: e => {
            const k = e.key, shift = e.modifiers & Qt.ShiftModifier
            if (k === Qt.Key_Escape) Switcher.close()
            else if (k === Qt.Key_Backtab || (k === Qt.Key_Tab && shift) || k === Qt.Key_H || k === Qt.Key_Left || k === Qt.Key_K) Switcher.move(-1)
            else if (k === Qt.Key_Tab || k === Qt.Key_L || k === Qt.Key_Right || k === Qt.Key_J) Switcher.move(1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Switcher.commit()
            else return
            e.accepted = true
        }
        // Alt let go: go there (hypr/shell.lua also watches, in case this never arrives)
        Keys.onReleased: e => { if (e.key === Qt.Key_Alt) { Switcher.commit(); e.accepted = true } }
    }

    ListView {
        id: row
        anchors { top: parent.top; topMargin: 14; horizontalCenter: parent.horizontalCenter }
        width: v.visibleCount * (v.cardW + v.gap) - v.gap
        height: v.cardH
        orientation: ListView.Horizontal
        spacing: v.gap
        interactive: false
        clip: true
        model: Switcher.windows
        currentIndex: Switcher.selected
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        Behavior on contentX { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
        // The focus: one frame that glides to the picked card (over the cards)
        highlight: Rectangle {
            z: 2
            x: row.currentItem?.x ?? 0
            width: v.cardW; height: v.cardH
            radius: 8
            color: "transparent"
            border.width: Theme.focusWidth
            border.color: Theme.focusRing   // the keyboard's focus, as everywhere else
            Behavior on x { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
        }
        delegate: Rectangle {
            id: card
            required property var modelData
            required property int index
            readonly property bool picked: index === Switcher.selected
            width: v.cardW; height: v.cardH
            radius: 8
            color: picked ? Theme.selected : Theme.surface
            Behavior on color { ColorAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }

            // Along the top: the app's icon, small, and the window's title
            RowLayout {
                id: head
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 9; leftMargin: 10; rightMargin: 10 }
                spacing: 6
                IconImage {
                    implicitSize: 16
                    visible: card.modelData.icon !== ""
                    source: card.modelData.icon
                }
                Label {
                    Layout.fillWidth: true
                    text: card.modelData.title || card.modelData.name
                    font.pixelSize: Theme.fontSmall
                    color: card.picked ? Theme.fg : Theme.fgSoft
                    elide: Text.ElideRight
                }
            }
            // The app's icon, large, in the room below
            Item {
                anchors { top: head.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 52
                    visible: card.modelData.icon !== ""
                    source: card.modelData.icon
                    scale: card.picked ? 1 : 0.88
                    opacity: card.picked ? 1 : 0.7
                    Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.easePop } }
                    Behavior on opacity { NumberAnimation { duration: Theme.motionMedium } }
                }
                Icon {
                    anchors.centerIn: parent
                    visible: card.modelData.icon === ""
                    text: Theme.icons.app
                    size: Theme.iconXLarge
                    color: Theme.icon
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Switcher.commit(card.index)
            }
        }
    }
}
