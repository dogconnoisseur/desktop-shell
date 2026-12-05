import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Claude Code is asking permission while you're away from its terminal.
// Allow / Deny answer it here; Terminal hands the question back and jumps there.
View {
    id: v
    readonly property var req: Claude.pending
    wantW: 400
    wantH: col.implicitHeight + 26
    cornerRadius: 24

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 13; leftMargin: 18; rightMargin: 18 }
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Item {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 1
                    text: "✻"
                    color: Qt.lighter(Theme.accent, 1.45)
                    font.pixelSize: 16
                    // Pulse 3 times when it appears, then once every 10 s (see ClaudeView)
                    SequentialAnimation on opacity {
                        id: pulse
                        running: false
                        loops: 3
                        NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                    }
                    Component.onCompleted: if (v.shown) pulse.restart()
                    Connections {
                        target: v
                        function onShownChanged() { if (v.shown) { pulse.loops = 3; pulse.restart() } else pulse.stop() }
                    }
                    Timer {
                        running: v.shown
                        interval: 10000
                        repeat: true
                        onTriggered: { pulse.loops = 1; pulse.restart() }
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { Layout.fillWidth: true; text: "Claude wants to " + (v.req?.title ?? "").toLowerCase(); font.weight: Font.DemiBold }
                Label {
                    Layout.fillWidth: true
                    text: "Claude Code  ·  " + (v.req?.project || "session")
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }

        // What exactly: the command, file or address
        Rectangle {
            visible: (v.req?.body ?? "") !== ""
            Layout.fillWidth: true
            implicitHeight: body.implicitHeight + 16
            radius: 10
            color: Qt.rgba(0, 0, 0, 0.3)
            Text {
                id: body
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                text: v.req?.body ?? ""
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: Theme.fontSizeSmall + 1
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 4
                elide: Text.ElideRight
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { label: "Deny", value: "deny", main: false },
                    { label: "Terminal", value: "terminal", main: false },
                    { label: "Allow", value: "allow", main: true }
                ]
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 15
                    color: modelData.main ? (btn.containsMouse ? Qt.lighter(Theme.accent, 1.15) : Theme.accent)
                                          : (btn.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10))
                    Label {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.weight: modelData.main ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: btn
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Claude.answer(modelData.value)
                    }
                }
            }
        }
    }
}
