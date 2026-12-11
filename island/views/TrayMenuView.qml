import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// A tray app's menu. Keys: j/k or arrows to move, Enter to pick, l or → into a submenu,
// h or ← back out of one, Esc to close.
View {
    id: v
    readonly property int rowH: 34
    readonly property int sepH: 9
    readonly property var entries: Tray.entries
    wantW: 340
    cornerRadius: 24
    wantH: 58 + Math.max(list.implicitHeight, 30) + 34

    onShownChanged: if (shown) keys.forceActiveFocus()
    // Skip separators and greyed-out entries
    function usable(i) { const e = entries[i]; return !!e && !e.isSeparator && e.enabled }
    function move(d) {
        let i = Tray.selected + d
        while (i >= 0 && i < entries.length && !usable(i)) i += d
        if (i >= 0 && i < entries.length) Tray.selected = i
    }
    // Land on the first usable entry when a menu (or submenu) fills in
    onEntriesChanged: if (!usable(Tray.selected)) { Tray.selected = -1; move(1) }

    Item {
        id: keys
        focus: v.shown
        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            const k = event.key
            const e = v.entries[Tray.selected]
            if (k === Qt.Key_Escape) { if (Tray.stack.length > 1) Tray.back(); else Tray.close() }   // out of a submenu first
            else if (k === Qt.Key_J || k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && k === Qt.Key_N)) v.move(1)
            else if (k === Qt.Key_K || k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && k === Qt.Key_P)) v.move(-1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Tray.trigger(e)
            else if ((k === Qt.Key_L || k === Qt.Key_Right) && e?.hasChildren) Tray.enter(e)
            else if ((k === Qt.Key_H || k === Qt.Key_Left || k === Qt.Key_Backspace) && Tray.stack.length > 1) Tray.back()
            else return
            event.accepted = true
        }
    }

    // ---- header: the app, and where you are in its menu ----
    RowLayout {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 18; rightMargin: 18 }
        spacing: 10
        Rectangle {
            implicitWidth: 34; implicitHeight: 34; radius: Theme.radiusMedium
            color: Theme.surface
            IconImage { anchors.centerIn: parent; implicitSize: 20; source: Tray.item?.icon ?? "" }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { Layout.fillWidth: true; text: Tray.label(Tray.item); font.weight: Font.DemiBold; elide: Text.ElideRight }
            Label {
                Layout.fillWidth: true
                // The submenus you've gone into
                text: Tray.stack.length > 1 ? Tray.stack.slice(1).map(e => e.text.replace(/&(?!&)/g, "")).join("  ›  ") : "Menu"
                color: Theme.fgDim
                font.pixelSize: Theme.fontSmall
                elide: Text.ElideRight
            }
        }
        IconButton {
            visible: Tray.stack.length > 1
            icon: Theme.icons.chevronLeft
            iconSize: Theme.iconMedium
            onClicked: Tray.back()
        }
    }

    Label {
        visible: v.entries.length === 0
        anchors { top: header.bottom; topMargin: 14; horizontalCenter: parent.horizontalCenter }
        text: "Empty menu"
        color: Theme.fgDim
    }

    ListView {
        id: list
        TouchpadMomentum {}   // touchpad swipes coast on
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 8; leftMargin: 10; rightMargin: 10 }
        implicitHeight: {
            let h = 0
            for (const e of v.entries) h += e.isSeparator ? v.sepH : v.rowH
            return Math.min(h, 11 * v.rowH)
        }
        height: implicitHeight
        clip: true
        model: v.entries
        currentIndex: Tray.selected
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        highlight: Rectangle {
            width: list.width
            height: v.rowH
            y: list.currentItem?.y ?? 0
            visible: v.usable(list.currentIndex)
            radius: Theme.radiusMedium
            color: Theme.selected
            Behavior on y { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        }

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property var e: modelData
            width: list.width
            height: e.isSeparator ? v.sepH : v.rowH

            Rectangle {
                visible: row.e.isSeparator
                anchors.centerIn: parent
                width: parent.width - 24; height: 1
                color: Theme.hairline
            }

            MouseArea {
                visible: !row.e.isSeparator
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: row.e.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onEntered: if (v.usable(row.index)) Tray.selected = row.index
                onClicked: Tray.trigger(row.e)
            }

            RowLayout {
                visible: !row.e.isSeparator
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                spacing: 10
                opacity: row.e.enabled ? 1 : 0.4
                // A tick or a dot for check and radio entries, else the entry's own icon
                Item {
                    implicitWidth: 16; implicitHeight: 16
                    Icon {
                        anchors.centerIn: parent
                        visible: row.e.buttonType !== QsMenuButtonType.None && row.e.checkState === Qt.Checked
                        text: row.e.buttonType === QsMenuButtonType.RadioButton ? "●" : Theme.icons.check
                        size: row.e.buttonType === QsMenuButtonType.RadioButton ? 8 : 14
                        color: Theme.icon
                    }
                    IconImage {
                        anchors.centerIn: parent
                        visible: row.e.buttonType === QsMenuButtonType.None && row.e.icon !== ""
                        implicitSize: 16
                        source: row.e.icon
                    }
                }
                Label {
                    Layout.fillWidth: true
                    // "&File" marks a mnemonic, "&&" is a literal &
                    text: row.e.text.replace(/&(?!&)/g, "").replace(/&&/g, "&")
                    font.weight: row.index === Tray.selected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }
                Icon {
                    visible: row.e.hasChildren
                    text: Theme.icons.chevronRight
                    size: Theme.iconSmall
                    color: Theme.icon
                }
            }
        }
    }

    // ---- key hints ----
    KeyHints {
        anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
        hints: [["↵", "pick"], ["l", "open"], Tray.stack.length > 1 ? ["h / Esc", "back"] : ["Esc", "close"]]
    }
}
