import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// The Settings app: an ordinary window (Hyprland tiles it: hypr/shell.lua), a header bar on top, pages
// down the left (you at the top: Profile; then Appearance, Island, Shortcuts, About); in a narrow tile, the list or a page, one at a time. Picking a theme recolours this window too, as a live preview.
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
        // Narrow tile (half the screen): one pane at a time, as on a phone. The list of pages, or a
        // page with a back arrow; Settings.inList (h from a page's left edge) says which.
        // Wide: the list beside the page.
        readonly property bool compact: width < 720
        readonly property bool single: compact
        readonly property bool showList: !single || Settings.inList && !Settings.query
        readonly property bool showPage: !single || !Settings.inList || !!Settings.query
        // Switching panes: the page slides in from the right, the list back in from the left
        onShowPageChanged: if (single && showPage) pageIn.run()
        onShowListChanged: if (single && showList) listIn.run()
        // Back (the mouse's back button, Alt+Left): out of a search, or from a page to the list
        // when it's one pane at a time
        function goBack() {
            if (Settings.cropping || Settings.editingName) return
            if (Settings.query) Settings.query = ""
            else if (single && !Settings.inList) Settings.inList = true
            content.forceActiveFocus()
        }
        // The page list's width without its margins: room for "Keyboard & Touchpad", highlighted
        readonly property real listWidth: 188
        readonly property real sideMargin: compact ? 10 : 14
        // The page list's width, margins included: the gear above it and the line beside it line up
        readonly property real sideWidth: listWidth + 2 * sideMargin
        // The island's near-black, so Settings reads as part of the shell; the page list a step lighter
        color: Theme.island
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
            BackGestures { onBack: win.goBack() }
            Keys.onPressed: e => {
                const k = e.key
                Settings.keyboardNav = true
                if (k === Qt.Key_Back || k === Qt.Key_Left && (e.modifiers & Qt.AltModifier)) { win.goBack(); e.accepted = true; return }
                // About and Shortcuts are read-only: j/k scroll them
                const scrolling = Settings.pageId === "about" ? aboutPage : Settings.pageId === "shortcuts" ? shortcutsPage : null
                const about = !!scrolling && !Settings.inList
                if (Settings.editingName) return              // the name field has the keys
                if (Settings.cropping) {                      // cropping a profile picture
                    if (k === Qt.Key_H || k === Qt.Key_Left) Settings.cropMove(-1, 0)
                    else if (k === Qt.Key_L || k === Qt.Key_Right) Settings.cropMove(1, 0)
                    else if (k === Qt.Key_K || k === Qt.Key_Up) Settings.cropMove(0, -1)
                    else if (k === Qt.Key_J || k === Qt.Key_Down) Settings.cropMove(0, 1)
                    else if (k === Qt.Key_Plus || k === Qt.Key_Equal) Settings.cropZoom(0.9)
                    else if (k === Qt.Key_Minus) Settings.cropZoom(1 / 0.9)
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) Settings.cropUse()
                    else if (k === Qt.Key_Escape) Settings.cropClose()
                    e.accepted = true; return
                }
                if (k === Qt.Key_Slash || (k === Qt.Key_F && (e.modifiers & Qt.ControlModifier))) {
                    if (win.single) Settings.inList = true   // the search is on the page list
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
                else if (k >= Qt.Key_1 && k < Qt.Key_1 + Math.min(9, Settings.pages.length)) { Settings.page = k - Qt.Key_1; if (win.single) Settings.inList = false }
                else if (k === Qt.Key_0 && Settings.pages.length >= 10) { Settings.page = 9; if (win.single) Settings.inList = false }
                else if (about && (k === Qt.Key_K || k === Qt.Key_Up)) scrolling.scroll(-60)
                else if (about && (k === Qt.Key_J || k === Qt.Key_Down)) scrolling.scroll(60)
                else if (about && (k === Qt.Key_D && (e.modifiers & Qt.ControlModifier))) scrolling.scroll(scrolling.height / 2)
                else if (about && (k === Qt.Key_U && (e.modifiers & Qt.ControlModifier))) scrolling.scroll(-scrolling.height / 2)
                else if (about && (k === Qt.Key_Tab || k === Qt.Key_Backtab)) return
                else if (k === Qt.Key_H || k === Qt.Key_Left) Settings.move(-1, 0)
                else if (k === Qt.Key_L || k === Qt.Key_Right) Settings.move(1, 0)
                else if (k === Qt.Key_K || k === Qt.Key_Up) Settings.move(0, -1)
                else if (k === Qt.Key_J || k === Qt.Key_Down) Settings.move(0, 1)
                else if ((k === Qt.Key_Tab || k === Qt.Key_Backtab) && Settings.pageId === "profile") Settings.profileSection = (Settings.profileSection + (k === Qt.Key_Backtab ? 2 : 1)) % 3
                else if (k === Qt.Key_C && Settings.pageId === "appearance" && Settings.section === 3 && !Settings.inList) Settings.chooseWallpaperDir()
                else if (k === Qt.Key_C && Settings.pageId === "profile" && Settings.profileSection === 2 && !Settings.inList) Settings.chooseLogoFile()
                else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) Settings.nextSection(k === Qt.Key_Backtab ? -1 : 1)
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Settings.activate()
                else return
                e.accepted = true
            }

            // The page list's side, from the top of the window to the bottom (under the title too)
            Rectangle {
                visible: !win.single
                width: win.sideWidth
                height: parent.height
                color: Theme.well
            }
            // The line between the page list and the page, from the top of the window to the bottom
            Rectangle {
                visible: !win.single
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

                    // Over the page list: the gear and "Settings", lined up with the pages' icons. One
                    // pane at a time, on a page: a back arrow to the list instead of the gear
                    Item {
                        id: titleRow
                        readonly property bool back: win.single && !win.showList
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: win.single ? titleContent.width + 2 * win.sideMargin + 8 : win.sideWidth
                        Rectangle {
                            visible: titleRow.back
                            anchors.fill: titleContent
                            anchors.margins: -6
                            radius: Theme.radiusMedium
                            color: backMouse.containsMouse ? Theme.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                        }
                        Row {
                            id: titleContent
                            x: win.sideMargin + 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: titleRow.back ? 4 : 9
                            Icon {
                                visible: titleRow.back
                                anchors.verticalCenter: parent.verticalCenter
                                text: Theme.icons.chevronLeft
                                size: Theme.iconLarge
                                color: Theme.fg
                            }
                            // The app's icon from the icon theme, as the launcher shows it
                            Image {
                                visible: !titleRow.back
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24; height: 24
                                source: Quickshell.iconPath("preferences-system", true)
                                sourceSize: Qt.size(48, 48)
                            }
                            UiLabel {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Settings"
                                font.pixelSize: Theme.fontBody
                                font.weight: Font.Bold
                            }
                        }
                        MouseArea {
                            id: backMouse
                            enabled: titleRow.back
                            anchors.fill: titleContent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { Settings.query = ""; Settings.inList = true; content.forceActiveFocus() }
                        }
                    }
                    // One pane at a time, on a page scrolled past its title: the page's name in the
                    // middle of the header (as iOS's large titles), in place of the search
                    readonly property bool pageTitle: win.single && !win.showList && !Settings.query
                    UiLabel {
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 2 * titleRow.width)
                        elide: Text.ElideRight
                        text: Settings.pages[Settings.page]?.name ?? ""
                        font.pixelSize: Theme.fontBody
                        font.weight: Font.DemiBold
                        opacity: parent.pageTitle && Settings.titleUp ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                    }
                    // Search: / to get here, Esc to clear and leave. One pane at a time it lives on
                    // the page list, as on iOS; on a page, / goes back to the list to search
                    Item {
                        visible: !parent.pageTitle
                        anchors { left: titleRow.right; leftMargin: 16; right: rightRow.left; rightMargin: 12; top: parent.top; bottom: parent.bottom }
                        Rectangle {
                            id: searchBox
                            anchors.centerIn: parent
                            width: Math.min(parent.width, 260)
                            height: 28
                            radius: Theme.radiusMedium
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
                        TouchpadMomentum { id: sideTouchpad }   // touchpad swipes coast on
                        // Keys glide the list, as they do a page; a touchpad moves it itself (an
                        // animation there would lag and stop its coasting)
                        Behavior on contentY { enabled: !sideTouchpad.active; SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                        SlideIn { id: listIn; target: sideFlick; from: -48 }
                        // Wider by the scroll bar's lane while it shows, so the names keep their room
                        readonly property int lane: sideThumb.visible ? 10 : 0
                        visible: win.showList
                        Layout.preferredWidth: win.single ? -1 : win.listWidth + lane
                        Layout.maximumWidth: win.single ? Number.POSITIVE_INFINITY : win.listWidth + lane
                        Layout.fillWidth: win.single
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        Layout.preferredHeight: 0
                        Layout.margins: win.sideMargin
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
                        id: pageHighlight
                        // Looked up again as each row is made: the Repeater's count is already in
                        // before its rows are, so a binding on it found none and kept none until
                        // the page changed, and the page you opened on had no highlight
                        property Item target: null
                        function find() { target = pageRepeater.itemAt(Settings.page) }
                        Connections { target: Settings; function onPageChanged() { pageHighlight.find() } }
                        visible: !!target
                        // In the grouped cards, inset in the row and round all round, as the focus on
                        // a page's rows (OptionsPage's ring)
                        readonly property real inset: win.single ? 3 : 0
                        x: target ? pagesCol.x + target.x + inset : 0
                        y: target ? pagesCol.y + target.y + inset : 0
                        width: target ? target.width - 2 * inset : 0
                        height: target ? target.height - 2 * inset : 0
                        radius: win.single ? Theme.radiusLarge - inset : Theme.radiusMedium
                        color: Theme.selected
                        border.width: Theme.focusWidth
                        border.color: Settings.inList ? Theme.focusRing : "transparent"
                        Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                        Behavior on y { SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                        Behavior on height { SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                    }
                    ColumnLayout {
                        id: side
                        width: sideFlick.width - sideFlick.lane
                        height: Math.max(implicitHeight, sideFlick.height)
                        spacing: 4

                        ColumnLayout {
                            id: pagesCol
                            Layout.fillWidth: true
                            spacing: win.single ? 0 : 4   // the grouped cards' rows meet
                        Repeater {
                            id: pageRepeater
                            model: Settings.pages
                            onItemAdded: pageHighlight.find()
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool active: Settings.page === index
                                // The first entry is you: your picture and name, a little taller
                                readonly property bool isProfile: modelData.id === "profile"
                                // The first page of a new section (not the first after you): a line above
                                // it, with the section's name on it
                                readonly property bool startsSection: index > 1 && Settings.pages[index - 1].section !== modelData.section
                                // One pane at a time, the list on its own: grouped cards as on iOS, a card
                                // for you and one for each section, rows joined by a line, a › on each
                                readonly property bool cards: win.single
                                readonly property bool first: index === 0 || Settings.pages[index - 1].section !== modelData.section
                                readonly property bool last: index === Settings.pages.length - 1 || Settings.pages[index + 1].section !== modelData.section
                                Layout.fillWidth: true
                                Layout.bottomMargin: isProfile ? (cards ? 18 : 21) : 0   // room for the line under it
                                Layout.topMargin: startsSection ? (cards ? 34 : 23) : 0   // cards: apart, their names nearer their own
                                Item {
                                    visible: parent.startsSection
                                    anchors { bottom: parent.top; bottomMargin: 6; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
                                    height: sectionName.implicitHeight
                                    UiLabel {
                                        id: sectionName
                                        anchors { left: parent.left; leftMargin: parent.parent.cards ? 12 : 6; verticalCenter: parent.verticalCenter }
                                        text: parent.parent.modelData.section ?? ""
                                        color: Theme.fgDim
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Font.DemiBold
                                    }
                                    Rectangle {
                                        visible: !parent.parent.cards   // above a card, just its name
                                        anchors { left: sectionName.right; leftMargin: 8; right: parent.right; verticalCenter: parent.verticalCenter }
                                        height: 1
                                        color: Theme.hairline
                                    }
                                }
                                implicitHeight: isProfile ? 52 : cards ? 42 : 36
                                radius: cards ? 0 : Theme.radiusMedium
                                topLeftRadius: cards ? (first ? Theme.radiusLarge : 0) : radius
                                topRightRadius: topLeftRadius
                                bottomLeftRadius: cards ? (last ? Theme.radiusLarge : 0) : radius
                                bottomRightRadius: bottomLeftRadius
                                // The picked page's highlight glides under it (above); this is just the hover
                                // (and, in the cards, the card itself)
                                color: !active && pageMouse.containsMouse ? Theme.hover : cards ? Theme.well : "transparent"
                                // The line between two rows of a card: from where the names start
                                Rectangle {
                                    visible: parent.cards && !parent.first
                                    x: 40; width: parent.width - x
                                    height: 1
                                    color: Theme.hairline
                                }
                                Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    spacing: 10
                                    // Centred in the narrow list, at the left beside the name otherwise
                                    Item {
                                        visible: isProfile
                                        Layout.fillHeight: true
                                        implicitWidth: av.size
                                        Avatar {
                                            id: av
                                            anchors.centerIn: parent
                                            size: 34
                                        }
                                    }
                                    ColumnLayout {
                                        visible: isProfile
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
                                        Layout.alignment: Qt.AlignLeft
                                        // A slot the same width for every icon, so the names all start at one edge
                                        Layout.preferredWidth: 20
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    UiLabel {
                                        visible: !isProfile
                                        text: modelData.name
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                        color: active ? Theme.fg : cards ? Theme.fgSoft : Theme.fgDim
                                        Layout.fillWidth: true
                                    }
                                    // It opens a page
                                    Icon {
                                        visible: cards
                                        text: Theme.icons.chevronRight; size: Theme.iconMedium
                                        color: Theme.fgMuted
                                        Layout.rightMargin: 12
                                    }
                                }
                                // You, apart from the pages: a line under the profile
                                Rectangle {
                                    visible: isProfile && !cards   // in the cards, its own card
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
                            visible: sideFlick.height - pagesCol.implicitHeight > implicitHeight + 20
                            stacked: true
                            font.family: Theme.uiFont
                            font.pixelSize: Theme.fontSmall + Theme.uiFontBump
                            hints: Settings.inList ? [["j/k", "pages"], ["l / ↵", "open"], ["Esc", "close"]]
                                : Settings.editingName ? [["↵", "save"], ["Esc", "cancel"]]
                                : Settings.pageId === "about" || Settings.pageId === "shortcuts" ? [["j/k", "scroll"], ["h", "pages"], ["Esc", "close"]]
                                : Settings.rowsPage(Settings.pageId) ? [["j/k", "move"], ["h/l", "choose"], ["↵", "switch"], ["h", "pages"], ["Esc", "close"]]
                                : Settings.pageId === "profile" && Settings.profileSection === 2 ? [["h/l", "logos"], ["↵", "use it"], ["c", "a file of yours"], ["h", "pages"], ["Esc", "close"]]
                                : Settings.pageId === "profile" ? [["h/j/k/l", "move"], ["i / ↵", "edit name"], ["↵", "use picture"], ["h", "pages"], ["Esc", "close"]]
                                : [["h/j/k/l", "move"], ["↵", "use it"], ["Tab", "next section"], ["h", "pages"], ["Esc", "close"]]
                            Layout.leftMargin: 8
                            Layout.bottomMargin: 4
                        }
                    }
                    }

                    Item { visible: !win.single; Layout.fillHeight: true; implicitWidth: 1 }   // the line: drawn over the whole height, below

                    // The page: beside the list, or on its own (one pane at a time)
                    RowLayout {
                        id: pageArea
                        visible: win.showPage
                        SlideIn { id: pageIn; target: pageArea; from: 48 }
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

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
                            visible: Settings.pageId === "island" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Display & Power ----
                        OptionsPage {
                            pageId: "power"
                            title: "Display & Power"
                            visible: Settings.pageId === "power" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Wi-Fi & Bluetooth ----
                        OptionsPage {
                            pageId: "network"
                            title: "Wi-Fi & Bluetooth"
                            visible: Settings.pageId === "network" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Keyboard & Touchpad ----
                        OptionsPage {
                            pageId: "input"
                            title: "Keyboard & Touchpad"
                            visible: Settings.pageId === "input" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Date & Time ----
                        OptionsPage {
                            pageId: "datetime"
                            title: "Date & Time"
                            visible: Settings.pageId === "datetime" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Storage ----
                        OptionsPage {
                            pageId: "storage"
                            title: "Storage"
                            visible: Settings.pageId === "storage" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Sound ----
                        OptionsPage {
                            pageId: "sound"
                            title: "Sound"
                            visible: Settings.pageId === "sound" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Apps ----
                        OptionsPage {
                            pageId: "apps"
                            title: "Apps"
                            visible: Settings.pageId === "apps" && !Settings.query
                            compact: win.compact
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        // ---- Languages ----
                        OptionsPage {
                            pageId: "langs"
                            title: "Languages"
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
                            TouchpadMomentum { id: appearanceTouchpad }   // touchpad swipes coast on
                            ScrollThumb { flick: page }
                            visible: (Settings.pageId === "appearance" || Settings.pageId === "code") && !Settings.query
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
                            onContentYChanged: if (visible) Settings.titleUp = contentY > 40
                            onVisibleChanged: if (visible) Settings.titleUp = contentY > 40
                            Behavior on contentY { enabled: !appearanceTouchpad.active; SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }

                            ColumnLayout {
                                id: body
                                readonly property int pad: win.compact ? 16 : 26
                                x: pad; y: 16
                                width: page.width - pad * 2
                                spacing: 6

                                UiLabel {
                                    text: Settings.pageId === "code" ? "Code & terminal" : "Appearance"
                                    font.pixelSize: Theme.fontHeading
                                    font.weight: Font.DemiBold
                                    Layout.bottomMargin: 14
                                }

                                // Appearance: the theme, the wallpaper, the cursor
                                ColumnLayout {
                                    visible: Settings.pageId === "appearance"
                                    Layout.fillWidth: true
                                    spacing: 6

                                    // Theme
                                    UiLabel {
                                        text: "Theme"
                                        color: Theme.fgDim
                                        font.weight: Font.DemiBold
                                        font.pixelSize: Theme.fontSmall
                                        Layout.bottomMargin: 6
                                    }
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 14
                                        // How many cards fit in a row, for j/k between rows
                                        readonly property int columns: Math.max(1, Math.floor((width + spacing) / (112 + spacing)))
                                        onColumnsChanged: Settings.themeColumns = columns
                                        Component.onCompleted: Settings.themeColumns = columns
                                        Repeater {
                                            id: themeRepeater
                                            model: Settings.themes
                                            ThemeCard {
                                                required property var modelData
                                                required property int index
                                                colors: modelData.colors
                                                name: modelData.name
                                                current: modelData.id === Settings.theme
                                                picked: false   // the page's ring glides to it (pickRing)
                                                busy: Settings.busy === modelData.id
                                                onHovered: { Settings.inList = false; Settings.section = 0; Settings.themeIndex = index }
                                                onClicked: Settings.applyTheme(modelData.id)
                                            }
                                        }
                                    }

                                    // Wallpaper
                                    UiLabel {
                                        text: "Wallpaper"
                                        color: Theme.fgDim
                                        font.weight: Font.DemiBold
                                        font.pixelSize: Theme.fontSmall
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
                                            Layout.preferredWidth: 0   // the room the buttons leave, wrapped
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
                                                picked: false   // the page's ring glides to it (pickRing)
                                                busy: Settings.busy === modelData
                                                onHovered: { Settings.inList = false; Settings.section = 3; Settings.wallIndex = index }
                                                onClicked: Settings.setWallpaper(modelData)
                                            }
                                        }
                                    }
                                    // Cursor: the themes installed, as pictures of their cursors, and a size
                                    UiLabel {
                                        visible: Settings.cursorThemes.length > 0
                                        text: "Cursor"
                                        color: Theme.fgDim
                                        font.weight: Font.DemiBold
                                        font.pixelSize: Theme.fontSmall
                                        Layout.topMargin: 26
                                        Layout.bottomMargin: 6
                                    }
                                    Flow {
                                        id: cursorFlow
                                        visible: Settings.cursorThemes.length > 0
                                        Layout.fillWidth: true
                                        spacing: 14
                                        readonly property int columns: Math.max(1, Math.floor((width + spacing) / (156 + spacing)))
                                        onColumnsChanged: Settings.cursorColumns = columns
                                        Component.onCompleted: Settings.cursorColumns = columns
                                        Repeater {
                                            id: cursorRepeater
                                            model: Settings.cursorThemes
                                            CursorCard {
                                                required property var modelData
                                                required property int index
                                                images: modelData.images
                                                name: modelData.name
                                                current: modelData.id === Config.cursorTheme
                                                picked: false   // the page's ring glides to it (pickRing)
                                                onHovered: { Settings.inList = false; Settings.section = 4; Settings.cursorIndex = index }
                                                onClicked: Settings.setCursor(modelData.id)
                                            }
                                        }
                                    }
                                    // Its size: a segmented control
                                    Row {
                                        id: cursorSizes
                                        visible: Settings.cursorThemes.length > 0
                                        Layout.topMargin: 4
                                        spacing: 12
                                        UiLabel {
                                            text: "Size"
                                            color: Theme.fgDim
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Segmented {
                                            id: cursorSizeSeg
                                            options: Settings.cursorSizes
                                            value: Config.cursorSize
                                            segHeight: 30
                                            fontSize: Theme.fontBody
                                            // the page's ring glides to it (pickRing)
                                            onHovered: i => { if (!Settings.keyboardNav) { Settings.inList = false; Settings.section = 5; Settings.cursorSizeIndex = i } }
                                            onChosen: v => Settings.setCursorSize(v)
                                        }
                                    }
                                }

                                // Code & terminal (its own page): the terminal at the top, as it would look with
                                // what's under the pointer (or the keyboard), and the choices as small rows under it
                                ColumnLayout {
                                    visible: Settings.pageId === "code"
                                    Layout.fillWidth: true
                                    spacing: 18   // between the groups: well over the 6 between a group's cards

                                    CodePreview {
                                        id: preview
                                        readonly property var shownCode: (Settings.section === 1 ? Settings.codes[Settings.codeIndex] : null) ?? Settings.codeNow
                                        colors: Settings.combined(Settings.themeNow, shownCode)
                                        name: (Settings.themeNow?.name ?? "") + (shownCode && shownCode.id !== "accent" ? " · " + shownCode.name : "")
                                        fontFamily: (Settings.section === 6 ? Settings.termFonts[Settings.fontIndex]?.family : "") || Settings.termFont || Theme.font
                                        // Alacritty's size: points at 96 dpi, 4/3 px each (the screen's scale applies to both)
                                        size: Math.round(((Settings.section === 7 ? Settings.termSizes[Settings.fontSizeIndex] : 0) || Settings.termFontSize || 9) * 4 / 3)
                                        Layout.fillWidth: true
                                        Layout.bottomMargin: 4   // 22 in all under the preview
                                    }

                                    RowLayout {
                                        id: codeRow
                                        Layout.fillWidth: true
                                        spacing: 8
                                        UiLabel {
                                            text: "Colours"
                                            color: Theme.fgDim
                                            Layout.preferredWidth: 56
                                            Layout.alignment: Qt.AlignTop
                                            Layout.topMargin: 7
                                        }
                                        // Equal tiles in a grid, as on Appearance: rows that j/k can follow
                                        Grid {
                                            id: codeGrid
                                            Layout.fillWidth: true
                                            spacing: 6
                                            // Measured from the page (the grid's own width follows its tiles): 150 at least
                                            readonly property real room: body.width - 64
                                            columns: Math.max(1, Math.floor((room + spacing) / (150 + spacing)))
                                            onColumnsChanged: Settings.codeColumns = columns
                                            Component.onCompleted: Settings.codeColumns = columns
                                            readonly property real cellW: Math.floor((room - spacing * (columns - 1)) / columns)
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
                                                    picked: false   // the page's ring glides to it (pickRing)
                                                    busy: Settings.busy === "code:" + modelData.id
                                                    onHovered: { Settings.inList = false; Settings.section = 1; Settings.codeIndex = index }
                                                    onClicked: Settings.applyCode(modelData.id)
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        visible: Settings.termFonts.length > 0
                                        Layout.fillWidth: true
                                        spacing: 8
                                        UiLabel {
                                            text: "Font"
                                            color: Theme.fgDim
                                            Layout.preferredWidth: 56
                                            Layout.alignment: Qt.AlignTop
                                            Layout.topMargin: 7
                                        }
                                        Grid {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            columns: codeGrid.columns
                                            onColumnsChanged: Settings.fontColumns = columns
                                            Component.onCompleted: Settings.fontColumns = columns
                                            Repeater {
                                                id: fontRepeater
                                                model: Settings.termFonts
                                                Chip {
                                                    width: codeGrid.cellW
                                                    required property var modelData
                                                    required property int index
                                                    // "Nerd Font" is what the icons note says: the name without it
                                                    text: modelData.family.replace(/ Nerd Font( Mono| Propo)?$/, "")
                                                    family: modelData.family
                                                    note: modelData.nerd ? "with icons" : "no icons"
                                                    current: modelData.family === Settings.termFont
                                                    picked: false   // the page's ring glides to it (pickRing)
                                                    onHovered: { Settings.inList = false; Settings.section = 6; Settings.fontIndex = index }
                                                    onClicked: Settings.setTermFont(modelData.family, Settings.termFontSize || 9)
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        id: fontSizes
                                        visible: Settings.termFonts.length > 0
                                        Layout.fillWidth: true
                                        spacing: 8
                                        UiLabel {
                                            text: "Size"
                                            color: Theme.fgDim
                                            Layout.preferredWidth: 56
                                            Layout.alignment: Qt.AlignTop
                                            Layout.topMargin: 7
                                        }
                                        // A segmented control, as the cursor's size on Appearance
                                        Segmented {
                                            id: sizeSeg
                                            options: Settings.termSizes.map(z => ({ label: String(z), value: z }))
                                            value: Settings.termFontSize
                                            segHeight: 30
                                            fontSize: Theme.fontBody
                                            // the page's ring glides to it (pickRing)
                                            onHovered: i => { if (!Settings.keyboardNav) { Settings.inList = false; Settings.section = 7; Settings.fontSizeIndex = i } }
                                            onChosen: v => Settings.setTermFont(Settings.termFont, v)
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
                                function onFontIndexChanged() { if (Settings.section === 6) page.reveal(fontRepeater.itemAt(Settings.fontIndex)) }
                                function onCursorIndexChanged() { if (Settings.section === 4) page.reveal(cursorRepeater.itemAt(Settings.cursorIndex)) }
                                function onSectionChanged() {
                                    if (Settings.section === 0) page.contentY = 0
                                    else if (Settings.section === 1) page.reveal(codeRepeater.itemAt(Settings.codeIndex))
                                    else if (Settings.section === 2) page.reveal(preview)
                                    else if (Settings.section === 4) page.reveal(cursorRepeater.itemAt(Settings.cursorIndex))
                                    else if (Settings.section === 6) page.reveal(fontRepeater.itemAt(Settings.fontIndex))
                                    else if (Settings.section === 7) page.reveal(fontSizes)
                                    else if (Settings.section === 5) page.reveal(cursorSizes)
                                    else page.reveal(wallRepeater.itemAt(Settings.wallIndex))
                                }
                            }

                            // The keyboard's pick on Appearance and Code & terminal: one ring for the page,
                            // gliding from choice to choice (and from group to group) as the rows' does on the
                            // other pages (OptionsPage), instead of each choice ringing itself. Placed by hand,
                            // so a resize moves it at once.
                            Rectangle {
                                id: pickRing
                                parent: page.contentItem
                                z: 5
                                property bool shown: false
                                property bool glide: false
                                opacity: shown ? 1 : 0
                                visible: opacity > 0
                                color: Qt.rgba(1, 1, 1, 0.05)
                                border.width: Theme.focusWidth
                                border.color: Theme.focusRing
                                Behavior on opacity { NumberAnimation { duration: Theme.motionQuick } }
                                Behavior on x { enabled: pickRing.glide; SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                                Behavior on y { enabled: pickRing.glide; SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                                Behavior on width { enabled: pickRing.glide; SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                                Behavior on height { enabled: pickRing.glide; SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                                // What the keyboard is on, how much of it to ring (a theme or cursor card: its
                                // picture, not its name) and the ring's corners
                                function target() {
                                    if (Settings.inList) return null
                                    const seg = (sg, i) => ({ item: sg.segmentAt(i), r: sg.radius - sg.inset })
                                    const card = (it, h) => ({ item: it, h: h, r: Theme.radiusLarge })
                                    if (Settings.pageId === "appearance") {
                                        if (Settings.section === 0) return card(themeRepeater.itemAt(Settings.themeIndex), 80)
                                        if (Settings.section === 3) return card(wallRepeater.itemAt(Settings.wallIndex))
                                        if (Settings.section === 4) return card(cursorRepeater.itemAt(Settings.cursorIndex), 80)
                                        if (Settings.section === 5) return seg(cursorSizeSeg, Settings.cursorSizeIndex)
                                    } else if (Settings.pageId === "code") {
                                        if (Settings.section === 1) return { item: codeRepeater.itemAt(Settings.codeIndex), r: Theme.radiusMedium }
                                        if (Settings.section === 6) return { item: fontRepeater.itemAt(Settings.fontIndex), r: Theme.radiusMedium }
                                        if (Settings.section === 7) return seg(sizeSeg, Settings.fontSizeIndex)
                                    }
                                    return null
                                }
                                function place(glide) {
                                    const t = target()
                                    shown = !!t?.item && page.visible
                                    if (!shown) return
                                    const p = t.item.mapToItem(page.contentItem, 0, 0)
                                    radius = t.r
                                    pickRing.glide = glide && visible
                                    x = p.x; y = p.y; width = t.item.width; height = t.h ?? t.item.height
                                    pickRing.glide = false
                                }
                                Connections {
                                    target: Settings
                                    function onCodeIndexChanged() { pickRing.place(true) }
                                    function onThemeIndexChanged() { pickRing.place(true) }
                                    function onWallIndexChanged() { pickRing.place(true) }
                                    function onCursorIndexChanged() { pickRing.place(true) }
                                    function onCursorSizeIndexChanged() { pickRing.place(true) }
                                    function onFontIndexChanged() { pickRing.place(true) }
                                    function onFontSizeIndexChanged() { pickRing.place(true) }
                                    function onSectionChanged() { pickRing.place(true) }
                                    function onInListChanged() { pickRing.place(false) }
                                    function onPageIdChanged() { Qt.callLater(pickRing.place, false) }
                                }
                                Connections {
                                    target: page
                                    function onWidthChanged() { Qt.callLater(pickRing.place, false) }
                                    function onContentHeightChanged() { Qt.callLater(pickRing.place, false) }   // wallpapers coming in
                                    function onVisibleChanged() { if (page.visible) Qt.callLater(pickRing.place, false) }
                                }
                            }
                        }
                    }
                }
            }

            // Cropping a profile picture, over the whole window (picking one on the Profile page)
            AvatarCrop {}
        }
    }
}
