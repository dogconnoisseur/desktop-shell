import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.components

// Notification history, newest first. × dismisses one; "Clear all" dismisses everything.
Card {
    id: card
    title: "Notifications"

    Label {
        anchors { top: parent.top; right: parent.right; topMargin: 15; rightMargin: 18 }
        parent: card
        visible: Notifs.count > 0
        text: "Clear all"
        color: clearMouse.containsMouse ? Theme.fg : Theme.fgDim
        font.pixelSize: Theme.fontSizeSmall + 1
        MouseArea {
            id: clearMouse
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Notifs.clearAll()
        }
    }

    Label {
        anchors.centerIn: parent
        visible: Notifs.count === 0
        text: "No notifications"
        color: Theme.fgDim
    }

    ListView {
        anchors.fill: parent
        clip: true
        spacing: 8
        model: Notifs.list.slice().reverse()
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: item
            required property Notification modelData
            width: ListView.view.width
            implicitHeight: col.implicitHeight + 20
            radius: Theme.radiusLarge
            color: Theme.surface

            ColumnLayout {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10; leftMargin: 12 }
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: item.modelData.summary
                        font.weight: Font.DemiBold
                        color: item.modelData.urgency === NotificationUrgency.Critical ? Theme.red : Theme.fg
                    }
                    Label { text: item.modelData.appName; color: Theme.fgDim; font.pixelSize: Theme.fontSizeSmall }
                    IconButton {
                        icon: Theme.icons.close
                        iconSize: 11
                        onClicked: item.modelData.dismiss()
                    }
                }
                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: item.modelData.body
                    textFormat: Text.StyledText
                    color: Theme.fgDim
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    font.pixelSize: Theme.fontSizeSmall + 1
                }
            }
        }
    }
}
