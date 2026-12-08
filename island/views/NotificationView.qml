import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.components

View {
    id: v
    readonly property Notification n: IslandState.currentNotif
    readonly property bool critical: n?.urgency === NotificationUrgency.Critical
    readonly property int queued: IslandState.notifQueue.length

    // As wide as its text needs (icon, title and app name, or the body), within these bounds:
    // a short one doesn't leave a gap before the app name
    readonly property real textW: Math.max(summaryLbl.implicitWidth + 12 + appLbl.implicitWidth,
                                           bodyLbl.visible ? bodyLbl.implicitWidth : 0)
    wantW: Math.ceil(Math.min(expanded ? 420 : 380, Math.max(260, 14 + 36 + 12 + textW + 14)))
    wantH: expanded ? Math.max(76, content.implicitHeight + 28) : 64

    // Cache the last notification so content doesn't blank out while fading away.
    property var shownN: null
    onNChanged: if (n) shownN = n

    RowLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 12

        // App icon or image
        ClippingRectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 36
            implicitHeight: 36
            radius: Theme.radiusMedium
            color: Theme.surface
            Image {
                id: notifImg
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                // Decode at thumbnail size: a screenshot's notification image is the whole screen
                sourceSize.width: 72
                sourceSize.height: 72
                source: {
                    const n = v.shownN
                    if (!n) return ""
                    if (n.image) return n.image
                    if (n.appIcon) return n.appIcon.startsWith("/") || n.appIcon.includes("://")
                        ? n.appIcon : Quickshell.iconPath(n.appIcon, true)
                    return ""
                }
                visible: status === Image.Ready
            }
            Icon {
                anchors.centerIn: parent
                text: Theme.icons.bell
                color: v.critical ? Theme.red : Theme.icon
                visible: notifImg.status !== Image.Ready
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                Label {
                    id: summaryLbl
                    Layout.fillWidth: true
                    text: v.shownN?.summary ?? ""
                    font.weight: Font.DemiBold
                    color: v.critical ? Theme.red : Theme.fg
                }
                Label {
                    id: appLbl
                    text: (v.shownN?.appName ?? "") + (v.queued > 0 ? `  +${v.queued}` : "")
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                }
            }
            Label {
                id: bodyLbl
                Layout.fillWidth: true
                text: v.shownN?.body ?? ""
                textFormat: Text.StyledText
                color: Theme.fgDim
                wrapMode: v.expanded ? Text.Wrap : Text.NoWrap
                maximumLineCount: v.expanded ? 6 : 1
                visible: text !== ""
                onLinkActivated: link => Qt.openUrlExternally(link)
            }

            // Actions (expanded only)
            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 6
                visible: v.expanded

                Repeater {
                    model: v.shownN?.actions ?? []
                    Pill {
                        required property NotificationAction modelData
                        text: modelData.text
                        onClicked: IslandState.invokeAction(modelData)
                    }
                }
                Pill { text: "Dismiss"; onClicked: IslandState.dismissCurrent() }
            }
        }
    }

    component Pill: Rectangle {
        id: pill
        property alias text: lbl.text
        signal clicked()
        implicitWidth: lbl.implicitWidth + 22
        implicitHeight: 26
        radius: 13
        color: ma.containsMouse ? Theme.surfaceHover : Theme.surface
        Label { id: lbl; anchors.centerIn: parent; font.pixelSize: Theme.fontLabel }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
    }
}
