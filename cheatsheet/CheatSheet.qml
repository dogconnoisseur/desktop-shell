import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.components

// Full-screen overlay with the shortcut table, on the focused monitor.
// Only exists while open, so it never holds keyboard focus otherwise.
LazyLoader {
    active: Shortcuts.open

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "deskshell-shortcuts"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // Dim backdrop; click anywhere outside the panel to close.
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.25)
            opacity: content.opacity
            MouseArea { anchors.fill: parent; onClicked: Shortcuts.open = false }
        }

        Item {
            id: content
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Shortcuts.open = false
            Keys.onPressed: e => { if (e.key === Qt.Key_Slash || e.key === Qt.Key_Question) Shortcuts.open = false }

            opacity: 0
            scale: 0.96
            Component.onCompleted: { opacity = 1; scale = 1 }
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            Rectangle {
                id: panel
                anchors.centerIn: parent
                width: Math.min(parent.width - 80, grid.implicitWidth + 44)
                height: Math.min(parent.height - 80, col.implicitHeight + 40)
                radius: 20
                color: Qt.rgba(0.05, 0.05, 0.07, 0.55)   // translucent; the screen behind is blurred
                clip: true
                MouseArea { anchors.fill: parent }   // don't close when clicking the panel

                ColumnLayout {
                    id: col
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Keyboard shortcuts"; font.pixelSize: 15; font.weight: Font.DemiBold }
                        Item { Layout.fillWidth: true }
                        Label { text: "Esc to close"; color: Theme.fgDim; font.pixelSize: Theme.fontSizeSmall }
                    }

                    GridLayout {
                        id: grid
                        columns: win.width > 1100 ? 3 : 2
                        columnSpacing: 24
                        rowSpacing: 14

                        Repeater {
                            model: Shortcuts.groups
                            ColumnLayout {
                                required property var modelData
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: 285
                                spacing: 4

                                Label {
                                    text: modelData.title
                                    color: Theme.accentLight
                                    font.weight: Font.Bold
                                    font.pixelSize: Theme.fontSizeSmall + 1
                                    Layout.bottomMargin: 2
                                }
                                Repeater {
                                    model: modelData.items
                                    RowLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.text
                                            color: Qt.rgba(1, 1, 1, 0.85)
                                            font.pixelSize: Theme.fontSizeSmall + 1
                                        }
                                        Row {
                                            spacing: 3
                                            Repeater {
                                                model: modelData.keys
                                                Rectangle {
                                                    required property string modelData
                                                    implicitWidth: keyLabel.implicitWidth + 10
                                                    implicitHeight: 17
                                                    radius: 5
                                                    color: Qt.rgba(1, 1, 1, 0.10)
                                                    border.width: 1
                                                    border.color: Qt.rgba(1, 1, 1, 0.08)
                                                    Label {
                                                        id: keyLabel
                                                        anchors.centerIn: parent
                                                        text: parent.modelData
                                                        font.pixelSize: Theme.fontSizeSmall - 1
                                                        font.weight: Font.DemiBold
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
            }
        }
    }
}
