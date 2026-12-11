import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// An app wants admin rights (polkit): what it wants to do, and a password field.
// Enter authenticates, Esc cancels. A wrong password shakes the field and asks again.
View {
    id: v
    readonly property var flow: Auth.flow
    wantW: 420
    wantH: col.implicitHeight + 26
    cornerRadius: 24

    onShownChanged: if (shown) { pass.text = ""; wrong = false; pass.forceActiveFocus() }

    // A wrong password shows red for a while, then clears (or as soon as you type again)
    property bool wrong: false
    onWrongChanged: if (wrong) wrongTimer.restart()
    Timer { id: wrongTimer; interval: Theme.wrongFor; onTriggered: v.wrong = false }
    Connections {
        target: v.flow
        function onSupplementaryIsErrorChanged() { if (v.flow.supplementaryIsError) { v.wrong = true; wrongTimer.restart() } }
    }

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 18; rightMargin: 18 }
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            IconBox { Layout.alignment: Qt.AlignTop; icon: Theme.icons.lock }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Label { Layout.fillWidth: true; text: "Authentication required"; font.weight: Font.DemiBold }
                Label {
                    Layout.fillWidth: true
                    text: v.flow?.message ?? ""
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                }
            }
        }

        // The password as the lock screen takes it: you, the dots, an Enter button, in one pill
        Rectangle {
            id: field
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: height / 2
            color: Theme.surface
            border.width: Theme.focusWidth
            border.color: v.wrong ? Theme.dangerLine
                        : pass.activeFocus ? Theme.focusRing : Theme.hairline
            Behavior on border.color { ColorAnimation { duration: Theme.motionFast } }
            scale: v.shown ? 1 : 0.85
            Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.easePop } }

            transform: Shake { id: shake }
            Connections {
                target: Auth
                function onFailed() { shake.play(); pass.text = ""; v.wrong = true; wrongTimer.restart() }
            }

            Avatar {
                id: face
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                size: 32
            }

            PasswordInput {
                id: pass
                anchors { left: face.right; right: go.left; leftMargin: 10; rightMargin: 8
                          top: parent.top; bottom: parent.bottom }
                reveal: v.flow?.responseVisible ?? false
                // After Enter, till polkit answers
                checking: !(v.flow?.isResponseRequired ?? false)
                placeholder: Auth.identity !== "" ? "Password for " + Auth.identity : "Password"
                focus: v.shown
                Keys.onReturnPressed: v.send()
                Keys.onEnterPressed: v.send()
                Keys.onEscapePressed: { text = ""; Auth.cancel() }
                onTextChanged: if (text !== "") v.wrong = false
            }

            // Enter, as a button: lights up once there's something to send
            Rectangle {
                id: go
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                width: 32; height: 32
                radius: width / 2
                readonly property bool ready: pass.text !== "" && !pass.checking
                color: ready ? Theme.accent : Theme.well
                Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                Icon {
                    anchors.centerIn: parent
                    text: Theme.icons.enter
                    color: go.ready ? Theme.onAccent : Theme.fgDim
                    size: Theme.iconMedium
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { v.send(); pass.forceActiveFocus() }
                }
            }
        }

        // PAM's own message under the field: "Sorry, try again", fingerprint hints, …
        Label {
            Layout.fillWidth: true
            // An error goes with the red; a hint (touch the reader) stays
            visible: text !== "" && (v.wrong || !v.flow?.supplementaryIsError)
            text: v.flow?.supplementaryMessage ?? ""
            color: v.flow?.supplementaryIsError ? Theme.dangerText : Theme.fgDim
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.Wrap
        }

        KeyHints {
            Layout.alignment: Qt.AlignHCenter
            hints: [["↵", "authenticate"], ["Esc", "cancel"]]
        }
    }

    function send() {
        if (pass.text === "" || !(flow?.isResponseRequired ?? false)) return
        Auth.submit(pass.text)   // the dots stay, breathing, till polkit answers
    }
}
