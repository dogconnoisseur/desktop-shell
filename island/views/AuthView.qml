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

    onShownChanged: if (shown) pass.forceActiveFocus()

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

        // The password, on the island's glass
        Rectangle {
            id: field
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: 17
            color: Theme.surface
            border.width: 1
            border.color: v.flow?.supplementaryIsError ? Qt.alpha(Theme.red, 0.6)
                        : pass.activeFocus ? Qt.alpha(Theme.accentLight, 0.45) : "transparent"
            Behavior on border.color { ColorAnimation { duration: Theme.motionFast } }

            transform: Translate { id: shake }
            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shake; property: "x"; to: -10; duration: Theme.motionQuick }
                NumberAnimation { target: shake; property: "x"; to: 8; duration: Theme.motionQuick }
                NumberAnimation { target: shake; property: "x"; to: -5; duration: Theme.motionQuick }
                NumberAnimation { target: shake; property: "x"; to: 0; duration: Theme.motionQuick }
            }
            Connections {
                target: Auth
                function onFailed() { shakeAnim.restart(); pass.text = "" }
            }

            TextInput {
                id: pass
                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                verticalAlignment: TextInput.AlignVCenter
                echoMode: v.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                passwordCharacter: "•"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: Theme.fontBody
                clip: true
                focus: v.shown
                enabled: v.flow?.isResponseRequired ?? false
                Keys.onReturnPressed: v.send()
                Keys.onEnterPressed: v.send()
                Keys.onEscapePressed: { text = ""; Auth.cancel() }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pass.text === ""
                    text: !(v.flow?.isResponseRequired ?? false) ? "Checking…"
                        : Auth.identity !== "" ? "Password for " + Auth.identity : "Password"
                    color: Theme.fgDim
                }
            }
        }

        // PAM's own message under the field: "Sorry, try again", fingerprint hints, …
        Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: v.flow?.supplementaryMessage ?? ""
            color: v.flow?.supplementaryIsError ? Qt.lighter(Theme.red, 1.2) : Theme.fgDim
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.Wrap
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: "↵ authenticate  ·  Esc cancel"
            color: Qt.alpha(Theme.fgDim, 0.8)
            font.pixelSize: Theme.fontCaption
        }
    }

    function send() {
        if (pass.text === "" || !(flow?.isResponseRequired ?? false)) return
        Auth.submit(pass.text)
        pass.text = ""
    }
}
