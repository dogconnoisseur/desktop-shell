import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components
import qs.settings

// The Software app (services/Store.qml): an ordinary window like Settings, tiled by Hyprland.
// Pages down the left (every package, the installed ones, updates), the list beside them; the
// search filters the page (Packages: the AUR's matches join in). Enter shows a package in full.
//   j/k or arrows   move            Enter or l   details       h   back; from the list, the pages
//   i   install     x twice   remove     o   open the app     w   its website
//   /   search      Tab or 1–3   pages    u   update everything, r   check again (Updates)   Esc   back, close
//   In the pages:   j/k   pick one      l, Enter or Esc   back to the list
LazyLoader {
    loading: true

    FloatingWindow {
        id: win
        title: "Software"
        implicitWidth: 960
        implicitHeight: 680
        minimumSize: Qt.size(360, 300)
        readonly property bool compact: width < 760
        // Narrow tile: one pane at a time, as Settings. The page list, or a page (or a package)
        // with a back arrow; Store.inSide (h from the list) says which. Wide: the list beside it.
        readonly property bool single: compact
        readonly property bool showSide: !single || Store.inSide
        readonly property bool showMain: !single || !Store.inSide
        // Switching panes: the page slides in from the right, the list back in from the left
        onShowMainChanged: if (single && showMain) { listPaneIn.run(); detailIn.run() }
        onShowSideChanged: if (single && showSide) sideIn.run()
        // Back (the mouse's back button, Alt+Left): from a package to its page, or from a page to
        // the page list when it's one pane at a time
        function goBack() {
            if (Store.detail) Store.detail = null
            else if (single && !Store.inSide) Store.inSide = true
            content.forceActiveFocus()
        }
        // The page list's width, margins included (the line beside it sits there)
        readonly property real sideMargin: compact ? 10 : 14
        readonly property real sideWidth: 188 + 2 * sideMargin
        // The island's near-black, as Settings; the page list a step lighter
        color: Theme.island
        visible: Store.open
        onVisibleChanged: if (!visible) Store.close(); else content.forceActiveFocus()

        Connections {
            target: Store
            function onIndexChanged() { Store.armed = ""; list.reveal() }
            function onDetailChanged() { Store.armed = ""; detailFlick.contentY = 0 }
            function onNavKey(name) { content.key(name) }
        }

        HoverHandler {
            property point last: Qt.point(-1, -1)
            onPointChanged: {
                const p = point.scenePosition
                if (Math.abs(p.x - last.x) + Math.abs(p.y - last.y) > 2) {
                    if (last.x >= 0) Store.keyboardNav = false
                    last = p
                }
            }
        }

        Item {
            id: content
            anchors.fill: parent
            focus: true

            function key(k) {
                const p = Store.detail ?? Store.current
                Store.keyboardNav = true
                if (Store.inSide) {                    // the page list: j/k pick, l/Enter/Esc back
                    if (k === "j") Store.pageBy(1)
                    else if (k === "k") Store.pageBy(-1)
                    else if (k === "tab" || k === "backtab") Store.pageBy(k === "tab" ? 1 : -1)
                    else if (k === "enter" || k === "esc") Store.inSide = false
                    return
                }
                if (k === "j") { if (Store.detail) detailFlick.scroll(70); else Store.move(1) }
                else if (k === "k") { if (Store.detail) detailFlick.scroll(-70); else Store.move(-1) }
                else if (k === "g") Store.index = 0
                else if (k === "G") Store.index = Store.flat.length - 1
                else if (k === "enter") { if (!Store.detail) Store.showDetail(Store.current); else { const a = Store.action(p); if (a.run) a.run() } }
                else if (k === "back") { if (Store.detail) Store.detail = null; else Store.inSide = true }
                else if (k === "i") { if (p && !Store.state(p)) Store.install(p) }
                else if (k === "x") Store.removeKey(p)
                else if (k === "o") { if (p && Store.state(p) === "installed") Store.openApp(p) }
                else if (k === "w") Store.website(p)
                else if (k === "u") { if (Store.page === "updates" && Store.updates.length) Store.upgradeAll() }
                else if (k === "r") { if (Store.page === "updates") Store.checkUpdates(); else Store.refresh() }
                else if (k === "hide") Store.toggleHideInstalled()
                else if (k === "tab" || k === "backtab") Store.pageBy(k === "tab" ? 1 : -1)
                else if (k === "esc") {
                    if (Store.armed) Store.armed = ""
                    else if (Store.detail) Store.detail = null
                    else if (Store.query) Store.query = ""
                    else Store.close()
                }
            }
            BackGestures { onBack: win.goBack() }
            Keys.onPressed: e => {
                const k = e.key, ctrl = e.modifiers & Qt.ControlModifier, shift = e.modifiers & Qt.ShiftModifier
                if (k === Qt.Key_Back || k === Qt.Key_Left && (e.modifiers & Qt.AltModifier)) { win.goBack(); e.accepted = true; return }
                if (k === Qt.Key_Slash || (ctrl && k === Qt.Key_F)) { search.forceActiveFocus(); e.accepted = true; return }
                if (ctrl && k === Qt.Key_H) { Store.toggleHideInstalled(); e.accepted = true; return }
                const name = k === Qt.Key_J || k === Qt.Key_Down ? "j"
                    : k === Qt.Key_K || k === Qt.Key_Up ? "k"
                    : k === Qt.Key_G ? (shift ? "G" : "g")
                    : k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_L || k === Qt.Key_Right ? "enter"
                    : k === Qt.Key_H || k === Qt.Key_Left || k === Qt.Key_Backspace ? "back"
                    : k === Qt.Key_I ? "i" : k === Qt.Key_X ? "x" : k === Qt.Key_O ? "o" : k === Qt.Key_W ? "w"
                    : k === Qt.Key_U ? "u" : k === Qt.Key_R ? "r"
                    : k === Qt.Key_Tab ? "tab" : k === Qt.Key_Backtab ? "backtab" : k === Qt.Key_Escape ? "esc" : ""
                if (k >= Qt.Key_1 && k < Qt.Key_1 + Store.pages.length) { Store.inSide = false; Store.page = Store.pages[k - Qt.Key_1].id }
                else if (name) key(name)
                else return
                e.accepted = true
            }

            Rectangle { visible: !win.single; width: win.sideWidth; height: parent.height; color: Theme.well }   // the page list's side
            Rectangle { visible: !win.single; x: win.sideWidth; width: 1; height: parent.height; color: Theme.hairline; z: 1 }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // ---- header: the app, the search, what's being installed, close ----
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 56
                    // The app; one pane at a time, on a page, a back arrow to the page list instead of
                    // its icon (a package has its own Back, to its page)
                    readonly property bool back: win.single && !win.showSide && !Store.detail
                    Rectangle {
                        visible: parent.back
                        anchors.fill: titleRow
                        anchors.margins: -6
                        radius: Theme.radiusMedium
                        color: headerBack.containsMouse ? Theme.hover : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                    }
                    Row {
                        id: titleRow
                        x: win.sideMargin + 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: parent.back ? 4 : 9
                        Icon {
                            visible: titleRow.parent.back
                            anchors.verticalCenter: parent.verticalCenter
                            text: Theme.icons.chevronLeft
                            size: Theme.iconLarge
                            color: Theme.fg
                        }
                        // The app's icon from the icon theme, as the launcher shows it
                        Image {
                            visible: !titleRow.parent.back
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24; height: 24
                            source: Quickshell.iconPath("system-software-install", true)
                            sourceSize: Qt.size(48, 48)
                        }
                        UiLabel {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Software"
                            font.pixelSize: Theme.fontBody; font.weight: Font.Bold
                        }
                    }
                    MouseArea {
                        id: headerBack
                        enabled: parent.back
                        anchors.fill: titleRow
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Store.inSide = true; content.forceActiveFocus() }
                    }
                    Row {
                        id: rightRow
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 12
                        UiLabel {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Store.isLoading("search") || Store.isLoading("featured") || Store.isLoading("installed")
                            text: "Loading…"; color: Theme.fgDim; font.pixelSize: Theme.fontSmall
                        }
                        UiLabel {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Store.busy && !win.showSide && !!Store.job
                            text: Store.job ? (Store.job.action === "install" ? "Installing " : "Removing ") + Store.job.title + "…" : ""
                            color: Theme.fgDim; font.pixelSize: Theme.fontSmall
                        }
                        Rectangle {
                            width: 24; height: 24; radius: 12; color: "transparent"
                            Icon { anchors.centerIn: parent; text: Theme.icons.close; size: Theme.iconSmall; color: closeMouse.containsMouse ? Theme.fg : Theme.fgDim }
                            MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.close() }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // ---- pages, and what's being installed ----
                    ColumnLayout {
                        id: sidePane
                        visible: win.showSide
                        SlideIn { id: sideIn; target: sidePane; from: -48 }
                        Layout.preferredWidth: win.single ? -1 : win.sideWidth - 2 * win.sideMargin
                        Layout.maximumWidth: win.single ? Number.POSITIVE_INFINITY : win.sideWidth - 2 * win.sideMargin
                        Layout.minimumWidth: win.single ? 0 : win.sideWidth - 2 * win.sideMargin
                        Layout.fillWidth: win.single
                        Layout.fillHeight: true
                        Layout.margins: win.sideMargin
                        spacing: 4
                        // The pages, under one highlight that glides from page to page, as in Settings
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: storePagesCol.implicitHeight
                            Rectangle {
                                id: storeHighlight
                                // Looked up as each row is made (the Repeater's count comes before them)
                                property Item target: null
                                function find() { target = storePageRepeater.itemAt(Store.pages.findIndex(p => p.id === Store.page)) }
                                Connections { target: Store; function onPageChanged() { storeHighlight.find() } }
                                // In the card, inset in the row and round all round, as the focus on a row
                                readonly property real inset: win.single ? 3 : 0
                                visible: !!target
                                x: target ? target.x + inset : 0
                                y: target ? target.y + inset : 0
                                width: target ? target.width - 2 * inset : 0
                                height: target ? target.height - 2 * inset : 0
                                radius: win.single ? Theme.radiusLarge - inset : Theme.radiusMedium
                                color: Theme.selected
                                // The ring: the keyboard is in the page list
                                border.width: Theme.focusWidth
                                border.color: Store.inSide ? Theme.focusRing : "transparent"
                                Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                                Behavior on y { SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                                Behavior on height { SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }
                            }
                            ColumnLayout {
                                id: storePagesCol
                                width: parent.width
                                spacing: win.single ? 0 : 4   // the grouped card's rows meet
                                Repeater {
                                    id: storePageRepeater
                                    onItemAdded: storeHighlight.find()
                                    model: Store.pages
                                    Rectangle {
                                        id: pageItem
                                        required property var modelData
                                        required property int index
                                        readonly property bool active: Store.page === modelData.id
                                        readonly property int count: modelData.id === "updates" ? (Store.updatesLoaded ? Store.updates.length : Updates.count)
                                                                   : modelData.id === "installed" ? Store.installed.length : 0
                                        // One pane at a time, the list on its own: one grouped card as on iOS, as
                                        // Settings' page list, rows joined by a line, a › on each
                                        readonly property bool cards: win.single
                                        readonly property bool first: index === 0
                                        readonly property bool last: index === Store.pages.length - 1
                                        Layout.fillWidth: true
                                        implicitHeight: cards ? 42 : 36
                                        radius: cards ? 0 : Theme.radiusMedium
                                        topLeftRadius: cards ? (first ? Theme.radiusLarge : 0) : radius
                                        topRightRadius: topLeftRadius
                                        bottomLeftRadius: cards ? (last ? Theme.radiusLarge : 0) : radius
                                        bottomRightRadius: bottomLeftRadius
                                        // The picked page's highlight glides under it (above); this is just the hover
                                        // (and, in the card, the card itself)
                                        color: !active && pageMouse.containsMouse ? Theme.hover : cards ? Theme.well : "transparent"
                                        // The line between two rows of the card: from where the names start
                                        Rectangle {
                                            visible: pageItem.cards && !pageItem.first
                                            x: 40; width: parent.width - x
                                            height: 1
                                            color: Theme.hairline
                                        }
                                        RowLayout {
                                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                            spacing: 10
                                            Icon {
                                                text: Theme.icons[pageItem.modelData.icon]; size: Theme.iconLarge
                                                color: pageItem.active ? Theme.accentLight : Theme.fgDim
                                                Layout.preferredWidth: 20
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                            UiLabel {
                                                text: pageItem.modelData.name
                                                font.weight: pageItem.active ? Font.DemiBold : Font.Normal
                                                Layout.fillWidth: true
                                            }
                                            UiLabel {
                                                visible: pageItem.count > 0
                                                text: pageItem.count
                                                mono: true
                                                color: pageItem.modelData.id === "updates" ? Theme.accentLight : Theme.fgDim
                                                font.pixelSize: Theme.fontSmall
                                            }
                                            // It opens a page
                                            Icon {
                                                visible: pageItem.cards
                                                text: Theme.icons.chevronRight; size: Theme.iconMedium
                                                color: Theme.fgMuted
                                                Layout.rightMargin: 2
                                            }
                                        }
                                        MouseArea {
                                            id: pageMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Store.inSide = false; Store.page = pageItem.modelData.id; content.forceActiveFocus() }
                                        }
                                    }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        // The job under way, and how many wait
                        Rectangle {
                            visible: Store.busy
                            Layout.fillWidth: true
                            implicitHeight: jobCol.implicitHeight + 20
                            radius: Theme.radiusLarge
                            color: Theme.well
                            border.width: 1
                            border.color: Theme.hairline
                            ColumnLayout {
                                id: jobCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                                spacing: 2
                                UiLabel {
                                    Layout.fillWidth: true
                                    text: Store.job ? (Store.job.action === "install" ? "Installing " : "Removing ") + Store.job.title : ""
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                UiLabel {
                                    Layout.fillWidth: true
                                    text: Store.job?.aur ? "In the terminal" : Store.jobLine || "Waiting for your password"
                                    color: Theme.fgDim
                                    font.pixelSize: Theme.fontSmall
                                    elide: Text.ElideRight
                                }
                                UiLabel {
                                    visible: Store.queue.length > 0
                                    text: Store.queue.length + " more waiting"
                                    color: Theme.fgDim
                                    font.pixelSize: Theme.fontSmall
                                }
                            }
                        }
                        // No AppStream catalog: plain package names and no icons for apps not installed
                        Rectangle {
                            visible: !Store.appstream && !Store.busy
                            Layout.fillWidth: true
                            implicitHeight: hintCol.implicitHeight + 20
                            radius: Theme.radiusLarge
                            color: Theme.well
                            border.width: 1
                            border.color: Theme.hairline
                            ColumnLayout {
                                id: hintCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                                spacing: 6
                                UiLabel {
                                    Layout.fillWidth: true
                                    text: "Get app names, icons and screenshots"
                                    font.weight: Font.DemiBold
                                    wrapMode: Text.Wrap
                                }
                                UiLabel {
                                    Layout.fillWidth: true
                                    text: "From Arch's app catalog (archlinux-appstream-data, 21 MB)"
                                    color: Theme.fgDim
                                    font.pixelSize: Theme.fontSmall
                                    wrapMode: Text.Wrap
                                }
                                Rectangle {
                                    implicitWidth: catLabel.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: Theme.radiusMedium
                                    color: catMouse.containsMouse ? Theme.accent : Theme.fill
                                    UiLabel { id: catLabel; anchors.centerIn: parent; text: "Install"; font.pixelSize: Theme.fontLabel; color: catMouse.containsMouse ? Theme.onAccent : Theme.fg }
                                    MouseArea { id: catMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: Store.install({ name: "archlinux-appstream-data", title: "App catalog", repo: "extra" }) }
                                }
                            }
                        }
                    }

                    // ---- the list: built as it scrolls (Packages has every package) ----
                    ColumnLayout {
                        id: listPane
                        visible: !Store.detail && win.showMain
                        SlideIn { id: listPaneIn; target: listPane; from: 48 }
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0
                        readonly property int pad: win.compact ? 14 : 24
                        // The page's title, and how many
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: parent.pad
                            Layout.rightMargin: parent.pad
                            Layout.topMargin: 18
                            Layout.bottomMargin: 10
                            spacing: 6
                            UiLabel {
                                text: Store.pages.find(x => x.id === Store.page)?.name ?? ""
                                font.pixelSize: Theme.fontHeading
                                font.weight: Font.DemiBold
                            }
                          RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            UiLabel {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontLabel
                                readonly property int n: Store.flat.length
                                readonly property string count: n.toLocaleString(Qt.locale(), "f", 0) + (n === 1 ? " package" : " packages")
                                text: Store.page === "packages"
                                    ? (Store.isLoading("all") && !Store.all.length ? "Loading every package…"
                                       : Store.words.length ? count + (Store.isLoading("aur") ? " · searching the AUR…" : Store.aurOffline ? " · the AUR couldn't be reached" : " · the AUR's included")
                                       : count + (Store.hideInstalled ? " not installed" : " in the repos") + " · search to bring in the AUR")
                                    : Store.page === "installed" ? (Store.words.length ? count : count + " you installed yourself, apps first · x twice removes one")
                                    : Store.isLoading("updates") ? "Checking…"
                                    : Store.updates.length ? count + " to update · they install together, in a terminal"
                                    : "Everything's up to date"
                            }
                            // Packages: leave out what's installed (Ctrl+H)
                            Rectangle {
                                visible: Store.page === "packages"
                                implicitWidth: hideRow.implicitWidth + 18
                                implicitHeight: 26
                                radius: Theme.radiusMedium
                                // On: lighter, as a segmented control's choice in use
                                color: Store.hideInstalled ? Theme.surfaceHover : hideMouse.containsMouse ? Theme.hover : Theme.fill
                                Row {
                                    id: hideRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Icon { anchors.verticalCenter: parent.verticalCenter; visible: Store.hideInstalled; text: Theme.icons.check; size: Theme.iconSmall; color: Theme.fg }
                                    UiLabel { anchors.verticalCenter: parent.verticalCenter; text: "Hide installed"; font.pixelSize: Theme.fontSmall; color: Store.hideInstalled ? Theme.fg : Theme.fgDim }
                                    UiLabel { anchors.verticalCenter: parent.verticalCenter; visible: !win.compact; text: "^H"; mono: true; font.pixelSize: Theme.fontCaption; color: Theme.fgDim; opacity: 0.7 }
                                }
                                MouseArea { id: hideMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.toggleHideInstalled() }
                            }
                            // Updates: look again (r); the arrow turns while it checks
                            Rectangle {
                                id: again
                                visible: Store.page === "updates"
                                readonly property bool busy: Store.isLoading("updates")
                                implicitWidth: againRow.implicitWidth + 18
                                implicitHeight: 26
                                radius: Theme.radiusMedium
                                color: againMouse.containsMouse && !busy ? Theme.hover : Theme.fill
                                Row {
                                    id: againRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Icon {
                                        id: spin
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Theme.icons.restart; size: Theme.iconSmall
                                        color: again.busy ? Theme.accentLight : Theme.fgDim
                                        RotationAnimation on rotation { running: again.busy; loops: Animation.Infinite; from: 0; to: 360; duration: 900; onStopped: spin.rotation = 0 }
                                    }
                                    UiLabel { anchors.verticalCenter: parent.verticalCenter; text: "Check again"; font.pixelSize: Theme.fontSmall; color: Theme.fgDim }
                                    UiLabel { anchors.verticalCenter: parent.verticalCenter; visible: !win.compact; text: "r"; mono: true; font.pixelSize: Theme.fontCaption; color: Theme.fgDim; opacity: 0.7 }
                                }
                                MouseArea { id: againMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: again.busy ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: Store.checkUpdates() }
                            }
                          }
                            Rectangle {
                                visible: Store.page === "updates" && Store.updates.length > 0
                                implicitWidth: updLabel.implicitWidth + 24
                                implicitHeight: 30
                                radius: Theme.radiusMedium
                                color: updMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent
                                UiLabel { id: updLabel; anchors.centerIn: parent; text: Updates.upgrading ? "Updating…" : "Update everything  (u)"; color: Theme.onAccent; font.weight: Font.DemiBold; font.pixelSize: Theme.fontLabel }
                                MouseArea { id: updMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.upgradeAll() }
                            }
                        }
                        ListView {
                            id: list
                            TouchpadMomentum {}   // touchpad swipes coast on
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.leftMargin: parent.pad
                            Layout.rightMargin: parent.pad
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: Store.flat
                            currentIndex: Store.index
                            highlightFollowsCurrentItem: false
                            cacheBuffer: 600
                            ScrollThumb { flick: list }
                            function reveal() { if (Store.keyboardNav) positionViewAtIndex(Store.index, ListView.Contain) }
                            onModelChanged: positionViewAtBeginning()
                            delegate: PackageRow {
                                required property var modelData
                                required property int index
                                width: list.width - 12
                                pkg: modelData
                                at: index
                                first: index === 0
                                compact: win.compact
                            }
                        }
                        Rectangle {
                            id: searchBox
                            // Under the list, as in fzf: type and the list above narrows
                            Layout.fillWidth: true
                            Layout.leftMargin: parent.pad
                            Layout.rightMargin: parent.pad
                            Layout.topMargin: 8
                            Layout.bottomMargin: 10
                            implicitHeight: 32
                            radius: Theme.radiusMedium
                            color: search.activeFocus ? Theme.surface : searchMouse.containsMouse ? Theme.hover : Theme.fill
                            border.width: search.activeFocus ? Theme.focusWidth : 0
                            border.color: Theme.focusRing
                            Icon {
                                id: searchIcon
                                anchors { left: parent.left; leftMargin: 11; verticalCenter: parent.verticalCenter }
                                text: Theme.icons.search; size: Theme.iconMedium
                                color: search.activeFocus ? Theme.accentLight : Theme.fgDim
                            }
                            TextInput {
                                id: search
                                anchors { left: searchIcon.right; leftMargin: 8; right: matchCount.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                font.family: Theme.uiFont
                                font.pixelSize: Theme.fontBody + Theme.uiFontBump
                                color: Theme.fg
                                selectionColor: Theme.textSelection
                                clip: true
                                text: Store.query
                                onTextEdited: Store.query = text
                                Keys.onPressed: e => {
                                    const k = e.key, ctrl = e.modifiers & Qt.ControlModifier
                                    if (ctrl && k === Qt.Key_H) Store.toggleHideInstalled()
                                    else if (k === Qt.Key_Escape) { if (Store.query) Store.query = ""; else content.forceActiveFocus() }
                                    // As in fzf: arrows (or Ctrl+j/k) move the list while you type, Enter opens the picked one
                                    else if (k === Qt.Key_Down || (ctrl && (k === Qt.Key_J || k === Qt.Key_N))) { Store.keyboardNav = true; Store.move(1) }
                                    else if (k === Qt.Key_Up || (ctrl && (k === Qt.Key_K || k === Qt.Key_P))) { Store.keyboardNav = true; Store.move(-1) }
                                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) { Store.keyboardNav = true; content.forceActiveFocus(); Store.showDetail(Store.current) }
                                    else if (k === Qt.Key_Tab) { Store.keyboardNav = true; content.forceActiveFocus() }
                                    else return
                                    e.accepted = true
                                }
                                Text {
                                    visible: !search.text
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Store.page === "packages" ? "Search packages, the AUR too" : "Search " + Store.page
                                    font: search.font
                                    color: Theme.fgDim
                                }
                            }
                            // How many match, of how many: 8/15618 (and "/" to get here, while it's empty)
                            UiLabel {
                                id: matchCount
                                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                mono: true
                                font.pixelSize: Theme.fontSmall
                                color: Theme.fgDim
                                text: Store.words.length ? Store.flat.length + "/" + (Store.base.length + Store.aurResults.length)
                                    : search.activeFocus ? String(Store.base.length) : "/"
                            }
                            MouseArea {
                                id: searchMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.IBeamCursor
                                onClicked: search.forceActiveFocus()
                            }
                        }
                    }

                    // ---- one package in full ----
                    Flickable {
                        id: detailFlick
                        TouchpadMomentum {}   // touchpad swipes coast on
                        SlideIn { id: detailIn; target: detailFlick; from: 48 }
                        visible: !!Store.detail && win.showMain
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: detailBody.implicitHeight + 48
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollThumb { flick: detailFlick }
                        function scroll(dy) { contentY = Math.max(0, Math.min(contentHeight - height, contentY + dy)) }
                        readonly property var p: Store.detail ?? ({})
                        readonly property var act: Store.action(p)

                        ColumnLayout {
                            id: detailBody
                            readonly property int pad: win.compact ? 16 : 30
                            x: pad; y: 16
                            width: detailFlick.width - pad * 2
                            spacing: 12

                            // Back
                            Item {
                              implicitWidth: backRow.implicitWidth
                              implicitHeight: backRow.implicitHeight
                              Row {
                                id: backRow
                                spacing: 4
                                Icon { anchors.verticalCenter: parent.verticalCenter; text: Theme.icons.chevronLeft; size: Theme.iconMedium; color: backMouse.containsMouse ? Theme.fg : Theme.fgDim }
                                UiLabel { anchors.verticalCenter: parent.verticalCenter; text: "Back"; color: backMouse.containsMouse ? Theme.fg : Theme.fgDim; font.pixelSize: Theme.fontLabel }
                              }
                                MouseArea { id: backMouse; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.detail = null }
                            }

                            RowLayout {
                                spacing: 18
                                Layout.fillWidth: true
                                PackageIcon { pkg: detailFlick.p; size: 72; Layout.alignment: Qt.AlignTop }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    UiLabel {
                                        text: detailFlick.p.title || detailFlick.p.name || ""
                                        font.pixelSize: Theme.fontHeading + 4
                                        font.weight: Font.Bold
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    UiLabel {
                                        text: detailFlick.p.desc ?? ""
                                        color: Theme.fgDim
                                        wrapMode: Text.Wrap
                                        Layout.fillWidth: true
                                    }
                                    UiLabel {
                                        visible: !!detailFlick.p.developer
                                        text: "By " + (detailFlick.p.developer ?? "")
                                        color: Theme.fgDim
                                        font.pixelSize: Theme.fontSmall
                                    }
                                    // Buttons: the main one (Install, Open…), Remove, the website
                                    Row {
                                        Layout.topMargin: 8
                                        spacing: 8
                                        StoreButton {
                                            label: detailFlick.act.label
                                            accent: !!detailFlick.act.accent || detailFlick.act.label === "Open"
                                            dim: !!detailFlick.act.busy || !!detailFlick.act.dim
                                            onClicked: if (detailFlick.act.run) detailFlick.act.run()
                                            hint: detailFlick.act.label === "Open" ? "o" : detailFlick.act.accent ? "i" : ""
                                        }
                                        StoreButton {
                                            visible: Store.state(detailFlick.p) === "installed"
                                            label: Store.armed === detailFlick.p.name ? "Sure? Remove" : "Remove"
                                            danger: true
                                            armedState: Store.armed === detailFlick.p.name
                                            hint: "x"
                                            onClicked: Store.removeKey(detailFlick.p)
                                        }
                                        StoreButton {
                                            visible: !!(detailFlick.p.homepage || detailFlick.p.url)
                                            label: "Website"
                                            hint: "w"
                                            onClicked: Store.website(detailFlick.p)
                                        }
                                    }
                                }
                            }

                            // The AUR: built on this computer from a script anyone can submit
                            Rectangle {
                                visible: detailFlick.p.repo === "aur" && !detailFlick.p.installed
                                Layout.fillWidth: true
                                implicitHeight: aurNote.implicitHeight + 20
                                radius: Theme.radiusMedium
                                color: Qt.alpha(Theme.warning, 0.12)
                                UiLabel {
                                    id: aurNote
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
                                    wrapMode: Text.Wrap
                                    font.pixelSize: Theme.fontLabel
                                    color: Theme.warning
                                    text: "From the AUR: built here from a script its users wrote, not checked by Arch. yay opens in a terminal, where you can read the script before it builds."
                                        + (detailFlick.p.outOfDate ? " Marked out of date." : "")
                                }
                            }

                            // Facts, as chips
                            Flow {
                                Layout.fillWidth: true
                                spacing: 6
                                Repeater {
                                    model: [
                                        detailFlick.p.repo === "aur" ? "AUR" : detailFlick.p.repo ? "Arch · " + detailFlick.p.repo : "",
                                        detailFlick.p.installed && detailFlick.p.installed !== detailFlick.p.version ? "Installed " + detailFlick.p.installed + " · new " + detailFlick.p.version
                                            : detailFlick.p.version ? "Version " + detailFlick.p.version : "",
                                        detailFlick.p.size ? Store.sizeText(detailFlick.p.size) + (detailFlick.p.installed ? " installed" : " once installed") : "",
                                        detailFlick.p.download && !detailFlick.p.installed ? Store.sizeText(detailFlick.p.download) + " download" : "",
                                        detailFlick.p.licenses && detailFlick.p.licenses !== "None" ? detailFlick.p.licenses : "",
                                        detailFlick.p.votes !== undefined ? detailFlick.p.votes + " votes" : "",
                                        detailFlick.p.maintainer ? "Maintained by " + detailFlick.p.maintainer : "",
                                        detailFlick.p.packager ? "Packaged by " + detailFlick.p.packager : ""
                                    ].filter(t => t)
                                    Rectangle {
                                        required property string modelData
                                        implicitWidth: chipText.implicitWidth + 16
                                        implicitHeight: 24
                                        radius: 12
                                        color: Theme.fill
                                        UiLabel { id: chipText; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Theme.fontSmall; color: Theme.fgDim }
                                    }
                                }
                            }

                            // A screenshot (AppStream), from the app's own site
                            Rectangle {
                                visible: !!detailFlick.p.shot && shot.status !== Image.Error
                                Layout.fillWidth: true
                                Layout.preferredHeight: visible ? Math.min(420, width * (shot.implicitHeight > 0 ? shot.implicitHeight / shot.implicitWidth : 0.6)) : 0
                                radius: Theme.radiusLarge
                                color: Theme.well
                                clip: true
                                Image {
                                    id: shot
                                    anchors.fill: parent
                                    source: detailFlick.p.shot ?? ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    sourceSize.width: 1200
                                }
                                UiLabel { anchors.centerIn: parent; visible: shot.status === Image.Loading; text: "Loading the screenshot…"; color: Theme.fgDim; font.pixelSize: Theme.fontSmall }
                            }

                            UiLabel {
                                visible: !!detailFlick.p.about
                                text: detailFlick.p.about ?? ""
                                wrapMode: Text.Wrap
                                lineHeight: 1.15
                                Layout.fillWidth: true
                            }
                            UiLabel {
                                visible: Store.detailLoading
                                text: "Loading details…"
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontLabel
                            }

                            // What it needs: click one to see it
                            UiLabel {
                                visible: (detailFlick.p.depends ?? []).length > 0
                                text: "Needs"
                                color: Theme.fgDim
                                font.weight: Font.DemiBold
                                font.pixelSize: Theme.fontSmall
                                Layout.topMargin: 6
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 6
                                Repeater {
                                    model: detailFlick.p.depends ?? []
                                    Rectangle {
                                        required property string modelData
                                        implicitWidth: depText.implicitWidth + 16
                                        implicitHeight: 24
                                        radius: 12
                                        color: depMouse.containsMouse ? Theme.hover : Theme.fill
                                        UiLabel { id: depText; anchors.centerIn: parent; text: parent.modelData; mono: true; font.pixelSize: Theme.fontSmall; color: Theme.fgDim }
                                        MouseArea { id: depMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: Store.showDetail({ name: parent.modelData, title: "", desc: "", repo: "", icon: "" }) }
                                    }
                                }
                            }
                        }
                    }
                }

                // Keys, along the bottom
                UiLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: win.sideWidth + 24
                    Layout.bottomMargin: 10
                    visible: !win.compact
                    text: Store.detail ? "Enter  main button    x  remove    w  website    h  back"
                        : Store.inSide ? "j/k  pick a page    l  back to the list"
                        : "j/k  move    Enter  details    i  install    o  open    x  remove    /  search    h  pages"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                    elide: Text.ElideRight
                }
            }
        }

    }
}
