import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Settings' Profile page: your picture and the name the shell shows, then a picture to pick
// (from ~/Pictures, or none for your initials), the terminal's logo (fastfetch's), then the
// account's details.
//   Enter or i on the name   edit it (Enter saves, Esc cancels)
//   h/j/k/l                  move            Enter   crop and use the picture, or use the logo
//   c on the logos           a file of yours for the logo (or drop one on the preview)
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
    // Geist is tight at heading size: a little air between the name's letters (and as you edit it)
    readonly property real nameSpacing: 1.2
    // Gives the keyboard back to the window when editing stops
    signal doneEditing()

    function reveal(item) {
        if (!item) return
        const y = item.mapToItem(body, 0, 0).y + 16
        if (y < contentY + 10) contentY = Math.max(0, y - 40)
        else if (y + item.height > contentY + height - 10) contentY = Math.min(contentHeight - height, y + item.height - height + 40)
    }

    Connections {
        target: Settings
        function onEditingNameChanged() {
            if (Settings.editingName) {
                nameInput.text = Settings.shownName
                nameInput.forceActiveFocus()
                nameInput.selectAll()
            } else page.doneEditing()
        }
        function onPageEdge(dy) { if (page.visible) page.contentY = dy < 0 ? 0 : Math.max(0, page.contentHeight - page.height) }
        function onAvatarIndexChanged() { if (Settings.profileSection === 1) page.reveal(pics.itemAt(Settings.avatarIndex)) }
        function onProfileSectionChanged() {
            if (Settings.profileSection === 0) page.contentY = 0
            else if (Settings.profileSection === 2) page.reveal(logoSection)
            else page.reveal(pics.itemAt(Settings.avatarIndex))
        }
    }

    ColumnLayout {
        id: body
        readonly property int pad: page.compact ? 16 : 26
        x: pad; y: 16
        width: page.width - pad * 2
        spacing: 6

        UiLabel {
            text: "Profile"
            font.pixelSize: Theme.fontHeading
            font.weight: Font.DemiBold
            Layout.bottomMargin: 14
        }

        // ---- you ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 18
            Avatar { size: 84 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                // The name: click it, or Enter / i, to edit
                Rectangle {
                    id: nameBox
                    readonly property bool picked: !Settings.inList && Settings.profileSection === 0
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: Theme.radiusMedium
                    color: Settings.editingName ? Theme.surface : nameMouse.containsMouse ? Theme.hover : "transparent"
                    border.width: Theme.focusWidth
                    border.color: Settings.editingName || picked ? Theme.focusRing : "transparent"
                    Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }

                    UiLabel {
                        visible: !Settings.editingName
                        anchors { left: parent.left; leftMargin: 10; right: pencil.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: Settings.shownName
                        font.pixelSize: Theme.fontHeading
                        font.weight: Font.Bold
                        font.letterSpacing: page.nameSpacing
                    }
                    TextInput {
                        id: nameInput
                        visible: Settings.editingName
                        anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        font.family: Theme.uiFont
                        font.pixelSize: Theme.fontHeading + Theme.uiFontBump
                        font.weight: Font.Bold
                        font.letterSpacing: page.nameSpacing
                        color: Theme.fg
                        selectionColor: Theme.textSelection
                        selectedTextColor: Theme.fg
                        clip: true
                        maximumLength: 60
                        onAccepted: { Settings.setName(text); Settings.editingName = false }
                        Keys.onEscapePressed: Settings.editingName = false
                        onActiveFocusChanged: if (!activeFocus && Settings.editingName) { Settings.setName(text); Settings.editingName = false }
                    }
                    Icon {
                        id: pencil
                        visible: !Settings.editingName
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: Theme.icons.pencil
                        size: Theme.iconMedium
                        color: Theme.fgDim
                        opacity: nameMouse.containsMouse || nameBox.picked ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.motionQuick } }
                    }
                    MouseArea {
                        id: nameMouse
                        anchors.fill: parent
                        visible: !Settings.editingName
                        hoverEnabled: true
                        cursorShape: Qt.IBeamCursor
                        onClicked: { Settings.inList = false; Settings.profileSection = 0; Settings.editingName = true }
                    }
                }
                UiLabel {
                    mono: true
                    text: Settings.userName + (Settings.hostName ? "@" + Settings.hostName : "")
                    color: Theme.fgDim
                    Layout.leftMargin: 12
                }
            }
        }

        // ---- picture ----
        UiLabel {
            text: "Picture"
            color: Theme.accentLight
            font.weight: Font.Bold
            Layout.topMargin: 26
        }
        UiLabel {
            text: "Pick one to place it in the circle. Saved as ~/.face, which login screens use too. The first is just your initials"
            color: Theme.fgDim
            font.pixelSize: Theme.fontLabel
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            Layout.bottomMargin: 8
        }
        Grid {
            id: grid
            readonly property int cell: 76
            columns: Math.max(1, Math.floor((body.width + spacing) / (cell + spacing)))
            spacing: 14
            onColumnsChanged: Settings.avatarColumns = columns
            Component.onCompleted: Settings.avatarColumns = columns
            Repeater {
                id: pics
                model: Settings.avatarChoices
                Item {
                    required property string modelData
                    required property int index
                    readonly property bool picked: !Settings.inList && Settings.profileSection === 1 && Settings.avatarIndex === index
                    readonly property bool current: Settings.hasAvatar ? modelData === Settings.avatarSource : modelData === ""
                    width: grid.cell; height: grid.cell
                    scale: picMouse.pressed ? 0.95 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.motionQuick } }

                    Avatar {
                        anchors.centerIn: parent
                        size: grid.cell - 8
                        // The one in use as it's cropped (~/.face), the rest whole
                        source: !modelData ? "" : parent.current ? Settings.avatarUrl
                              : Settings.thumbsReady ? Settings.thumbUrl(modelData) : ""
                    }
                    // Ring: picked with the keyboard or the pointer
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: Theme.focusWidth
                        border.color: parent.picked ? Theme.focusRing : "transparent"
                        Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                    }
                    // In use
                    Rectangle {
                        visible: parent.current
                        anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
                        width: 22; height: 22; radius: 11
                        color: Theme.accent
                        border.width: 2
                        border.color: Theme.ink
                        Icon { anchors.centerIn: parent; text: Theme.icons.check; size: Theme.iconSmall; color: Theme.onAccent }
                    }
                    MouseArea {
                        id: picMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: if (!Settings.keyboardNav) { Settings.inList = false; Settings.profileSection = 1; Settings.avatarIndex = index }
                        onClicked: Settings.chooseAvatar(modelData)   // a picture: crop it first
                    }
                }
            }
        }

        // ---- terminal logo: fastfetch's ----
        ColumnLayout {
            id: logoSection
            Layout.fillWidth: true
            Layout.topMargin: 26
            spacing: 6
            UiLabel {
                text: "Terminal logo"
                color: Theme.accentLight
                font.weight: Font.Bold
            }
            UiLabel {
                text: "Beside the system info when fastfetch runs. Choose a picture or a text file of yours (c), or drop one on the preview"
                color: Theme.fgDim
                font.pixelSize: Theme.fontLabel
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.bottomMargin: 8
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: Settings.logoChoices
                    Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool picked: !Settings.inList && Settings.profileSection === 2 && Settings.logoIndex === index
                        readonly property bool current: modelData.id === Settings.fastfetchLogo
                        implicitWidth: Math.min(220, tileRow.implicitWidth + 24)
                        implicitHeight: 32
                        radius: Theme.radiusMedium
                        color: current ? Theme.accent : tileMouse.containsMouse ? Theme.hover : Theme.fill
                        border.width: Theme.focusWidth
                        border.color: picked ? Theme.focusRing : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                        Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                        Row {
                            id: tileRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon {
                                visible: tile.current
                                anchors.verticalCenter: parent.verticalCenter
                                text: Theme.icons.check
                                size: Theme.iconSmall
                                color: Theme.onAccent
                            }
                            UiLabel {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, 180)
                                elide: Text.ElideMiddle
                                text: tile.modelData.name
                                color: tile.current ? Theme.onAccent : Theme.fg
                            }
                        }
                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: if (!Settings.keyboardNav) { Settings.inList = false; Settings.profileSection = 2; Settings.logoIndex = tile.index }
                            onClicked: Settings.setFastfetchLogo(tile.modelData.id)
                        }
                    }
                }
                // A file of yours, from the desktop's file dialog
                Rectangle {
                    implicitWidth: chooseLbl.implicitWidth + 24
                    implicitHeight: 32
                    radius: Theme.radiusMedium
                    color: chooseMouse.containsMouse ? Theme.hover : "transparent"
                    border.width: 1
                    border.color: Theme.hairline
                    UiLabel { id: chooseLbl; anchors.centerIn: parent; text: "Choose a file…"; color: Theme.fgDim }
                    MouseArea { id: chooseMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Settings.chooseLogoFile() }
                }
            }

            // The preview: fastfetch's own output with the picked logo. Drop a file here to use it
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 8
                implicitHeight: Math.max(120, preview.implicitHeight + 28)
                radius: Theme.radiusLarge
                color: Theme.well
                border.width: drop.containsDrag ? Theme.focusWidth : 1
                border.color: drop.containsDrag ? Theme.focusRing : Theme.hairline
                clip: true
                Text {
                    id: preview
                    x: 14; y: 14
                    width: parent.width - 28
                    textFormat: Text.RichText
                    text: Settings.logoPreview
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fg
                    lineHeight: 1.0
                    opacity: drop.containsDrag ? 0.3 : Settings.logoPreviewOf === Settings.logoShown ? 1 : 0.6
                    Behavior on opacity { NumberAnimation { duration: Theme.motionQuick } }
                }
                UiLabel {
                    anchors.centerIn: parent
                    visible: drop.containsDrag || !Settings.logoPreview
                    text: drop.containsDrag ? "Drop to use it as the logo" : "Loading…"
                    color: drop.containsDrag ? Theme.fg : Theme.fgDim
                }
                DropArea {
                    id: drop
                    anchors.fill: parent
                    keys: ["text/uri-list"]
                    onDropped: d => { if (d.hasUrls && d.urls.length) { Settings.useLogoFile(decodeURIComponent(String(d.urls[0]))); d.accept() } }
                }
            }
        }

        // ---- account ----
        UiLabel {
            text: "Account"
            color: Theme.accentLight
            font.weight: Font.Bold
            Layout.topMargin: 26
            Layout.bottomMargin: 2
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: rows.implicitHeight
            radius: Theme.radiusLarge
            color: Theme.well
            border.width: 1
            border.color: Theme.hairline
            Column {
                id: rows
                width: parent.width
                Repeater {
                    model: [
                        { label: "User name", value: Settings.userName },
                        { label: "Full name", value: Settings.fullName || "Not set" },
                        { label: "Computer", value: Settings.hostName },
                        { label: "Home", value: Settings.home },
                        { label: "Shell", value: Settings.loginShell }
                    ].filter(r => r.value)
                    Item {
                        required property var modelData
                        required property int index
                        width: rows.width
                        height: 40
                        Rectangle {
                            visible: index > 0
                            anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                            height: 1
                            color: Theme.hairline
                        }
                        UiLabel {
                            id: label
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(110, parent.width * 0.35)
                            text: modelData.label
                            color: Theme.fgDim
                        }
                        UiLabel {
                            mono: true
                            anchors { left: label.right; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            horizontalAlignment: Text.AlignRight
                            text: modelData.value
                        }
                    }
                }
            }
        }
    }
}
