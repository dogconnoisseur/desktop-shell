import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// The island as a search box. Keys: type to search, arrows/Tab or Ctrl+h/j/k/l (Ctrl+n/p) to
// select, Enter to launch (or copy a calculation), Esc to close.
View {
    id: v
    readonly property int rowH: 46
    readonly property int count: Launcher.browsing ? 0 : Launcher.results.length
    // The app grid when nothing is typed: 4 rows show, the rest scroll
    readonly property int cellW: Math.floor((wantW - 28) / Launcher.gridColumns)
    readonly property int cellH: 92
    readonly property int gridRows: Launcher.browsing ? Math.min(4, Math.ceil(Launcher.results.length / Launcher.gridColumns)) : 0
    wantW: 520
    cornerRadius: 24
    // header + rows + 7px above the list + 14px below it
    wantH: 52 + (count > 0 ? count * rowH + 21 : 0) + (gridRows > 0 ? gridRows * cellH + 21 : 0)

    // Show what the launcher already holds (empty after show(), "log out" from SUPER+M)
    onShownChanged: if (shown) { input.text = Launcher.query; input.cursorPosition = input.text.length; input.forceActiveFocus() }
    Connections {
        target: Launcher
        function onTyped(text) { input.text = text; input.cursorPosition = text.length }
    }

    // ---- search field ----
    RowLayout {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 52
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        spacing: 12

        Icon { size: Theme.iconLarge; text: Theme.icons.search; color: Theme.fgDim }

        TextInput {
            id: input
            Layout.fillWidth: true
            onTextChanged: { if (text === Launcher.query) return; Launcher.query = text; Launcher.selected = 0 }
            color: Theme.fg
            selectionColor: Theme.accent
            selectedTextColor: Theme.onAccent
            font.family: Theme.font
            font.pixelSize: Theme.fontTitle
            clip: true

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: Launcher.pinning ? "Pick an app to put on the desktop" : "Search, or pick an app"
                color: Theme.fgDim
                font.pixelSize: Theme.fontTitle
            }

            Keys.onEscapePressed: Launcher.esc()
            // Vim-style, as in Telescope/fzf: Ctrl+j/k (or n/p) down/up, Ctrl+h/l left/right in the grid
            Keys.onPressed: event => {
                if (!(event.modifiers & Qt.ControlModifier)) return
                const dir = ({ [Qt.Key_J]: [0, 1], [Qt.Key_N]: [0, 1], [Qt.Key_K]: [0, -1], [Qt.Key_P]: [0, -1],
                               [Qt.Key_H]: [-1, 0], [Qt.Key_L]: [1, 0] })[event.key]
                if (!dir) return
                if (Launcher.browsing) Launcher.moveGrid(dir[0], dir[1])
                else if (dir[1]) Launcher.move(dir[1])
                event.accepted = true
            }
            Keys.onReturnPressed: Launcher.activate()
            Keys.onEnterPressed: Launcher.activate()
            Keys.onUpPressed: Launcher.browsing ? Launcher.moveGrid(0, -1) : Launcher.move(-1)
            Keys.onDownPressed: Launcher.browsing ? Launcher.moveGrid(0, 1) : Launcher.move(1)
            // Left/right move in the grid (there's no text to move the cursor through)
            Keys.onLeftPressed: event => { if (Launcher.browsing) Launcher.moveGrid(-1, 0); else event.accepted = false }
            Keys.onRightPressed: event => { if (Launcher.browsing) Launcher.moveGrid(1, 0); else event.accepted = false }
            Keys.onTabPressed: Launcher.move(1)
            Keys.onBacktabPressed: Launcher.move(-1)
            Keys.onDeletePressed: event => {
                if ((Launcher.mode === "clip" || Launcher.mode === "note") && input.cursorPosition === input.text.length) Launcher.removeSelected()
                else event.accepted = false
            }
        }
    }

    Rectangle {
        visible: v.count > 0 || v.gridRows > 0
        anchors { top: header.bottom; left: parent.left; right: parent.right; leftMargin: 20; rightMargin: 20 }
        height: 1
        color: Theme.hairline
    }

    // ---- results ----
    // The selection: slides to the selected row instead of jumping
    Item {
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 7; leftMargin: 14; rightMargin: 14 }
        visible: v.count > 0
        Rectangle {
            width: parent.width
            height: v.rowH
            radius: Theme.radiusLarge
            y: Launcher.selected * v.rowH
            color: Theme.selected
            Behavior on y { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        }
    }
    Column {
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 7; leftMargin: 14; rightMargin: 14 }

        Repeater {
            model: Launcher.browsing ? [] : Launcher.results

            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool isCalc: modelData.kind === "calc"
                readonly property bool isApp: modelData.kind === "app"
                readonly property bool isClip: modelData.kind === "clip"
                readonly property bool isWindow: modelData.kind === "window"
                readonly property bool isCmd: modelData.kind === "cmd"
                readonly property bool confirming: isCmd && Launcher.confirming === modelData.cmd.id
                readonly property bool isEmoji: modelData.kind === "emoji"
                readonly property bool isNote: modelData.kind === "note"
                readonly property bool isImage: isClip && modelData.clip.text.startsWith("[[ binary data")
                readonly property bool current: index === Launcher.selected

                width: parent.width
                height: v.rowH
                radius: Theme.radiusLarge
                color: !current && mouse.containsMouse ? Theme.hover : "transparent"   // the selection slides behind

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 14
                    spacing: 12

                    // App icon, or "=" for a calculation
                    Item {
                        implicitWidth: 30
                        implicitHeight: 30
                        readonly property string iconSrc: row.isApp ? Quickshell.iconPath(row.modelData.app.icon ?? "", true)
                            : row.isWindow ? Quickshell.iconPath(row.modelData.win.icon ?? "", true) : ""
                        IconImage {
                            anchors.fill: parent
                            implicitSize: 30      // its size from the start, so the icon is never drawn at a stray size
                            visible: parent.iconSrc !== ""
                            source: parent.iconSrc
                        }
                        // App without an icon in your theme
                        Icon {
                            anchors.centerIn: parent
                            visible: !row.isCalc && !row.isEmoji && !row.isCmd && parent.iconSrc === ""
                            text: row.isImage ? Theme.icons.image : row.isClip ? Theme.icons.clipboard
                                : row.isNote ? (row.modelData.add ? Theme.icons.plus : Theme.icons.pencil) : Theme.icons.app
                            size: Theme.iconXLarge
                            color: Theme.icon
                        }
                        // Calculator and commands: a dark glyph on a light-lavender square
                        Rectangle {
                            anchors.fill: parent
                            visible: row.isCalc
                            radius: Theme.radiusMedium
                            color: Theme.accentLight
                            Label {
                                anchors.centerIn: parent
                                text: "="
                                color: Theme.ink
                                font.pixelSize: Theme.iconLarge
                                font.weight: Font.Bold
                            }
                        }
                        // Command (power, shortcuts, …): red while asking to confirm
                        Rectangle {
                            anchors.fill: parent
                            visible: row.isCmd
                            radius: Theme.radiusMedium
                            color: row.confirming ? Theme.red : Theme.accentLight
                            Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                            Icon {
                                anchors.centerIn: parent
                                size: Theme.iconLarge
                                text: row.isCmd ? Theme.icons[row.modelData.cmd.icon] : ""
                                color: row.confirming ? "white" : Theme.ink   // near-black, the island's own tone
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: row.isEmoji
                            text: row.isEmoji ? row.modelData.char : ""
                            font.family: Theme.emojiFont
                            font.pixelSize: Theme.iconXLarge
                        }
                    }

                    Label {
                        // Takes the spare width when there's no description, so it stays left-aligned
                        // Takes the spare width when there's no description (or for a window title, which
                        // can be long and should shrink before the app name does), so it stays left-aligned
                        Layout.fillWidth: subtitle.text === "" || row.isWindow
                        Layout.maximumWidth: subtitle.text === "" || row.isWindow ? 2000 : 380
                        text: row.isCalc ? row.modelData.value
                            : row.isClip ? (row.isImage ? "Image" : row.modelData.clip.text.replace(/\s+/g, " ").trim())
                            : row.isNote ? row.modelData.text
                            : row.isEmoji ? row.modelData.name
                            : row.isWindow ? row.modelData.win.title
                            : row.isCmd ? row.modelData.cmd.name
                            : row.modelData.app.name
                        font.pixelSize: row.isCalc ? Theme.fontTitle : Theme.fontBody
                        font.weight: row.current && !row.isClip ? Font.DemiBold : Font.Normal
                    }
                    Label {
                        id: subtitle
                        Layout.fillWidth: !row.isWindow
                        // An emoticon hint like "xd" never gets squeezed out by a long name
                        Layout.minimumWidth: row.isEmoji || row.isWindow ? Math.min(implicitWidth, 160) : 0
                        visible: text !== ""
                        text: row.isCalc ? "Enter to copy"
                            : row.isClip ? (row.isImage ? row.modelData.clip.text.replace(/^\[\[ binary data |\]\]$/g, "") : "")
                            : row.isEmoji ? (row.modelData.alias ?? "")
                            : row.isNote ? (row.modelData.add ? "Add as a note" : row.current ? "↵ copy  ·  Del remove" : "")
                            : row.isWindow ? row.modelData.win.app + (row.modelData.win.workspace ? "  ·  " + row.modelData.win.workspace : "")
                            : row.isCmd ? (row.confirming ? "Press Enter again to " + row.modelData.cmd.name.toLowerCase() : row.modelData.cmd.desc)
                            : (row.modelData.app.genericName || row.modelData.app.comment || "")
                        color: row.confirming ? Theme.red : Theme.fgDim
                        font.pixelSize: Theme.fontLabel
                    }
                    Label {
                        visible: row.current
                        text: "↵"
                        color: Theme.fgDim
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => e.button === Qt.RightButton ? Launcher.pin(row.index) : Launcher.activate(row.index)
                    onEntered: Launcher.selected = row.index
                }
            }
        }
    }

    // ---- every app, as a grid (nothing typed) ----
    GridView {
        id: grid
        TouchpadMomentum {}   // touchpad swipes coast on
        visible: Launcher.browsing
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 7; leftMargin: 14; rightMargin: 14 }
        height: v.gridRows * v.cellH
        clip: true
        cellWidth: v.cellW
        cellHeight: v.cellH
        model: Launcher.browsing ? Launcher.results : []
        currentIndex: Launcher.selected
        highlightFollowsCurrentItem: false
        // The selection: slides to the selected app instead of jumping
        highlight: Rectangle {
            width: v.cellW
            height: v.cellH
            radius: Theme.radiusLarge
            x: grid.currentItem?.x ?? 0
            y: grid.currentItem?.y ?? 0
            color: Theme.selected
            Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
            Behavior on y { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        }
        boundsBehavior: Flickable.StopAtBounds
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
        onModelChanged: positionViewAtBeginning()

        delegate: Rectangle {
            id: cell
            required property var modelData
            required property int index
            readonly property bool current: index === Launcher.selected
            width: v.cellW
            height: v.cellH
            radius: Theme.radiusLarge
            color: !current && cellMouse.containsMouse ? Theme.hover : "transparent"   // the selection slides behind

            Column {
                anchors.centerIn: parent
                width: parent.width - 10
                spacing: 6
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 44; height: 44
                    readonly property string iconSrc: Quickshell.iconPath(cell.modelData.app.icon ?? "", true)
                    IconImage { anchors.fill: parent; implicitSize: 44; visible: parent.iconSrc !== ""; source: parent.iconSrc }
                    Icon { anchors.centerIn: parent; visible: parent.iconSrc === ""; text: Theme.icons.app; size: 34; color: Theme.fgDim }
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.modelData.app.name
                    font.pixelSize: Theme.fontSmall
                    font.weight: cell.current ? Font.DemiBold : Font.Normal
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                id: cellMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: e => e.button === Qt.RightButton ? Launcher.pin(cell.index) : Launcher.activate(cell.index)
                onEntered: Launcher.selected = cell.index
            }
        }
    }
}
