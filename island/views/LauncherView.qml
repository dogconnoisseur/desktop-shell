import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// The island as a search box. Keys: type to search, Up/Down/Tab to select,
// Enter to launch (or copy a calculation), Esc to close.
View {
    id: v
    readonly property int rowH: 42
    readonly property int count: Launcher.results.length
    wantW: 520
    cornerRadius: 24
    // header + rows + 7px above the list + 14px below it
    wantH: 52 + (count > 0 ? count * rowH + 21 : 0)

    onShownChanged: if (shown) { input.text = ""; input.forceActiveFocus() }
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

        Icon { size: 17; text: Theme.icons.search; color: Theme.fgDim }

        TextInput {
            id: input
            Layout.fillWidth: true
            onTextChanged: { Launcher.query = text; Launcher.selected = 0 }
            color: Theme.fg
            selectionColor: Theme.accent
            selectedTextColor: "white"
            font.family: Theme.font
            font.pixelSize: 16
            clip: true

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: "Search"
                color: Theme.fgDim
                font.pixelSize: 16
            }

            Keys.onEscapePressed: Launcher.close()
            Keys.onReturnPressed: Launcher.activate()
            Keys.onEnterPressed: Launcher.activate()
            Keys.onUpPressed: Launcher.move(-1)
            Keys.onDownPressed: Launcher.move(1)
            Keys.onTabPressed: Launcher.move(1)
            Keys.onBacktabPressed: Launcher.move(-1)
            Keys.onDeletePressed: event => {
                if (Launcher.mode === "clip" && input.cursorPosition === input.text.length) Launcher.removeSelected()
                else event.accepted = false
            }
        }
    }

    Rectangle {
        visible: v.count > 0
        anchors { top: header.bottom; left: parent.left; right: parent.right; leftMargin: 20; rightMargin: 20 }
        height: 1
        color: Qt.rgba(1, 1, 1, 0.08)
    }

    // ---- results ----
    Column {
        anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 7; leftMargin: 14; rightMargin: 14 }

        Repeater {
            model: Launcher.results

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
                readonly property bool isImage: isClip && modelData.clip.text.startsWith("[[ binary data")
                readonly property bool current: index === Launcher.selected

                width: parent.width
                height: v.rowH
                radius: 12
                color: current ? Qt.rgba(1, 1, 1, 0.12) : mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 14
                    spacing: 12

                    // App icon, or "=" for a calculation
                    Item {
                        implicitWidth: 26
                        implicitHeight: 26
                        readonly property string iconSrc: row.isApp ? Quickshell.iconPath(row.modelData.app.icon ?? "", true)
                            : row.isWindow ? Quickshell.iconPath(row.modelData.win.icon ?? "", true) : ""
                        IconImage {
                            anchors.fill: parent
                            visible: parent.iconSrc !== ""
                            source: parent.iconSrc
                        }
                        // App without an icon in your theme
                        Icon {
                            anchors.centerIn: parent
                            visible: !row.isCalc && !row.isEmoji && !row.isCmd && parent.iconSrc === ""
                            text: row.isImage ? Theme.icons.image : row.isClip ? Theme.icons.clipboard : Theme.icons.app
                            size: 20
                            color: Theme.fgDim
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: row.isCalc
                            radius: 8
                            color: Qt.alpha(Theme.accent, 0.3)
                            Label { anchors.centerIn: parent; text: "="; font.pixelSize: 16; font.weight: Font.Bold }
                        }
                        // Power command: glyph on a tinted square (red while asking to confirm)
                        Rectangle {
                            anchors.fill: parent
                            visible: row.isCmd
                            radius: 8
                            color: row.confirming ? Qt.alpha(Theme.red, 0.35) : Qt.alpha(Theme.accent, 0.3)
                            Icon {
                                anchors.centerIn: parent
                                size: 15
                                text: row.isCmd ? Theme.icons[row.modelData.cmd.icon] : ""
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: row.isEmoji
                            text: row.isEmoji ? row.modelData.char : ""
                            font.family: Theme.emojiFont
                            font.pixelSize: 21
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
                            : row.isEmoji ? row.modelData.name
                            : row.isWindow ? row.modelData.win.title
                            : row.isCmd ? row.modelData.cmd.name
                            : row.modelData.app.name
                        font.pixelSize: row.isCalc ? 16 : Theme.fontSize + 1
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
                            : row.isWindow ? row.modelData.win.app + (row.modelData.win.workspace ? "  ·  " + row.modelData.win.workspace : "")
                            : row.isCmd ? (row.confirming ? "Press Enter again to " + row.modelData.cmd.name.toLowerCase() : row.modelData.cmd.desc)
                            : (row.modelData.app.genericName || row.modelData.app.comment || "")
                        color: row.confirming ? Theme.red : Theme.fgDim
                        font.pixelSize: Theme.fontSizeSmall + 1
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
                    onClicked: Launcher.activate(row.index)
                    onEntered: Launcher.selected = row.index
                }
            }
        }
    }
}
