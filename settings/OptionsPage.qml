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
    TouchpadMomentum { id: touchpad }   // touchpad swipes coast on
    ScrollThumb { flick: page }
    PageIn { target: page }   // fades in when shown
    contentHeight: body.implicitHeight + 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    // Keys glide the page; a touchpad moves it itself (an animation there would lag and stop its coasting)
    Behavior on contentY { enabled: !touchpad.active; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }

    property bool compact: false
    property string pageId: ""
    property string title: ""
    property string description: ""
    readonly property var rows: Settings.rowsOf(pageId)
    readonly property int current: Settings.rowIndex(pageId)
    property var rowItems: ({})              // row index -> its item, to keep in view

    // The picked row's ring: one for the page, sliding from row to row (easier to follow with
    // j/k). Placed by hand from the row's position: on a resize it jumps, so it never lags.
    function placeRing(glide) {
        const r = rowItems[current]
        ring.shown = !!r && !Settings.inList && r.visible
        if (!r) return
        const p = r.mapToItem(contentItem, 3, 3)
        ring.glide = glide
        ring.x = p.x; ring.y = p.y; ring.width = r.width - 6; ring.height = r.height - 6
        ring.glide = false
    }
    onCurrentChanged: placeRing(visible)
    onVisibleChanged: if (visible) Qt.callLater(placeRing, false)
    onWidthChanged: Qt.callLater(placeRing, false)
    onContentHeightChanged: Qt.callLater(placeRing, false)
    Rectangle {
        id: ring
        parent: page.contentItem
        z: 5
        property bool shown: false
        property bool glide: false
        opacity: shown ? 1 : 0
        visible: opacity > 0
        radius: Theme.radiusLarge - 3
        color: Qt.rgba(1, 1, 1, 0.05)
        border.width: Theme.focusWidth
        border.color: Theme.focusRing
        Behavior on opacity { NumberAnimation { duration: Theme.motionQuick } }
        Behavior on x { enabled: ring.glide; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        Behavior on y { enabled: ring.glide; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        Behavior on width { enabled: ring.glide; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        Behavior on height { enabled: ring.glide; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
    }
    Connections {
        target: Settings
        function onInListChanged() { page.placeRing(false) }
    }

    function reveal(item) {
        if (!item) return
        // The first and last rows show the page's very top (its title) and bottom
        if (page.current === 0) { contentY = 0; return }
        if (page.current === page.rows.length - 1) { contentY = Math.max(0, contentHeight - height); return }
        const y = item.mapToItem(body, 0, 0).y + body.y
        if (y < contentY + 10) contentY = Math.max(0, y - 50)
        else if (y + item.height > contentY + height - 10) contentY = Math.min(contentHeight - height, y + item.height - height + 30)
    }
    Connections {
        target: Settings
        function onPageEdge(dy) { if (page.visible) page.contentY = dy < 0 ? 0 : Math.max(0, page.contentHeight - page.height) }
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

        UiLabel {
            text: page.title
            font.pixelSize: Theme.fontHeading
            font.weight: Font.DemiBold
            Layout.bottomMargin: page.description ? 0 : 14
        }
        UiLabel {
            visible: page.description !== ""
            text: page.description
            color: Theme.fgDim
            font.pixelSize: Theme.fontLabel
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

                UiLabel {
                    text: group.modelData.title
                    color: Theme.accentLight
                    font.weight: Font.Bold
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: list.implicitHeight
                    radius: Theme.radiusLarge
                    color: Theme.well
                    border.width: 1
                    border.color: Theme.hairline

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
                                height: kind === "picker" ? texts.implicitHeight + 30 + picker.height
                                      : Math.max(48, texts.implicitHeight + 22, control.height + 16)
                                Component.onCompleted: {
                                    page.rowItems[at] = row
                                    // Back from its password field: the controls pop in, and a wrong password shakes it
                                    if (spec.back?.()) controlPop.open()
                                    if (spec.shake?.()) rowShake.play()
                                }
                                transform: Shake { id: rowShake }
                                // Picked with the keyboard or the pointer: the page's ring slides here
                                // (placeRing); a row growing (a picker opening) moves it along
                                onHeightChanged: if (picked) Qt.callLater(page.placeRing, false)
                                Rectangle {
                                    visible: row.index > 0
                                    anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                                    height: 1
                                    color: Theme.hairline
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
                                    size: Theme.iconXLarge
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
                                // Picker: a search box, and up to 8 of the items that match it (a time zone).
                                // Its typing stays in here, so the rows aren't rebuilt as you type
                                Column {
                                    id: picker
                                    visible: row.kind === "picker"
                                    anchors { left: parent.left; right: parent.right; top: texts.bottom; leftMargin: 14; rightMargin: 14; topMargin: 10 }
                                    height: visible ? implicitHeight : 0
                                    spacing: 4
                                    property int hi: 0
                                    readonly property var matches: {
                                        if (row.kind !== "picker") return []
                                        const q = pickField.text.trim().toLowerCase().replace(/\s+/g, "_")
                                        const all = row.spec.items ?? []
                                        const hits = q ? all.filter(z => z.toLowerCase().includes(q)) : all
                                        // Cities whose name starts with it first
                                        return hits.sort((a, b) => (b.toLowerCase().split("/").pop().startsWith(q)) - (a.toLowerCase().split("/").pop().startsWith(q))).slice(0, 8)
                                    }
                                    onMatchesChanged: hi = 0
                                    Rectangle {
                                        width: parent.width
                                        height: 32
                                        radius: Theme.radiusMedium
                                        color: Theme.fill
                                        border.width: pickField.activeFocus ? Theme.focusWidth : 1
                                        border.color: pickField.activeFocus ? Theme.focusRing : Theme.hairline
                                        TextInput {
                                            id: pickField
                                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                            verticalAlignment: TextInput.AlignVCenter
                                            enabled: row.kind === "picker"
                                            color: Theme.fg
                                            selectionColor: Theme.accent
                                            font.family: Theme.uiFont
                                            font.pixelSize: Theme.fontBody + Theme.uiFontBump
                                            clip: true
                                            Component.onCompleted: if (row.kind === "picker") { Settings.setRowIndex(page.pageId, row.at); forceActiveFocus(); Settings.typing = true }
                                            Component.onDestruction: if (activeFocus) Settings.typing = false
                                            onAccepted: { const z = picker.matches[picker.hi]; if (z) { Settings.typing = false; row.spec.pick(z) } }
                                            Keys.onEscapePressed: e => { Settings.typing = false; row.spec.cancel(); e.accepted = true }
                                            Keys.onDownPressed: picker.hi = Math.min(picker.matches.length - 1, picker.hi + 1)
                                            Keys.onUpPressed: picker.hi = Math.max(0, picker.hi - 1)
                                            Keys.onTabPressed: picker.hi = (picker.hi + 1) % Math.max(1, picker.matches.length)
                                            UiLabel {
                                                visible: !pickField.text
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: row.spec.placeholder ?? ""
                                                color: Theme.fgDim
                                                font.pixelSize: Theme.fontLabel
                                            }
                                        }
                                    }
                                    Repeater {
                                        model: picker.matches
                                        Rectangle {
                                            required property string modelData
                                            required property int index
                                            readonly property bool on: picker.hi === index
                                            width: picker.width
                                            height: 30
                                            radius: Theme.radiusMedium
                                            color: on ? Theme.selected : zoneMouse.containsMouse ? Theme.hover : "transparent"
                                            UiLabel {
                                                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                                text: modelData.split("/").pop().replace(/_/g, " ")
                                                font.weight: parent.on ? Font.DemiBold : Font.Normal
                                            }
                                            UiLabel {
                                                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                                text: modelData.includes("/") ? modelData.split("/").slice(0, -1).join(" / ").replace(/_/g, " ") : ""
                                                color: Theme.fgDim
                                                font.pixelSize: Theme.fontLabel
                                            }
                                            MouseArea {
                                                id: zoneMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: picker.hi = index
                                                onClicked: { Settings.typing = false; row.spec.pick(modelData) }
                                            }
                                        }
                                    }
                                    UiLabel {
                                        visible: row.kind === "picker" && !picker.matches.length
                                        text: (row.spec.items ?? []).length ? "No match" : "Loading…"
                                        color: Theme.fgDim
                                        leftPadding: 10
                                    }
                                    UiLabel {
                                        visible: row.kind === "picker"
                                        text: "↑/↓ pick   Enter use it   Esc cancel"
                                        color: Theme.fgDim
                                        font.pixelSize: Theme.fontSmall
                                        leftPadding: 10
                                        topPadding: 2
                                        bottomPadding: 4
                                    }
                                }
                                ColumnLayout {
                                    id: texts
                                    anchors { left: rowIcon.visible ? rowIcon.right : parent.left; leftMargin: rowIcon.visible ? 12 : 14; right: control.left; rightMargin: 12 }
                                    anchors.verticalCenter: row.kind === "picker" ? undefined : parent.verticalCenter
                                    anchors.top: row.kind === "picker" ? parent.top : undefined
                                    anchors.topMargin: 12
                                    spacing: 2
                                    UiLabel {
                                        text: row.spec.title
                                        color: row.spec.error ? Theme.red : Theme.fg
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideNone
                                        Layout.fillWidth: true
                                    }
                                    UiLabel {
                                        visible: !!row.spec.detail
                                        text: row.spec.detail ?? ""
                                        color: row.spec.detailError ? Theme.red : Theme.fgDim
                                        font.pixelSize: Theme.fontLabel
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideNone
                                        Layout.fillWidth: true
                                    }
                                }

                                // A switch, the choices side by side, a slider, or text
                                Item {
                                    id: control
                                    FieldPop { id: controlPop; target: control }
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
                                            color: Theme.track
                                            Rectangle {
                                                width: Math.max(height, parent.width * parent.parent.v)
                                                height: parent.height; radius: 4
                                                color: parent.parent.v > 0.9 ? Theme.red : Theme.accent
                                            }
                                        }
                                        UiLabel {
                                            mono: true
                                            id: pct
                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                            width: 36
                                            horizontalAlignment: Text.AlignRight
                                            text: Math.round(parent.v * 100) + "%"
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                    // Entry: a text field, typing into it at once; Enter sends it, Esc gives up.
                                    // A secret one (a Wi-Fi password) is typed as the lock screen takes it:
                                    // a pill of dots that breathe while it's tried.
                                    Rectangle {
                                        id: entry
                                        visible: row.kind === "entry"
                                        readonly property bool secret: !!row.spec.secret
                                        readonly property Item input: secret ? secretField : field
                                        anchors.fill: parent
                                        radius: secret ? height / 2 : Theme.radiusMedium
                                        color: Theme.fill
                                        border.width: input.activeFocus || secretField.checking ? Theme.focusWidth : 1
                                        border.color: input.activeFocus || secretField.checking ? Theme.focusRing : Theme.hairline
                                        Behavior on border.color { ColorAnimation { duration: Theme.motionFast } }
                                        // Typed into at once (a password asked for), unless it's one to click into (noFocus).
                                        // A password field pops in when it opens and shrinks away when it closes
                                        // (as the island's); made again while open, it just stays
                                        FieldPop { id: entryPop; target: entry }
                                        Component.onCompleted: {
                                            if (row.kind !== "entry") return
                                            if (row.spec.closing) { entryPop.snap(); entryPop.close(); return }
                                            if (!row.spec.noFocus) { Settings.setRowIndex(page.pageId, row.at); input.forceActiveFocus(); Settings.typing = true }
                                            if (row.spec.enter?.()) entryPop.open()
                                        }
                                        function send(t) { Settings.typing = false; row.spec.submit(t) }
                                        function giveUp() { Settings.typing = false; row.spec.cancel() }
                                        TextInput {
                                            id: field
                                            visible: !entry.secret
                                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                            verticalAlignment: TextInput.AlignVCenter
                                            enabled: row.kind === "entry" && !entry.secret
                                            color: Theme.fg
                                            selectionColor: Theme.accent
                                            font.family: Theme.uiFont
                                            font.pixelSize: Theme.fontBody + Theme.uiFontBump
                                            clip: true
                                            Component.onDestruction: if (activeFocus) Settings.typing = false
                                            onAccepted: { const t = text; text = ""; entry.send(t) }
                                            Keys.onEscapePressed: e => { text = ""; entry.giveUp(); e.accepted = true }
                                            UiLabel {
                                                visible: !field.text
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: row.spec.noFocus ? "Click, then type" : "Type it, then Enter"
                                                color: Theme.fgDim
                                                font.pixelSize: Theme.fontLabel
                                            }
                                        }
                                        PasswordInput {
                                            id: secretField
                                            visible: entry.secret
                                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                            enabled: row.kind === "entry" && entry.secret && !row.spec.closing
                                            checking: row.spec.checking?.() ?? false
                                            checkingText: "Connecting…"
                                            placeholder: row.spec.noFocus ? "Click, then type" : "Type it, then Enter"
                                            placeholderFamily: Theme.uiFont
                                            placeholderSize: Theme.fontLabel + Theme.uiFontBump
                                            Component.onDestruction: if (activeFocus) Settings.typing = false
                                            // The dots stay, breathing, while it's tried
                                            onAccepted: entry.send(text)
                                            Keys.onEscapePressed: e => { text = ""; entry.giveUp(); e.accepted = true }
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: { entry.input.forceActiveFocus(); Settings.typing = true } }
                                    }

                                    // Cycle: ‹ the one picked ›, stepping through the options
                                    Rectangle {
                                        id: cycler
                                        visible: row.kind === "cycle"
                                        readonly property var opt: row.kind === "cycle" ? (row.spec.options.find(o => o.value === row.value) ?? null) : null
                                        width: cycleRow.width + 16
                                        height: 28
                                        radius: Theme.radiusMedium
                                        color: Theme.fill
                                        Row {
                                            id: cycleRow
                                            anchors.centerIn: parent
                                            spacing: 7
                                            UiLabel { text: "‹"; color: Theme.fgDim; font.pixelSize: Theme.fontTitle; anchors.verticalCenter: parent.verticalCenter
                                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Settings.stepRow(row.spec, -1, false) } }
                                            Image {
                                                visible: !!cycler.opt?.icon
                                                source: cycler.opt?.icon ?? ""
                                                sourceSize: Qt.size(36, 36)
                                                width: 18; height: 18
                                                anchors.verticalCenter: parent.verticalCenter
                                                asynchronous: true
                                            }
                                            UiLabel {
                                                text: cycler.opt?.label ?? "None"
                                                color: cycler.opt ? Theme.fg : Theme.fgDim
                                                elide: Text.ElideRight
                                                width: Math.min(implicitWidth, row.width * 0.4)
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            UiLabel { text: "›"; color: Theme.fgDim; font.pixelSize: Theme.fontTitle; anchors.verticalCenter: parent.verticalCenter
                                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Settings.stepRow(row.spec, 1, true) } }
                                        }
                                    }
                                    // Buttons: shown on the picked row; h/l pick one, Enter presses it
                                    Row {
                                        id: buttons
                                        visible: row.kind === "buttons"
                                        spacing: 4
                                        opacity: row.picked ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: Theme.motionQuick } }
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
                                                radius: Theme.radiusMedium
                                                color: armed ? Theme.red : on || btnMouse.containsMouse ? (modelData.danger ? Theme.dangerFill : Theme.accent)
                                                     : Theme.fill
                                                Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                                                UiLabel {
                                                    id: btnLabel
                                                    anchors.centerIn: parent
                                                    text: btn.armed ? "Sure?" : btn.modelData.label
                                                    font.pixelSize: Theme.fontLabel
                                                    font.weight: btn.on || btn.armed ? Font.DemiBold : Font.Normal
                                                    color: btn.on || btn.armed || btnMouse.containsMouse ? Theme.onAccent : Theme.fgDim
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
                                        size: Theme.iconLarge
                                        color: Theme.accent
                                    }
                                    // Switch
                                    Rectangle {
                                        visible: row.kind === "switch"
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: row.value === true ? Theme.accent : Theme.track
                                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                                        Rectangle {
                                            width: 16; height: 16; radius: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: row.value === true ? parent.width - width - 3 : 3
                                            Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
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
                                                radius: Theme.radiusMedium
                                                color: on ? Theme.accent : optMouse.containsMouse && !row.off ? Theme.hover : Theme.fill
                                                Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                                                UiLabel {
                                                    id: optLabel
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    font.pixelSize: Theme.fontLabel
                                                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                                                    color: parent.on ? Theme.onAccent : Theme.fgDim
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
                                            color: Theme.track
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
                                    UiLabel {
                                        mono: true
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
