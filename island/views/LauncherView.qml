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
                text: "Search apps or calculate…"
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
                        readonly property string iconSrc: row.isCalc ? "" : Quickshell.iconPath(row.modelData.app.icon ?? "", true)
                        IconImage {
                            anchors.fill: parent
                            visible: parent.iconSrc !== ""
                            source: parent.iconSrc
                        }
                        // App without an icon in your theme
                        Icon {
                            anchors.centerIn: parent
                            visible: !row.isCalc && parent.iconSrc === ""
                            text: Theme.icons.app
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
                    }

                    Label {
                        text: row.isCalc ? row.modelData.value : row.modelData.app.name
                        font.pixelSize: row.isCalc ? 16 : Theme.fontSize + 1
                        font.weight: row.current ? Font.DemiBold : Font.Normal
                    }
                    Label {
                        Layout.fillWidth: true
                        text: row.isCalc ? "Enter to copy"
                            : (row.modelData.app.genericName || row.modelData.app.comment || "")
                        color: Theme.fgDim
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
