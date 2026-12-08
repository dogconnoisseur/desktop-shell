import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// A Settings page of rows, grouped in cards: the Island, Display & Power, Sound and Apps pages.
// Settings.rowsOf(pageId) gives the rows; each is a switch, a choice (chips, or ‹ one › when
// spec.cycle), a slider, a pick (a tick on the one in use), buttons, or plain info; any can have
// an icon (services/Settings.qml says how). Changes apply at once.
//   j/k   move        Enter or Space   flip a switch, step a choice on, press a button
//   h/l   pick a choice or a button, move a slider (h at the left: the page list)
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
        function onAppsIndexChanged() { if (page.pageId === "apps") page.reveal(page.rowItems[page.current]) }
        function onLangsIndexChanged() { if (page.pageId === "langs") page.reveal(page.rowItems[page.current]) }
        function onNetworkIndexChanged() { if (page.pageId === "network") page.reveal(page.rowItems[page.current]) }
        function onDatetimeIndexChanged() { if (page.pageId === "datetime") page.reveal(page.rowItems[page.current]) }
        function onStorageIndexChanged() { if (page.pageId === "storage") page.reveal(page.rowItems[page.current]) }
        function onInputIndexChanged() { if (page.pageId === "input") page.reveal(page.rowItems[page.current]) }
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
                                readonly property string kind: spec.kind ?? (spec.options ? (spec.cycle ? "cycle" : "choice") : "switch")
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
                                // A glyph instead of a picture (the Languages page)
                                Icon {
                                    visible: !!row.spec.glyph
                                    anchors.centerIn: rowIcon
                                    text: row.spec.glyph ?? ""
                                    size: 24
                                    color: row.spec.dim ? Theme.fgDim : Theme.accentLight
                                }
                                // The app's icon, on rows that have one
                                Image {
                                    id: rowIcon
                                    visible: !!row.spec.icon || !!row.spec.glyph
                                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                    width: visible ? 28 : 0
                                    height: 28
                                    source: row.spec.glyph ? "" : (row.spec.icon ?? "")
                                    sourceSize: Qt.size(56, 56)
                                    asynchronous: true
                                    cache: true
                                }
                                ColumnLayout {
                                    id: texts
                                    anchors { left: rowIcon.visible ? rowIcon.right : parent.left; leftMargin: rowIcon.visible ? 12 : 14; right: control.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    spacing: 2
                                    Label {
                                        text: row.spec.title
                                        color: row.spec.error ? Theme.red : Theme.fg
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
                                    width: row.kind === "meter" ? Math.min(180, row.width * 0.35) : row.kind === "entry" ? Math.min(240, row.width * 0.5) : row.kind === "choice" ? choices.width : row.kind === "slider" ? Math.min(220, row.width * 0.45)
                                         : row.kind === "info" ? info.implicitWidth : row.kind === "pick" ? 22
                                         : row.kind === "cycle" ? cycler.width : row.kind === "buttons" ? buttons.width : 40
                                    height: row.kind === "choice" ? choices.height : row.kind === "info" ? info.implicitHeight
                                          : row.kind === "cycle" || row.kind === "buttons" || row.kind === "entry" ? 30 : 22

                                    // Meter: how full (0 to 1), the percent beside it; red past 90%
                                    Item {
                                        visible: row.kind === "meter"
                                        anchors.fill: parent
                                        readonly property real v: row.kind === "meter" ? Math.max(0, Math.min(1, row.spec.value())) : 0
                                        Rectangle {
                                            anchors { left: parent.left; right: pct.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                            height: 8; radius: 4
                                            color: Qt.rgba(1, 1, 1, 0.1)
                                            Rectangle {
                                                width: Math.max(height, parent.width * parent.parent.v)
                                                height: parent.height; radius: 4
                                                color: parent.parent.v > 0.9 ? Theme.red : Theme.accent
                                            }
                                        }
                                        Label {
                                            id: pct
                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                            width: 36
                                            horizontalAlignment: Text.AlignRight
                                            text: Math.round(parent.v * 100) + "%"
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                    // Entry: a text field (a Wi-Fi password), typing into it at once;
                                    // Enter sends it, Esc gives up
                                    Rectangle {
                                        visible: row.kind === "entry"
                                        anchors.fill: parent
                                        radius: 8
                                        color: Qt.rgba(1, 1, 1, 0.06)
                                        border.width: 1
                                        border.color: field.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.1)
                                        TextInput {
                                            id: field
                                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                            verticalAlignment: TextInput.AlignVCenter
                                            enabled: row.kind === "entry"
                                            echoMode: row.spec.secret ? TextInput.Password : TextInput.Normal
                                            color: Theme.fg
                                            selectionColor: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSize
                                            clip: true
                                            // Typed into at once (a password asked for), unless it's one to click into (noFocus)
                                            Component.onCompleted: if (row.kind === "entry" && !row.spec.noFocus) { Settings.setRowIndex(page.pageId, row.at); forceActiveFocus(); Settings.typing = true }
                                            Component.onDestruction: if (activeFocus) Settings.typing = false
                                            onAccepted: { const t = text; text = ""; Settings.typing = false; row.spec.submit(t) }
                                            Keys.onEscapePressed: e => { text = ""; Settings.typing = false; row.spec.cancel(); e.accepted = true }
                                            Label {
                                                visible: !field.text
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: row.spec.noFocus ? "Click, then type" : "Type it, then Enter"
                                                color: Theme.fgDim
                                                font.pixelSize: Theme.fontSizeSmall + 1
                                            }
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: { field.forceActiveFocus(); Settings.typing = true } }
                                    }

                                    // Cycle: ‹ the one picked ›, stepping through the options
                                    Rectangle {
                                        id: cycler
                                        visible: row.kind === "cycle"
                                        readonly property var opt: row.kind === "cycle" ? (row.spec.options.find(o => o.value === row.value) ?? null) : null
                                        width: cycleRow.width + 16
                                        height: 28
                                        radius: 8
                                        color: Qt.rgba(1, 1, 1, 0.05)
                                        Row {
                                            id: cycleRow
                                            anchors.centerIn: parent
                                            spacing: 7
                                            Label { text: "‹"; color: Theme.fgDim; font.pixelSize: Theme.fontSizeLarge; anchors.verticalCenter: parent.verticalCenter
                                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Settings.stepRow(row.spec, -1, false) } }
                                            Image {
                                                visible: !!cycler.opt?.icon
                                                source: cycler.opt?.icon ?? ""
                                                sourceSize: Qt.size(36, 36)
                                                width: 18; height: 18
                                                anchors.verticalCenter: parent.verticalCenter
                                                asynchronous: true
                                            }
                                            Label {
                                                text: cycler.opt?.label ?? "None"
                                                color: cycler.opt ? Theme.fg : Theme.fgDim
                                                elide: Text.ElideRight
                                                width: Math.min(implicitWidth, row.width * 0.4)
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            Label { text: "›"; color: Theme.fgDim; font.pixelSize: Theme.fontSizeLarge; anchors.verticalCenter: parent.verticalCenter
                                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Settings.stepRow(row.spec, 1, true) } }
                                        }
                                    }
                                    // Buttons: shown on the picked row; h/l pick one, Enter presses it
                                    Row {
                                        id: buttons
                                        visible: row.kind === "buttons"
                                        spacing: 4
                                        opacity: row.picked ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: 120 } }
                                        Repeater {
                                            model: row.kind === "buttons" ? row.spec.buttons() : []
                                            Rectangle {
                                                id: btn
                                                required property var modelData
                                                required property int index
                                                readonly property bool on: row.picked && Settings.keyboardNav && Settings.rowButton === index
                                                readonly property bool armed: Settings.armed === row.spec.id + ":" + modelData.label
                                                width: btnLabel.implicitWidth + 18
                                                height: 28
                                                radius: 8
                                                color: armed ? Theme.red : on || btnMouse.containsMouse ? (modelData.danger ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.3) : Theme.accent)
                                                     : Qt.rgba(1, 1, 1, 0.07)
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                                Label {
                                                    id: btnLabel
                                                    anchors.centerIn: parent
                                                    text: btn.armed ? "Sure?" : btn.modelData.label
                                                    font.pixelSize: Theme.fontSizeSmall + 1
                                                    font.weight: btn.on || btn.armed ? Font.DemiBold : Font.Normal
                                                    color: btn.on || btn.armed || btnMouse.containsMouse ? "white" : Theme.fgDim
                                                }
                                                MouseArea {
                                                    id: btnMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Settings.pressButton(row.spec, btn.index)
                                                }
                                            }
                                        }
                                    }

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
