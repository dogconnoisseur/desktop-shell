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
    wantW: Math.ceil(Math.max(kbd ? hints.implicitWidth + 36 : 0,
                              Math.min(expanded ? 420 : 380, Math.max(260, 14 + 36 + 12 + textW + 14))))
    wantH: expanded ? Math.max(76, content.implicitHeight + 28) + (kbd ? hints.implicitHeight + 8 : 0) : 64

    // Cache the last notification so content doesn't blank out while fading away.
    property var shownN: null
    onNChanged: { if (n) shownN = n; sel = 0 }

    // ---- the keyboard on it (SUPER+D, or the dashboard's history: IslandState.notifFocus) ----
    // h/l or Tab pick a button (its actions, then Dismiss), Enter presses it; x dismisses; j/k the
    // next one (waiting, or older in the history) and back; X clears the history; Esc lets go
    readonly property bool kbd: IslandState.notifFocus && shown
    readonly property var actions: v.shownN?.actions ?? []
    property int sel: 0
    onKbdChanged: if (kbd) { sel = 0; keys.forceActiveFocus() }
    function press(i) {
        if (i < actions.length) IslandState.invokeAction(actions[i])
        else IslandState.dismissCurrent()
    }
    Item {
        id: keys
        focus: v.kbd
        Keys.onPressed: e => {
            const k = e.key, shift = e.modifiers & Qt.ShiftModifier
            const count = v.actions.length + 1
            if (k === Qt.Key_Escape || k === Qt.Key_Q) IslandState.endNotifFocus()
            else if (k === Qt.Key_H || k === Qt.Key_Left || k === Qt.Key_Backtab) v.sel = Math.max(0, v.sel - 1)
            else if (k === Qt.Key_L || k === Qt.Key_Right || k === Qt.Key_Tab) v.sel = Math.min(count - 1, v.sel + 1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) v.press(v.sel)
            else if (k === Qt.Key_X && shift && IslandState.browsing) { IslandState.endNotifFocus(); Notifs.clearAll() }
            else if (k === Qt.Key_X || k === Qt.Key_Delete) IslandState.dismissCurrent()
            else if (k === Qt.Key_J || k === Qt.Key_Down) IslandState.stepNotif(1)
            else if (k === Qt.Key_K || k === Qt.Key_Up) IslandState.stepNotif(-1)
            else return
            e.accepted = true
        }
    }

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
                    // Going through the history: which one of how many; else how many wait
                    text: (v.shownN?.appName ?? "") + (IslandState.browsing ? `  ${IslandState.browseAt + 1}/${IslandState.history.length}`
                                                      : v.queued > 0 ? `  +${v.queued}` : "")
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
                    model: v.actions
                    Pill {
                        required property NotificationAction modelData
                        required property int index
                        text: modelData.text
                        picked: v.kbd && v.sel === index
                        onClicked: IslandState.invokeAction(modelData)
                    }
                }
                Pill { text: "Dismiss"; picked: v.kbd && v.sel === v.actions.length; onClicked: IslandState.dismissCurrent() }
            }

        }
    }

    // While the keys are on it: what they do, under it all, centred
    KeyHints {
        id: hints
        visible: v.kbd
        anchors { top: content.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter }
        elide: Text.ElideNone   // one line: the pill widens to it (wantW)
        hints: [["h/l", "pick"], ["↵", "press"], ["x", "dismiss"],
                IslandState.browsing ? ["j/k", "older/newer"] : (v.queued > 0 ? ["j", "next"] : null),
                IslandState.browsing ? ["X", "clear all"] : null, ["Esc", "done"]]
    }

    component Pill: Rectangle {
        id: pill
        property alias text: lbl.text
        property bool picked: false        // the keys are on it
        signal clicked()
        implicitWidth: lbl.implicitWidth + 22
        implicitHeight: 26
        radius: 13
        color: picked ? Theme.selected : ma.containsMouse ? Theme.surfaceHover : Theme.surface
        border.width: picked ? Theme.focusWidth : 0
        border.color: Theme.focusRing
        Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
        Label { id: lbl; anchors.centerIn: parent; font.pixelSize: Theme.fontLabel }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
    }
}
