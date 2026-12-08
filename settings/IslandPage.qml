import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Settings' Island page: how the island behaves, what it pops up for, and for how long. The
// values live in config/Config.qml, saved to ~/.local/share/islet/island.json; the island
// follows every change at once.
//   j/k   move        Enter or Space   flip a switch, or step a choice on
//   h/l   pick a choice (h at the left: the page list)
Flickable {
    id: page
    contentHeight: body.implicitHeight + 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Behavior on contentY { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    property bool compact: false
    property var rowItems: ({})              // row index -> its item, to keep in view

    function reveal(item) {
        if (!item) return
        const y = item.mapToItem(body, 0, 0).y + body.y
        if (y < contentY + 10) contentY = Math.max(0, y - 50)
        else if (y + item.height > contentY + height - 10) contentY = Math.min(contentHeight - height, y + item.height - height + 30)
    }
    Connections {
        target: Settings
        function onIslandIndexChanged() { page.reveal(page.rowItems[Settings.islandIndex]) }
    }

    // The rows by group, keeping each row's place in the whole list (the keyboard's index)
    readonly property var groups: {
        const out = []
        Settings.islandRows.forEach((row, i) => {
            let g = out.find(g => g.title === row.group)
            if (!g) { g = { title: row.group, rows: [] }; out.push(g) }
            g.rows.push({ row, index: i })
        })
        return out
    }

    ColumnLayout {
        id: body
        readonly property int pad: page.compact ? 16 : 26
        x: pad; y: 16
        width: page.width - pad * 2
        spacing: 6

        Label {
            text: "Island"
            font.pixelSize: Theme.fontSizeLarge + 2
            font.weight: Font.DemiBold
        }
        Label {
            text: "What it pops up for, for how long, and how it behaves. Changes apply at once"
            color: Theme.fgDim
            font.pixelSize: Theme.fontSizeSmall + 1
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            Layout.bottomMargin: 8
        }

        Repeater {
            model: page.groups
            ColumnLayout {
                id: group
                required property var modelData
                Layout.fillWidth: true
                Layout.topMargin: 14
                spacing: 8

                Label {
                    text: group.modelData.title
                    color: Theme.accentLight
                    font.weight: Font.Bold
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: list.implicitHeight
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.06)

                    Column {
                        id: list
                        width: parent.width
                        Repeater {
                            model: group.modelData.rows
                            Item {
                                id: row
                                required property var modelData
                                required property int index           // within the group
                                readonly property var spec: modelData.row
                                readonly property int at: modelData.index
                                readonly property bool picked: !Settings.inList && Settings.islandIndex === at
                                readonly property var value: Config[spec.key]
                                width: list.width
                                height: Math.max(48, texts.implicitHeight + 22, control.height + 16)
                                Component.onCompleted: page.rowItems[at] = row

                                // Picked with the keyboard or the pointer
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 11
                                    color: row.picked ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                                    border.width: row.picked ? 2 : 0
                                    border.color: Theme.accentPalest
                                }
                                Rectangle {
                                    visible: row.index > 0
                                    anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                                    height: 1
                                    color: Qt.rgba(1, 1, 1, 0.06)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: row.spec.options ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onEntered: if (!Settings.keyboardNav) { Settings.inList = false; Settings.islandIndex = row.at }
                                    onClicked: if (!row.spec.options) Settings.stepIsland(row.spec, 1)
                                }
                                ColumnLayout {
                                    id: texts
                                    anchors { left: parent.left; leftMargin: 14; right: control.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    spacing: 2
                                    Label {
                                        text: row.spec.title
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideNone
                                        Layout.fillWidth: true
                                    }
                                    Label {
                                        visible: !!row.spec.detail
                                        text: row.spec.detail ?? ""
                                        color: Theme.fgDim
                                        font.pixelSize: Theme.fontSizeSmall + 1
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideNone
                                        Layout.fillWidth: true
                                    }
                                }

                                // A switch, or the choices side by side
                                Item {
                                    id: control
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                    width: row.spec.options ? choices.width : 40
                                    height: row.spec.options ? choices.height : 22

                                    Rectangle {
                                        visible: !row.spec.options
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: row.value === true ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Rectangle {
                                            width: 16; height: 16; radius: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: row.value === true ? parent.width - width - 3 : 3
                                            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                            color: "white"
                                        }
                                    }
                                    Row {
                                        id: choices
                                        visible: !!row.spec.options
                                        spacing: 4
                                        Repeater {
                                            model: row.spec.options ?? []
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool on: row.value === modelData.value
                                                width: optLabel.implicitWidth + 16
                                                height: 26
                                                radius: 8
                                                color: on ? Theme.accent : optMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(1, 1, 1, 0.05)
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                                Label {
                                                    id: optLabel
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    font.pixelSize: Theme.fontSizeSmall + 1
                                                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                                                    color: parent.on ? "white" : Theme.fgDim
                                                }
                                                MouseArea {
                                                    id: optMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onEntered: if (!Settings.keyboardNav) { Settings.inList = false; Settings.islandIndex = row.at }
                                                    onClicked: Config.set(row.spec.key, modelData.value)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
