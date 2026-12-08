import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// A Settings page of rows, grouped in cards: the Island page and the Display & Power page.
// Settings.rowsOf(pageId) gives the rows; each is a switch, a choice, a slider or plain info
// (services/Settings.qml says how). Changes apply at once.
//   j/k   move        Enter or Space   flip a switch, or step a choice on
//   h/l   pick a choice, move a slider (h at the left: the page list)
Flickable {
    id: page
    contentHeight: body.implicitHeight + 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Behavior on contentY { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    property bool compact: false
    property string pageId: ""
    property string title: ""
    property string description: ""
    readonly property var rows: Settings.rowsOf(pageId)
    readonly property int current: Settings.rowIndex(pageId)
    property var rowItems: ({})              // row index -> its item, to keep in view

    function reveal(item) {
        if (!item) return
        const y = item.mapToItem(body, 0, 0).y + body.y
        if (y < contentY + 10) contentY = Math.max(0, y - 50)
        else if (y + item.height > contentY + height - 10) contentY = Math.min(contentHeight - height, y + item.height - height + 30)
    }
    Connections {
        target: Settings
        function onIslandIndexChanged() { if (page.pageId === "island") page.reveal(page.rowItems[page.current]) }
        function onPowerIndexChanged() { if (page.pageId === "power") page.reveal(page.rowItems[page.current]) }
        function onSoundIndexChanged() { if (page.pageId === "sound") page.reveal(page.rowItems[page.current]) }
    }

    // The rows by group, keeping each row's place in the whole list (the keyboard's index)
    readonly property var groups: {
        const out = []
        page.rows.forEach((row, i) => {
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
            text: page.title
            font.pixelSize: Theme.fontSizeLarge + 2
            font.weight: Font.DemiBold
        }
        Label {
            text: page.description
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
                                readonly property bool picked: !Settings.inList && page.current === at
                                readonly property var value: Settings.rowGet(spec)
                                readonly property string kind: spec.kind ?? (spec.options ? "choice" : "switch")
                                readonly property bool off: !!spec.disabled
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
                                    cursorShape: (row.kind === "switch" || row.kind === "pick") && !row.off ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onEntered: if (!Settings.keyboardNav) { Settings.inList = false; Settings.setRowIndex(page.pageId, row.at) }
                                    onClicked: if (row.kind === "switch" || row.kind === "pick") Settings.stepRow(row.spec, 1)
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

                                // A switch, the choices side by side, a slider, or text
                                Item {
                                    id: control
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                    opacity: row.off ? 0.4 : 1
                                    width: row.kind === "choice" ? choices.width : row.kind === "slider" ? Math.min(220, row.width * 0.45)
                                         : row.kind === "info" ? info.implicitWidth : row.kind === "pick" ? 22 : 40
                                    height: row.kind === "choice" ? choices.height : row.kind === "info" ? info.implicitHeight : 22

                                    // Pick: a tick on the one in use
                                    Icon {
                                        visible: row.kind === "pick" && row.value === true
                                        anchors.centerIn: parent
                                        text: Theme.icons.check
                                        size: 18
                                        color: Theme.accent
                                    }
                                    // Switch
                                    Rectangle {
                                        visible: row.kind === "switch"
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
                                    // Choices
                                    Row {
                                        id: choices
                                        visible: row.kind === "choice"
                                        spacing: 4
                                        Repeater {
                                            model: row.kind === "choice" ? row.spec.options : []
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool on: row.value === modelData.value
                                                width: optLabel.implicitWidth + 16
                                                height: 26
                                                radius: 8
                                                color: on ? Theme.accent : optMouse.containsMouse && !row.off ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(1, 1, 1, 0.05)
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
                                                    cursorShape: row.off ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                    onEntered: if (!Settings.keyboardNav) { Settings.inList = false; Settings.setRowIndex(page.pageId, row.at) }
                                                    onClicked: Settings.rowSet(row.spec, modelData.value)
                                                }
                                            }
                                        }
                                    }
                                    // Slider: a track filled to the value, a knob to drag
                                    Item {
                                        visible: row.kind === "slider"
                                        anchors.fill: parent
                                        readonly property real v: row.kind === "slider" ? Math.max(0, Math.min(1, row.value)) : 0
                                        Rectangle {
                                            id: track
                                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                            height: 6; radius: 3
                                            color: Qt.rgba(1, 1, 1, 0.12)
                                            Rectangle {
                                                width: Math.max(height, parent.width * parent.parent.v)
                                                height: parent.height; radius: 3
                                                color: Theme.accent
                                            }
                                        }
                                        Rectangle {
                                            width: 16; height: 16; radius: 8
                                            color: "white"
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: (parent.width - width) * parent.v
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -6
                                            cursorShape: Qt.PointingHandCursor
                                            function at(mx) { Settings.rowSet(row.spec, Math.max(0.01, Math.min(1, (mx - 6) / track.width))) }
                                            onPressed: m => at(m.x)
                                            onPositionChanged: m => { if (pressed) at(m.x) }
                                        }
                                    }
                                    // Info
                                    Label {
                                        id: info
                                        visible: row.kind === "info"
                                        text: row.kind === "info" ? row.spec.value() : ""
                                        font.weight: Font.DemiBold
                                        horizontalAlignment: Text.AlignRight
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
