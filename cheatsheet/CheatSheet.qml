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

        WlrLayershell.namespace: "islet-shortcuts"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // Dim backdrop; click anywhere outside the panel to close.
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.island, 0.55)   // the same dim as the gadgets' backdrop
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
            scale: Theme.enterScale
            Component.onCompleted: { opacity = 1; scale = 1 }
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }

            Rectangle {
                id: panel
                anchors.centerIn: parent
                width: Math.min(parent.width - 80, grid.implicitWidth + 44)
                height: Math.min(parent.height - 80, col.implicitHeight + 40)
                radius: Theme.radiusPanel
                color: Theme.island   // solid, like the island and every other surface
                clip: true
                MouseArea { anchors.fill: parent }   // don't close when clicking the panel

                ColumnLayout {
                    id: col
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Keyboard shortcuts"; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
                        Item { Layout.fillWidth: true }
                        KeyHints { hints: [["Esc", "close"]]; font.pixelSize: Theme.fontSmall }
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
                                    font.pixelSize: Theme.fontLabel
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
                                            color: Theme.fgSoft
                                            font.pixelSize: Theme.fontLabel
                                        }
                                        Row {
                                            spacing: 3
                                            Repeater {
                                                model: modelData.keys
                                                Rectangle {
                                                    required property string modelData
                                                    implicitWidth: keyLabel.implicitWidth + 10
                                                    implicitHeight: 17
                                                    radius: Theme.radiusSmall
                                                    color: Theme.surface
                                                    border.width: 1
                                                    border.color: Theme.hairline
                                                    Label {
                                                        id: keyLabel
                                                        anchors.centerIn: parent
                                                        text: parent.modelData
                                                        font.pixelSize: Theme.fontCaption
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
