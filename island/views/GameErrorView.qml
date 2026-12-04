import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// The LÖVE game crashed: where, and the Lua error. "Go to line" opens it in Neovim.
// SUPER+D puts the keyboard here: h/l to pick a button, Enter to press it; or directly
// g = go to line, r = restart, Esc/q = dismiss.
View {
    id: v
    readonly property var err: Love.error
    wantW: 440
    wantH: col.implicitHeight + 26
    cornerRadius: 24

    readonly property bool kbd: IslandState.errorFocus && shown
    property int sel: 2                  // Dismiss, Restart, Go to line
    readonly property int count: v.err?.file ? 3 : 2
    onKbdChanged: if (kbd) { sel = count - 1; keys.forceActiveFocus() }
    function press(i) { [Love.dismiss, Love.restart, Love.jump][i]() }
    function navKey(name) {
        if (!kbd) return false
        if (name === "h") sel = Math.max(0, sel - 1)
        else if (name === "l") sel = Math.min(count - 1, sel + 1)
        else if (name === "enter") press(sel)
        else if (name === "g" && count === 3) Love.jump()
        else if (name === "r") Love.restart()
        else if (name === "esc" || name === "q") Love.dismiss()
        else return false
        return true
    }
    Connections { target: IslandState; function onNavKey(name) { v.navKey(name) } }
    Item {
        id: keys
        focus: v.kbd
        readonly property var names: ({
            [Qt.Key_Escape]: "esc", [Qt.Key_Q]: "q", [Qt.Key_H]: "h", [Qt.Key_Left]: "h",
            [Qt.Key_L]: "l", [Qt.Key_Right]: "l", [Qt.Key_G]: "g", [Qt.Key_R]: "r",
            [Qt.Key_Return]: "enter", [Qt.Key_Enter]: "enter", [Qt.Key_Space]: "enter"
        })
        Keys.onPressed: event => { event.accepted = v.navKey(names[event.key] ?? "") }
    }

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 13; leftMargin: 18; rightMargin: 18 }
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                implicitWidth: 26; implicitHeight: 26; radius: 13
                color: Qt.rgba(1, 0.27, 0.23, 0.2)
                Icon { anchors.centerIn: parent; text: Theme.icons.game; size: 15; color: Theme.red }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { Layout.fillWidth: true; text: Love.game + " crashed"; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Label {
                    Layout.fillWidth: true
                    text: v.err?.rel ? v.err.rel + ":" + v.err.line : "Lua error"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideMiddle
                }
            }
        }

        // The error itself
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: msg.implicitHeight + 16
            radius: 10
            color: Qt.rgba(0, 0, 0, 0.3)
            Text {
                id: msg
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                // The location is shown above; drop it from the message
                text: (v.err?.message ?? "").replace(/^(Syntax error: )?[\w.\/\-]+\.lua:\d+:\s*/, "$1")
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
                    { label: "Dismiss", act: () => Love.dismiss(), main: false },
                    { label: "Restart", act: () => Love.restart(), main: false },
                    { label: "Go to line", act: () => Love.jump(), main: true, needs: true }
                ]
                Rectangle {
                    required property var modelData
                    required property int index
                    visible: !modelData.needs || !!v.err?.file
                    border.width: v.kbd && v.sel === index ? 2 : 0
                    border.color: Qt.lighter(Theme.accent, 1.45)
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 15
                    color: modelData.main ? (btn.containsMouse ? Qt.lighter(Theme.accent, 1.15) : Theme.accent)
                                          : (btn.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10))
                    Label {
                        anchors.centerIn: parent
                        // with the keyboard here, show each button's key
                        text: modelData.label + (v.kbd ? ["  q", "  r", "  g"][index] : "")
                        font.weight: modelData.main ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: btn
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.act()
                    }
                }
            }
        }
    }
}
