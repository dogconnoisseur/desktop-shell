import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// The list in the Bluetooth and sound pickers: section headers, then device rows with an
// icon, a name and a status on the right. `entries` are { header } or { dev };
// `row(dev)` describes a device as { icon, iconColor, name, bold, status, statusColor }.
ListView {
    id: list
    TouchpadMomentum {}   // touchpad swipes coast on
    property var entries: []
    property var row: dev => ({})
    property int selected: 0
    property int maxRows: 7
    readonly property int rowH: 44
    readonly property int headH: 26
    signal hovered(int index)
    signal clicked(int index)

    // Tall enough for every row, up to maxRows' worth
    implicitHeight: {
        let h = 0
        for (const e of entries) h += e.header ? headH : rowH
        return Math.min(h, maxRows * rowH)
    }
    clip: true
    model: entries
    currentIndex: selected
    boundsBehavior: Flickable.StopAtBounds
    highlightFollowsCurrentItem: false
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
    // The selection slides to the selected device
    highlight: Rectangle {
        width: list.width
        height: list.rowH
        y: list.currentItem?.y ?? 0
        visible: !!list.entries[list.currentIndex]?.dev
        radius: Theme.radiusLarge
        color: Theme.selected
        Behavior on y { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
    }

    delegate: Item {
        id: item
        required property var modelData
        required property int index
        readonly property var info: modelData.dev ? list.row(modelData.dev) : ({})
        width: list.width
        height: modelData.header ? list.headH : list.rowH

        Label {
            visible: !!item.modelData.header
            anchors { left: parent.left; leftMargin: 12; bottom: parent.bottom; bottomMargin: 5 }
            text: item.modelData.header ?? ""
            color: Theme.fgDim
            font.pixelSize: Theme.fontSmall
            font.weight: Font.DemiBold
        }

        MouseArea {
            visible: !!item.modelData.dev
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: list.hovered(item.index)
            onClicked: list.clicked(item.index)
        }

        RowLayout {
            visible: !!item.modelData.dev
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 10
            Icon {
                text: item.info.icon ?? ""
                size: Theme.iconMedium
                color: item.info.iconColor ?? Theme.icon
            }
            Label {
                Layout.fillWidth: true
                text: item.info.name ?? ""
                font.weight: item.info.bold || item.index === list.selected ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }
            Label {
                text: item.info.status ?? ""
                color: item.info.statusColor ?? Theme.fgDim
                font.pixelSize: Theme.fontSmall
            }
        }
    }
}
