import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// Alt+Tab and SUPER+Tab (services/Switcher.qml), laid out as Windows does it: a card for each
// window on this workspace (or each workspace), the one you were last in first. A window's card
// has its app's icon and title along the top and the icon large below; a workspace's has its
// number and the window you were last in there along the top, and a map of it below (each
// window where it sits as its app's icon, on a plain fill: no wallpaper). The
// picked card is outlined as keyboard focus is everywhere. Keys, while Alt (SUPER) is held: Tab
// or l on, Shift+Tab or h back; Enter goes there, Esc stays where you are. Letting go of the key
// goes there too (hypr/shell.lua watches it). A click on one goes to it.
View {
    id: v
    readonly property int cardW: 196
    readonly property bool spaces: Switcher.kind === "workspaces"
    // A workspace's card holds a map of it, the screen's shape, edge to edge below the head
    readonly property real mapW: cardW
    // As on the screen, where Hyprland leaves the same gap at the edges as between windows (gaps_out
    // 10, gaps_in 5 a side): each window drawn mapInset smaller all round, and the map mapInset in
    // from the card, so the edges get the same gap as between two windows, 2 × mapInset
    readonly property int mapInset: 4
    readonly property int mapPad: mapInset   // at the sides and bottom (the head is above)
    readonly property real mapH: Math.round((mapW - 2 * mapPad) * Switcher.screen.h / Switcher.screen.w) + mapPad
    readonly property int cardH: spaces ? 9 + 18 + 7 + mapH : 124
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
        // Alt (SUPER) let go: go there (hypr/shell.lua also watches, in case this never arrives)
        Keys.onReleased: e => {
            if (e.key === (v.spaces ? Qt.Key_Super_L : Qt.Key_Alt) || (v.spaces && (e.key === Qt.Key_Super_R || e.key === Qt.Key_Meta)))
                { Switcher.commit(); e.accepted = true }
        }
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

            // Along the top: the app's icon, small, and the window's title; or the workspace's
            // number, and the window you were last in there
            RowLayout {
                id: head
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 9; leftMargin: 10; rightMargin: 10 }
                spacing: 6
                IconImage {
                    implicitSize: 16
                    visible: !v.spaces && card.modelData.icon !== ""
                    source: v.spaces ? "" : card.modelData.icon
                }
                Rectangle {
                    visible: v.spaces
                    implicitWidth: Math.max(18, num.implicitWidth + 10)
                    implicitHeight: 18
                    radius: 5
                    color: card.picked ? Theme.accent : Theme.fill
                    Label {
                        id: num
                        anchors.centerIn: parent
                        text: card.modelData.workspace ?? ""
                        font.pixelSize: Theme.fontSmall
                        font.weight: Font.DemiBold
                        color: card.picked ? Theme.onAccent : Theme.fg
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: v.spaces ? (card.modelData.title || card.modelData.name || "Empty")
                                   : (card.modelData.title || card.modelData.name)
                    font.pixelSize: Theme.fontSmall
                    color: card.picked ? Theme.fg : Theme.fgSoft
                    elide: Text.ElideRight
                }
            }
            // A workspace: a little map of it, no wallpaper (plain, as a window's card is), filling
            // the card below the head: each window where it sits, as its app's icon on a card
            Rectangle {
                id: map
                visible: v.spaces
                anchors { top: head.bottom; topMargin: 7; left: parent.left; right: parent.right }
                height: v.mapH
                clip: true
                bottomLeftRadius: card.radius; bottomRightRadius: card.radius
                color: "transparent"   // the card's own colour, header and map alike
                readonly property real sx: (width - 2 * v.mapPad) / Switcher.screen.w
                readonly property real inset: v.mapInset
                Repeater {
                    model: v.spaces ? (card.modelData.apps ?? []) : []
                    Rectangle {
                        id: mini
                        required property var modelData
                        visible: modelData.size[0] > 0
                        x: v.mapPad + (modelData.at[0] - Switcher.screen.x) * map.sx + map.inset
                        y: (modelData.at[1] - Switcher.screen.y) * map.sx + map.inset
                        width: Math.max(6, modelData.size[0] * map.sx - 2 * map.inset)
                        height: Math.max(6, modelData.size[1] * map.sx - 2 * map.inset)
                        z: modelData.floating ? 1 : 0
                        radius: 3
                        color: Theme.surface   // lighter than the card, so the gaps between them read as its background
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: Math.max(8, Math.min(26, mini.height * 0.5, mini.width * 0.5))
                            visible: mini.modelData.icon !== ""
                            source: mini.modelData.icon
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: mini.modelData.icon === ""
                            text: Theme.icons.app
                            size: Math.max(8, Math.min(18, mini.height * 0.4))
                            color: Theme.icon
                        }
                    }
                }
            }
            // The app's icon, large, in the room below
            Item {
                visible: !v.spaces
                anchors { top: head.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 52
                    visible: (card.modelData.icon ?? "") !== ""
                    source: card.modelData.icon ?? ""
                    scale: card.picked ? 1 : 0.88
                    opacity: card.picked ? 1 : 0.7
                    Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.easePop } }
                    Behavior on opacity { NumberAnimation { duration: Theme.motionMedium } }
                }
                Icon {
                    anchors.centerIn: parent
                    visible: (card.modelData.icon ?? "") === ""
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
