import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// A glass card on the widget workspace, with an optional title.
Rectangle {
    id: card
    property string title: ""
    default property alias content: inner.data

    radius: 22
    color: Qt.rgba(0.05, 0.05, 0.07, 0.62)

    Label {
        id: titleLabel
        visible: card.title !== ""
        anchors { top: parent.top; left: parent.left; topMargin: 16; leftMargin: 18 }
        text: card.title
        color: Qt.lighter(Theme.accent, 1.35)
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
