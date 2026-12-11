import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Settings' search results, shown in place of the page while something's typed in the header's
// search field: each setting or detail that matches, with the page it's on. Enter or a click opens it.
ListView {
    id: list
    TouchpadMomentum {}   // touchpad swipes coast on
    ScrollThumb { flick: list }
    PageIn { target: list }   // fades in when shown
    property bool compact: false
    signal opened()

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: Settings.results
    currentIndex: Settings.resultIndex
    highlightMoveDuration: 120
    topMargin: 16
    bottomMargin: 16
    leftMargin: compact ? 10 : 18
    rightMargin: compact ? 10 : 18
    spacing: 2

    header: UiLabel {
        width: list.width - list.leftMargin - list.rightMargin
        height: 34
        leftPadding: 8
        verticalAlignment: Text.AlignTop
        text: Settings.results.length ? Settings.results.length + (Settings.results.length === 1 ? " result" : " results") : ""
        color: Theme.fgDim
        font.pixelSize: Theme.fontLabel
    }

    // Nothing found
    UiLabel {
        anchors.centerIn: parent
        visible: !Settings.results.length
        text: "Nothing matches “" + Settings.query + "”"
        color: Theme.fgDim
        width: parent.width - 40
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
    }

    delegate: Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool picked: index === Settings.resultIndex
        width: list.width - list.leftMargin - list.rightMargin
        height: 50
        radius: Theme.radiusMedium
        color: picked ? Theme.selected : "transparent"
        border.width: picked ? Theme.focusWidth : 0
        border.color: Theme.focusRing

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 12
            Rectangle {
                implicitWidth: 30; implicitHeight: 30
                radius: Theme.radiusMedium
                color: Theme.fill
                Icon {
                    anchors.centerIn: parent
                    text: Theme.icons[row.modelData.icon]
                    size: Theme.iconMedium
                    color: row.picked ? Theme.accentLight : Theme.fgDim
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                UiLabel {
                    text: row.modelData.title
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }
                UiLabel {
                    visible: !!row.modelData.detail
                    text: row.modelData.detail
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontLabel
                    Layout.fillWidth: true
                }
            }
            UiLabel {
                visible: !list.compact
                text: Settings.pages.find(p => p.id === row.modelData.page)?.name ?? ""
                color: Theme.fgDim
                font.pixelSize: Theme.fontSmall
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: if (!Settings.keyboardNav) Settings.resultIndex = row.index
            onClicked: { Settings.openResult(row.index); list.opened() }
        }
    }
}
