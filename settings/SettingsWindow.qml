import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// The Settings app: an ordinary window (Hyprland tiles it: hypr/shell.lua), a header bar on top, pages
// down the left (you at the top: Profile; then Appearance, Island, Shortcuts, About). Picking a theme recolours this window too, as a live preview.
//   h/j/k/l or arrows   move          Enter or Space   use it
//   Tab                 themes / wallpapers             Esc or SUPER+W   close
//   1 – 9, 0            the first ten pages (Profile … Languages), in the list's order    (j/k scroll Shortcuts and About)
//   / or Ctrl+F         search: j/k or arrows pick, Enter opens, Esc clears
// Built once, in the background when the shell starts, then only shown and hidden: building
// it on every open made opening it lag.
LazyLoader {
    loading: true

    FloatingWindow {
        id: win
        title: "Settings"
        implicitWidth: 900
        implicitHeight: 660
        minimumSize: Qt.size(320, 280)  // small enough for any tile
        // Narrow tile: the page list shrinks to icons
        readonly property bool compact: width < 720
        // The page list's width, margins included: the gear above it and the line beside it line up
        // The page list's width without its margins: room for "Keyboard & Touchpad", highlighted
        readonly property real listWidth: compact ? 36 : 188
        readonly property real sideWidth: compact ? 36 + 2 * 10 : listWidth + 2 * 14
        color: Theme.ink                 // the terminal's background
        visible: Settings.open
        // Closed by the window manager (SUPER+W, the close button): close here too
        onVisibleChanged: if (!visible) Settings.close(); else content.forceActiveFocus()

        // The mouse really moved (not the page under it): hovering picks things again
        HoverHandler {
            property point last: Qt.point(-1, -1)
            onPointChanged: {
                const p = point.scenePosition
                if (Math.abs(p.x - last.x) + Math.abs(p.y - last.y) > 2) {
                    if (last.x >= 0) Settings.keyboardNav = false
                    last = p
                }
            }
        }

        Item {
            id: content
            anchors.fill: parent
            focus: true
            // Done typing in a row's text field: keys come here again
            Connections {
                target: Settings
                function onTypingChanged() { if (!Settings.typing) content.forceActiveFocus() }
            }
            Keys.onPressed: e => {
                const k = e.key
                Settings.keyboardNav = true
                // About and Shortcuts are read-only: j/k scroll them
                const scrolling = Settings.pageId === "about" ? aboutPage : Settings.pageId === "shortcuts" ? shortcutsPage : null
                const about = !!scrolling && !Settings.inList
                if (Settings.editingName) return              // the name field has the keys
                if (Settings.picking) {                       // the wallpaper folder picker
                    if (k === Qt.Key_J || k === Qt.Key_Down) Settings.pickMove(1)
                    else if (k === Qt.Key_K || k === Qt.Key_Up) Settings.pickMove(-1)
                    else if (k === Qt.Key_L || k === Qt.Key_Right || k === Qt.Key_Return || k === Qt.Key_Enter) Settings.pickEnter()
                    else if (k === Qt.Key_H || k === Qt.Key_Left || k === Qt.Key_Backspace) Settings.pickUp()
                    else if (k === Qt.Key_Space) Settings.pickUse()
                    else if (k === Qt.Key_Escape) Settings.pickClose()
                    e.accepted = true; return
                }
                if (k === Qt.Key_Slash || (k === Qt.Key_F && (e.modifiers & Qt.ControlModifier))) {
                    search.forceActiveFocus(); e.accepted = true; return
                }
                if (Settings.query) {                         // results showing: j/k move, Enter opens
                    if (k === Qt.Key_J || k === Qt.Key_Down) Settings.moveResult(1)
                    else if (k === Qt.Key_K || k === Qt.Key_Up) Settings.moveResult(-1)
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) Settings.openResult()
                    else if (k === Qt.Key_Escape) Settings.query = ""
                    else return
                    e.accepted = true; return
                }
                if (k === Qt.Key_I && Settings.pageId === "profile" && !Settings.inList && Settings.profileSection === 0) {
                    Settings.editingName = true; e.accepted = true; return
                }
                if (k === Qt.Key_Escape) Settings.close()
                else if (k >= Qt.Key_1 && k < Qt.Key_1 + Math.min(9, Settings.pages.length)) Settings.page = k - Qt.Key_1
                else if (k === Qt.Key_0 && Settings.pages.length >= 10) Settings.page = 9
                else if (about && (k === Qt.Key_K || k === Qt.Key_Up)) scrolling.scroll(-60)
                else if (about && (k === Qt.Key_J || k === Qt.Key_Down)) scrolling.scroll(60)
                else if (about && (k === Qt.Key_D && (e.modifiers & Qt.ControlModifier))) scrolling.scroll(scrolling.height / 2)
                else if (about && (k === Qt.Key_U && (e.modifiers & Qt.ControlModifier))) scrolling.scroll(-scrolling.height / 2)
                else if (about && (k === Qt.Key_Tab || k === Qt.Key_Backtab)) return
                else if (k === Qt.Key_H || k === Qt.Key_Left) Settings.move(-1, 0)
                else if (k === Qt.Key_L || k === Qt.Key_Right) Settings.move(1, 0)
                else if (k === Qt.Key_K || k === Qt.Key_Up) Settings.move(0, -1)
                else if (k === Qt.Key_J || k === Qt.Key_Down) Settings.move(0, 1)
                else if ((k === Qt.Key_Tab || k === Qt.Key_Backtab) && Settings.pageId === "profile") Settings.profileSection = Settings.profileSection ? 0 : 1
                else if (k === Qt.Key_C && Settings.pageId === "appearance" && Settings.section === 3 && !Settings.inList) Settings.chooseWallpaperDir()
                else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                    const n = Settings.wallpapers.length ? 4 : 3
                    Settings.section = (Settings.section + (k === Qt.Key_Backtab ? n - 1 : 1)) % n
                }
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Settings.activate()
                else return
                e.accepted = true
            }

            // The line between the page list and the page, from the top of the window to the bottom
            Rectangle {
                x: win.sideWidth
                width: 1
                height: parent.height
                color: Theme.hairline
                z: 1
            }

            ColumnLayout {
                id: panel
                anchors.fill: parent
                spacing: 0

                // ---- header bar: the app's title and a close button ----
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 56

                    // Over the page list: the gear, centred when the list is narrow; in a wider
                    // window the gear and "Settings", lined up with the pages' icons
                    Item {
                        id: titleRow
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: win.sideWidth
                        Row {
                            x: win.compact ? (parent.width - width) / 2 : 22
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 9
                            // The app's icon from the icon theme, as the launcher shows it
                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24; height: 24
                                source: Quickshell.iconPath("preferences-system", true)
                                sourceSize: Qt.size(48, 48)
                            }
                            UiLabel {
                                visible: !win.compact
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Settings"
                                font.pixelSize: Theme.fontBody
                                font.weight: Font.Bold
                            }
                        }
                    }
                    // Search: / to get here, Esc to clear and leave
                    Item {
                        anchors { left: titleRow.right; leftMargin: 16; right: rightRow.left; rightMargin: 12; top: parent.top; bottom: parent.bottom }
                        Rectangle {
                            id: searchBox
                            anchors.centerIn: parent
                            width: Math.min(parent.width, 340)
                            height: 30
                            radius: 15
                            color: search.activeFocus ? Theme.surface : searchMouse.containsMouse ? Theme.hover : Theme.fill
                            border.width: search.activeFocus ? Theme.focusWidth : 0
                            border.color: Theme.focusRing
                            Behavior on color { ColorAnimation { duration: Theme.motionQuick } }

                            Icon {
                                id: searchIcon
                                anchors { left: parent.left; leftMargin: 11; verticalCenter: parent.verticalCenter }
                                text: Theme.icons.search
                                size: Theme.iconMedium
                                color: search.activeFocus ? Theme.accentLight : Theme.fgDim
                            }
                            TextInput {
                                id: search
                                anchors { left: searchIcon.right; leftMargin: 8; right: clearSearch.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                font.family: Theme.uiFont
                                font.pixelSize: Theme.fontBody + Theme.uiFontBump
                                color: Theme.fg
                                selectionColor: Theme.textSelection
                                clip: true
                                text: Settings.query
                                onTextEdited: Settings.query = text
                                Keys.onPressed: e => {
                                    const k = e.key, ctrl = e.modifiers & Qt.ControlModifier
                                    Settings.keyboardNav = true
                                    if (k === Qt.Key_Escape) {
                                        if (Settings.query) Settings.query = ""
                                        else content.forceActiveFocus()
                                    }
                                    else if (k === Qt.Key_Down || (ctrl && (k === Qt.Key_J || k === Qt.Key_N))) Settings.moveResult(1)
                                    else if (k === Qt.Key_Up || (ctrl && (k === Qt.Key_K || k === Qt.Key_P))) Settings.moveResult(-1)
                                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                                        if (Settings.results.length) { Settings.openResult(); content.forceActiveFocus() }
                                    }
                                    else return
                                    e.accepted = true
                                }
                                Text {
                                    visible: !search.text
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.compact ? "Search" : "Search settings"
                                    font: search.font
                                    color: Theme.fgDim
                                }
                            }
                            // The / hint, or a clear button once something's typed
                            Item {
                                id: clearSearch
                                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                width: 18; height: 18
                                Text {
                                    anchors.centerIn: parent
                                    visible: !search.text && !search.activeFocus
                                    text: "/"
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSmall
                                    color: Theme.fgDim
                                }
                                Icon {
                                    anchors.centerIn: parent
                                    visible: !!search.text
                                    text: Theme.icons.close
                                    size: Theme.iconSmall
                                    color: Theme.fgDim
                                }
                            }
                            MouseArea {
                                id: searchMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.IBeamCursor
                                onClicked: mouse => {
                                    if (search.text && mouse.x > clearSearch.x - 4) Settings.query = ""
                                    search.forceActiveFocus()
                                }
                            }
                        }
                    }
                    Row {
                        id: rightRow
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12
                        UiLabel {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !!Settings.busy
                            text: "Applying…"
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontSmall
                        }
                        Rectangle {
                            width: 24; height: 24
                            radius: 12
                            color: "transparent"   // just the ×; it brightens on hover
                            Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                            Icon {
                                anchors.centerIn: parent
                                text: Theme.icons.close
                                size: Theme.iconSmall
                                color: closeMouse.containsMouse ? Theme.fg : Theme.fgDim
                            }
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Settings.close()
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // ---- pages ----
                    // Scrolls when the window is too short for every page: it asks for no height of
                    // its own, or the pages beside it would be pushed past the window's bottom
                    Flickable {
                        id: sideFlick
                        // Wider by the scroll bar's lane while it shows, so the names keep their room
                        readonly property int lane: sideThumb.visible ? 10 : 0
                        Layout.preferredWidth: win.listWidth + lane
                        Layout.maximumWidth: win.listWidth + lane
                        Layout.fillWidth: false
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        Layout.preferredHeight: 0
                        Layout.margins: win.compact ? 10 : 14
                        contentWidth: width
                        contentHeight: side.height
                        interactive: contentHeight > height + 1
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        // In a lane of its own beside the pages (`side` narrows for it), not over their highlight
                        ScrollThumb { id: sideThumb; flick: sideFlick }
                        // Keep the page that's picked in view
                        Connections {
                            target: Settings
                            function onPageChanged() {
                                const item = pageRepeater.itemAt(Settings.page)
                                if (!item || !sideFlick.interactive) return
                                const y = item.mapToItem(side, 0, 0).y
                                if (y < sideFlick.contentY) sideFlick.contentY = Math.max(0, y - 8)
                                else if (y + item.height > sideFlick.contentY + sideFlick.height)
                                    sideFlick.contentY = Math.min(sideFlick.contentHeight - sideFlick.height, y + item.height - sideFlick.height + 8)
                            }
                        }
                    // The picked page's highlight: one for the whole list, gliding from page to page
                    // (with j/k you see where you came from). The ring: the keyboard is in the list.
                    Rectangle {
                        readonly property Item target: pageRepeater.count > 0 ? pageRepeater.itemAt(Settings.page) : null
                        visible: !!target
                        x: target ? pagesCol.x + target.x : 0
                        y: target ? pagesCol.y + target.y : 0
                        width: target ? target.width : 0
                        height: target ? target.height : 0
                        radius: Theme.radiusMedium
                        color: Theme.selected
                        border.width: Theme.focusWidth
                        border.color: Settings.inList ? Theme.focusRing : "transparent"
                        Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                        Behavior on y { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
                        Behavior on height { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
                    }
                    ColumnLayout {
                        id: side
                        width: sideFlick.width - sideFlick.lane
                        height: Math.max(implicitHeight, sideFlick.height)
                        spacing: 4

                        ColumnLayout {
                            id: pagesCol
                            Layout.fillWidth: true
                            spacing: 4
                        Repeater {
                            id: pageRepeater
                            model: Settings.pages
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool active: Settings.page === index
                                // The first entry is you: your picture and name, a little taller
                                readonly property bool isProfile: modelData.id === "profile"
                                // The first page of a new section (not the first after you): a line above
                                // it, with the section's name on it; none in the narrow list
                                readonly property bool startsSection: index > 1 && Settings.pages[index - 1].section !== modelData.section
                                Layout.fillWidth: true
                                Layout.bottomMargin: isProfile ? 21 : 0   // room for the line under it
                                Layout.topMargin: startsSection && !win.compact ? 23 : 0   // narrow: none, just the icons
                                Item {
                                    visible: parent.startsSection && !win.compact
                                    anchors { bottom: parent.top; bottomMargin: 6; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
                                    height: sectionName.implicitHeight
                                    UiLabel {
                                        id: sectionName
                                        anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                                        text: parent.parent.modelData.section ?? ""
                                        color: Theme.fgDim
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Font.DemiBold
                                    }
                                    Rectangle {
                                        anchors { left: sectionName.right; leftMargin: 8; right: parent.right; verticalCenter: parent.verticalCenter }
                                        height: 1
                                        color: Theme.hairline
                                    }
                                }
                                implicitHeight: isProfile && !win.compact ? 52 : 36   // square in the narrow list
                                radius: Theme.radiusMedium
                                // The picked page's highlight glides under it (above); this is just the hover
                                color: !active && pageMouse.containsMouse ? Theme.hover : "transparent"
                                Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: win.compact ? 0 : 10
                                    spacing: 10
                                    // Centred in the narrow list, at the left beside the name otherwise
                                    Item {
                                        visible: isProfile
                                        Layout.fillWidth: win.compact
                                        Layout.fillHeight: true
                                        implicitWidth: av.size
                                        Avatar {
                                            id: av
                                            anchors.centerIn: parent
                                            size: win.compact ? 28 : 34
                                        }
                                    }
                                    ColumnLayout {
                                        visible: isProfile && !win.compact
                                        Layout.fillWidth: true
                                        spacing: 0
                                        UiLabel {
                                            text: Settings.shownName
                                            font.weight: Font.DemiBold
                                            Layout.fillWidth: true
                                        }
                                        UiLabel {
                                            text: "Profile"
                                            color: Theme.fgDim
                                            font.pixelSize: Theme.fontSmall
                                            Layout.fillWidth: true
                                        }
                                    }
                                    Icon {
                                        visible: !isProfile
                                        text: Theme.icons[modelData.icon]; size: Theme.iconLarge
                                        color: active ? Theme.accentLight : Theme.fgDim
                                        Layout.alignment: win.compact ? Qt.AlignHCenter : Qt.AlignLeft
                                        Layout.fillWidth: win.compact
                                        // A slot the same width for every icon, so the names all start at one edge
                                        Layout.preferredWidth: win.compact ? -1 : 20
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    UiLabel {
                                        visible: !win.compact && !isProfile
                                        text: modelData.name
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                        color: active ? Theme.fg : Theme.fgDim
                                        Layout.fillWidth: true
                                    }
                                }
                                // You, apart from the pages: a line under the profile
                                Rectangle {
                                    visible: isProfile
                                    anchors { top: parent.bottom; topMargin: 10; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
                                    height: 1
                                    color: Theme.hairline
                                }
                                MouseArea {
                                    id: pageMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Settings.page = index; Settings.inList = false }
                                }
                            }
                        }
                        }
                        Item { Layout.fillHeight: true }
                        // The keys, when there's room for them under the pages
                        KeyHints {
                            id: hints
                            visible: !win.compact && sideFlick.height - pagesCol.implicitHeight > implicitHeight + 20
                            stacked: true
                            font.family: Theme.uiFont
                            font.pixelSize: Theme.fontSmall + Theme.uiFontBump
                            hints: Settings.inList ? [["j/k", "pages"], ["l / ↵", "open"], ["Esc", "close"]]
                                : Settings.editingName ? [["↵", "save"], ["Esc", "cancel"]]
                                : Settings.pageId === "about" || Settings.pageId === "shortcuts" ? [["j/k", "scroll"], ["h", "pages"], ["Esc", "close"]]
                                : Settings.rowsPage(Settings.pageId) ? [["j/k", "move"], ["h/l", "choose"], ["↵", "switch"], ["h", "pages"], ["Esc", "close"]]
                                : Settings.pageId === "profile" ? [["h/j/k/l", "move"], ["i / ↵", "edit name"], ["↵", "use picture"], ["h", "pages"], ["Esc", "close"]]
                                : [["h/j/k/l", "move"], ["↵", "use it"], ["Tab", "next section"], ["h", "pages"], ["Esc", "close"]]
                            Layout.leftMargin: 8
                            Layout.bottomMargin: 4
                        }
                    }
                    }

                    Item { Layout.fillHeight: true; implicitWidth: 1 }   // the line: drawn over the whole height, below

                    // ---- Search results, in place of the page ----
                    SearchResults {
                        visible: !!Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        onOpened: content.forceActiveFocus()
                    }

                    // ---- Profile ----
                    ProfilePage {
                        id: profilePage
                        visible: Settings.pageId === "profile" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        onDoneEditing: content.forceActiveFocus()
                    }

                    // ---- Island ----
                    OptionsPage {
                        pageId: "island"
                        title: "Island"
                        description: "What it pops up for, for how long, and how it behaves. Changes apply at once"
                        visible: Settings.pageId === "island" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Display & Power ----
                    OptionsPage {
                        pageId: "power"
                        title: "Display & Power"
                        description: "Brightness, scale and night light; the battery; when the screen dims, locks and sleeps"
                        visible: Settings.pageId === "power" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Wi-Fi & Bluetooth ----
                    OptionsPage {
                        pageId: "network"
                        title: "Wi-Fi & Bluetooth"
                        description: "Networks to join and the devices you use. Saved networks and paired devices reconnect by themselves"
                        visible: Settings.pageId === "network" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Keyboard & Touchpad ----
                    OptionsPage {
                        pageId: "input"
                        title: "Keyboard & Touchpad"
                        description: "Your layout and how keys repeat; how the touchpad clicks and scrolls; how fast the pointer goes"
                        visible: Settings.pageId === "input" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Date & Time ----
                    OptionsPage {
                        pageId: "datetime"
                        title: "Date & Time"
                        description: "How the time shows, and where it comes from"
                        visible: Settings.pageId === "datetime" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Storage ----
                    OptionsPage {
                        pageId: "storage"
                        title: "Storage"
                        description: "How full your disks are, and what you can safely clear to make room"
                        visible: Settings.pageId === "storage" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Sound ----
                    OptionsPage {
                        pageId: "sound"
                        title: "Sound"
                        description: "How loud, which speaker plays and which microphone records, and each app playing"
                        visible: Settings.pageId === "sound" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Apps ----
                    OptionsPage {
                        pageId: "apps"
                        title: "Apps"
                        description: "Which app opens what, and everything installed: open it, hide it from the launcher, or uninstall it"
                        visible: Settings.pageId === "apps" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Languages ----
                    OptionsPage {
                        pageId: "langs"
                        title: "Languages"
                        description: "The coding languages, tools and AI assistants on this computer, their versions and where they are"
                        visible: Settings.pageId === "langs" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Shortcuts ----
                    ShortcutsPage {
                        id: shortcutsPage
                        visible: Settings.pageId === "shortcuts" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- About ----
                    AboutPage {
                        id: aboutPage
                        visible: Settings.pageId === "about" && !Settings.query
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Appearance ----
                    Flickable {
                        id: page
                        visible: Settings.pageId === "appearance" && !Settings.query
                        PageIn { target: page }   // fades in when shown
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: body.implicitHeight + 48
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        // Keep the picked item in view when moving with the keyboard
                        function reveal(item) {
                            if (!item) return
                            const y = item.mapToItem(body, 0, 0).y + 24
                            if (y < contentY + 10) contentY = Math.max(0, y - 40)
                            else if (y + item.height > contentY + height - 10) contentY = Math.min(contentHeight - height, y + item.height - height + 40)
                        }
                        Behavior on contentY { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }

                        ColumnLayout {
                            id: body
                            readonly property int pad: win.compact ? 16 : 26
                            x: pad; y: 16
                            width: page.width - pad * 2
                            spacing: 6

                            UiLabel {
                                text: "Appearance"
                                font.pixelSize: Theme.fontHeading
                                font.weight: Font.DemiBold
                                Layout.bottomMargin: 14
                            }

                            // Theme
                            UiLabel {
                                text: "Theme"
                                color: Theme.accentLight
                                font.weight: Font.Bold
                            }
                            UiLabel {
                                text: "One accent for the shell, Alacritty, Neovim, Zellij, Starship, eza, Yazi, fastfetch and the window border"
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontLabel
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                Layout.bottomMargin: 8
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 14
                                // How many cards fit in a row, for j/k between rows
                                readonly property int columns: Math.max(1, Math.floor((width + spacing) / (112 + spacing)))
                                onColumnsChanged: Settings.themeColumns = columns
                                Component.onCompleted: Settings.themeColumns = columns
                                Repeater {
                                    model: Settings.themes
                                    ThemeCard {
                                        required property var modelData
                                        required property int index
                                        colors: modelData.colors
                                        name: modelData.name
                                        current: modelData.id === Settings.theme
                                        picked: !Settings.inList && Settings.section === 0 && Settings.themeIndex === index
                                        busy: Settings.busy === modelData.id
                                        onHovered: { if (Settings.hoverQuiet) return; Settings.inList = false; Settings.section = 0; Settings.themeIndex = index }
                                        onClicked: Settings.applyTheme(modelData.id)
                                    }
                                }
                            }

                            // Code colours: Neovim's, picked apart from the theme
                            UiLabel {
                                text: "Code colours"
                                color: Theme.accentLight
                                font.weight: Font.Bold
                                Layout.topMargin: 22
                            }
                            UiLabel {
                                text: "Neovim's code colours, on the theme's background: its own, or a well-known set"
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontLabel
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                Layout.bottomMargin: 8
                            }
                            // Just their names: the code preview below shows them
                            Grid {
                                id: codeGrid
                                Layout.fillWidth: true
                                spacing: 8
                                // Chips at least 200px wide, for j/k between rows
                                columns: Math.max(1, Math.floor((width + spacing) / (200 + spacing)))
                                onColumnsChanged: Settings.codeColumns = columns
                                Component.onCompleted: Settings.codeColumns = columns
                                readonly property real cellW: Math.floor((width - spacing * (columns - 1)) / columns)
                                Repeater {
                                    id: codeRepeater
                                    model: Settings.codes
                                    CodeChip {
                                        required property var modelData
                                        required property int index
                                        width: codeGrid.cellW
                                        colors: Settings.combined(Settings.themeNow, modelData)
                                        name: modelData.name
                                        current: modelData.id === Settings.code
                                        picked: !Settings.inList && Settings.section === 1 && Settings.codeIndex === index
                                        busy: Settings.busy === "code:" + modelData.id
                                        onHovered: { if (Settings.hoverQuiet) return; Settings.inList = false; Settings.section = 1; Settings.codeIndex = index }
                                        onClicked: Settings.applyCode(modelData.id)
                                    }
                                }
                            }

                            // The theme and code colours under the pointer (or picked with the keyboard), as code
                            CodePreview {
                                id: preview
                                picked: !Settings.inList && Settings.section === 2
                                onHovered: { if (Settings.hoverQuiet) return; Settings.inList = false; Settings.section = 2 }
                                readonly property var shownTheme: (Settings.section === 0 ? Settings.themes[Settings.themeIndex] : null) ?? Settings.themeNow
                                readonly property var shownCode: (Settings.section === 1 ? Settings.codes[Settings.codeIndex] : null) ?? Settings.codeNow
                                colors: Settings.combined(shownTheme, shownCode)
                                name: (shownTheme?.name ?? "") + (shownCode && shownCode.id !== "accent" ? " · " + shownCode.name : "")
                                Layout.fillWidth: true
                                Layout.maximumWidth: 560
                                Layout.topMargin: 10
                            }

                            // Wallpaper
                            UiLabel {
                                text: "Wallpaper"
                                color: Theme.accentLight
                                font.weight: Font.Bold
                                Layout.topMargin: 26
                            }
                            // Where they come from, and buttons to change it (c on the wallpapers, too)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.bottomMargin: 8
                                spacing: 8
                                UiLabel {
                                    text: Settings.wallpapers.length ? "Pictures in " + Settings.wallpaperDirShown : "No pictures in " + Settings.wallpaperDirShown + " yet: put PNG or JPEG images there"
                                    color: Theme.fgDim
                                    font.pixelSize: Theme.fontLabel
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                }
                                Repeater {
                                    model: [{ label: "Change folder…", run: () => Settings.chooseWallpaperDir() }]
                                        .concat(Settings.wallpaperDirSet ? [{ label: "Use default", run: () => Settings.setWallpaperDir("") }] : [])
                                    Rectangle {
                                        id: dirBtn
                                        required property var modelData
                                        implicitWidth: dirLabel.implicitWidth + 18
                                        implicitHeight: 26
                                        radius: Theme.radiusMedium
                                        color: dirMouse.containsMouse ? Theme.accent : Theme.fill
                                        Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                                        UiLabel {
                                            id: dirLabel
                                            anchors.centerIn: parent
                                            text: dirBtn.modelData.label
                                            font.pixelSize: Theme.fontLabel
                                            color: dirMouse.containsMouse ? Theme.onAccent : Theme.fgDim
                                        }
                                        MouseArea {
                                            id: dirMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dirBtn.modelData.run()
                                        }
                                    }
                                }
                            }

                            Grid {
                                id: walls
                                // Wallpapers about 200-300px wide, however big the tile is
                                columns: Math.max(1, Math.min(6, Math.floor((body.width + spacing) / 230)))
                                onColumnsChanged: Settings.wallColumns = columns
                                Component.onCompleted: Settings.wallColumns = columns
                                spacing: 12
                                readonly property real cellW: Math.floor((body.width - spacing * (columns - 1)) / columns)
                                Repeater {
                                    id: wallRepeater
                                    model: Settings.wallpapers
                                    WallpaperTile {
                                        required property string modelData
                                        required property int index
                                        width: walls.cellW
                                        height: Math.round(walls.cellW * 10 / 16)
                                        path: modelData
                                        current: modelData === Settings.wallpaper
                                        picked: !Settings.inList && Settings.section === 3 && Settings.wallIndex === index
                                        busy: Settings.busy === modelData
                                        onHovered: { if (Settings.hoverQuiet) return; Settings.inList = false; Settings.section = 3; Settings.wallIndex = index }
                                        onClicked: Settings.setWallpaper(modelData)
                                    }
                                }
                            }
                        }

                        Connections {
                            target: Settings
                            function onPageEdge(dy) { if (page.visible) page.contentY = dy < 0 ? 0 : Math.max(0, page.contentHeight - page.height) }
                            // Keep what the keyboard is on in view: the page follows j/k down and back up
                            function onWallIndexChanged() { if (Settings.section === 3) page.reveal(wallRepeater.itemAt(Settings.wallIndex)) }
                            function onCodeIndexChanged() { if (Settings.section === 1) page.reveal(codeRepeater.itemAt(Settings.codeIndex)) }
                            function onSectionChanged() {
                                if (Settings.section === 0) page.contentY = 0
                                else if (Settings.section === 1) page.reveal(codeRepeater.itemAt(Settings.codeIndex))
                                else if (Settings.section === 2) page.reveal(preview)
                                else page.reveal(wallRepeater.itemAt(Settings.wallIndex))
                            }
                        }
                    }
                }
            }

            // The wallpaper folder picker, over the page (c on the wallpapers, or Change folder…)
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.45)
                opacity: Settings.picking ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                MouseArea { anchors.fill: parent; onClicked: Settings.pickClose() }   // a click outside cancels

                Rectangle {
                    width: Math.min(480, parent.width - 40)
                    height: Math.min(440, parent.height - 60)
                    anchors.centerIn: parent
                    radius: Theme.radiusLarge
                    color: Theme.ink
                    border.width: 1
                    border.color: Theme.hairline
                    scale: Settings.picking ? 1 : Theme.enterScale
                    Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
                    MouseArea { anchors.fill: parent }   // clicks here stay here

                    ColumnLayout {
                        anchors { fill: parent; margins: 16 }
                        spacing: 8
                        UiLabel {
                            text: "Wallpaper folder"
                            color: Theme.accentLight
                            font.weight: Font.Bold
                        }
                        UiLabel {
                            text: Settings.pickDirShown + "  ·  " + (Settings.pickHere === 1 ? "1 picture" : Settings.pickHere + " pictures") + " here"
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontLabel
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                        ListView {
                            id: pickList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: Settings.pickDirs
                            currentIndex: Settings.pickIndex
                            highlightMoveDuration: Theme.motionFast
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: Rectangle {
                                id: dirRow
                                required property var modelData
                                required property int index
                                readonly property bool on: index === Settings.pickIndex
                                width: pickList.width
                                height: 30
                                radius: Theme.radiusMedium
                                color: on ? Theme.surface : dirMouse.containsMouse ? Theme.fill : "transparent"
                                Icon {
                                    x: 10; anchors.verticalCenter: parent.verticalCenter
                                    text: dirRow.modelData.up ? Theme.icons.back ?? "↑" : Theme.icons.folder
                                    size: Theme.iconSmall
                                    color: dirRow.on ? Theme.accentLight : Theme.fgDim
                                }
                                UiLabel {
                                    x: 36; anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 36 - count.width - 20
                                    text: dirRow.modelData.up ? ".. (up)" : dirRow.modelData.name
                                    elide: Text.ElideRight
                                    font.weight: dirRow.on ? Font.DemiBold : Font.Normal
                                    color: dirRow.on ? Theme.fg : Theme.fgDim
                                }
                                UiLabel {
                                    id: count
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    visible: !dirRow.modelData.up && dirRow.modelData.pictures > 0
                                    text: dirRow.modelData.pictures + (dirRow.modelData.pictures === 1 ? " picture" : " pictures")
                                    font.pixelSize: Theme.fontLabel
                                    color: Theme.fgDim
                                }
                                MouseArea {
                                    id: dirMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Settings.pickIndex = dirRow.index; Settings.pickEnter(dirRow.index) }
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            UiLabel {
                                text: "j/k · l open · h up · Space use this folder · Esc"
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontLabel
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Repeater {
                                model: [{ label: "Cancel", run: () => Settings.pickClose() },
                                        { label: "Use this folder", run: () => Settings.pickUse(), main: true }]
                                Rectangle {
                                    id: pickBtn
                                    required property var modelData
                                    implicitWidth: pickBtnLabel.implicitWidth + 20
                                    implicitHeight: 28
                                    radius: Theme.radiusMedium
                                    color: modelData.main || pickBtnMouse.containsMouse ? Theme.accent : Theme.fill
                                    opacity: pickBtnMouse.containsMouse && modelData.main ? 0.85 : 1
                                    UiLabel {
                                        id: pickBtnLabel
                                        anchors.centerIn: parent
                                        text: pickBtn.modelData.label
                                        font.pixelSize: Theme.fontLabel
                                        font.weight: pickBtn.modelData.main ? Font.DemiBold : Font.Normal
                                        color: pickBtn.modelData.main || pickBtnMouse.containsMouse ? Theme.onAccent : Theme.fgDim
                                    }
                                    MouseArea {
                                        id: pickBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pickBtn.modelData.run()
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
