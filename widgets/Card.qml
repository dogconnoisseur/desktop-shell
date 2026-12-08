import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// A glass card on the widget workspace, with an optional title.
Rectangle {
    id: card
    property string title: ""
    default property alias content: inner.data

    radius: Theme.radiusPanel
    color: Theme.panel

    Label {
        id: titleLabel
        visible: card.title !== ""
        anchors { top: parent.top; left: parent.left; topMargin: 16; leftMargin: 18 }
        text: card.title
        color: Theme.accentLight
        font.weight: Font.Bold
        font.pixelSize: Theme.fontSizeSmall + 1
    }

    Item {
        id: inner
        anchors {
            top: card.title !== "" ? titleLabel.bottom : parent.top
            left: parent.left; right: parent.right; bottom: parent.bottom
            topMargin: card.title !== "" ? 10 : 18
            leftMargin: 18; rightMargin: 18; bottomMargin: 16
        }
    }
}
