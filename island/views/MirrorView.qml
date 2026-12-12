import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

// The island as a mirror. The feed lives in island/mirror/Feed.qml and is loaded by
// URL, so a missing Qt Multimedia only shows a hint here instead of breaking the shell.
View {
    id: v
    wantW: 380
    wantH: 226

    onShownChanged: if (shown) keys.forceActiveFocus()
    Item {
        id: keys
        Keys.onEscapePressed: Mirror.close()
    }

    ClippingRectangle {
        anchors.fill: parent
        anchors.margins: 8
        radius: Theme.radiusSmall   // inside the opened island's corners, 8 px in
        color: Theme.fill

        Loader {
            id: feed
            anchors.fill: parent
            active: v.shown
            source: Qt.resolvedUrl("../mirror/Feed.qml")
        }

        // Shown until the first frames arrive, or if Qt Multimedia is missing.
        Column {
            anchors.centerIn: parent
            spacing: 6
            visible: feed.status !== Loader.Ready
            Icon { anchors.horizontalCenter: parent.horizontalCenter; size: Theme.iconHuge; text: Theme.icons.camera; color: Theme.fgDim }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: feed.status === Loader.Error ? "Needs qt6-multimedia" : "Starting camera…"
                color: Theme.icon
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: feed.status === Loader.Error
                text: "sudo pacman -S qt6-multimedia qt6-multimedia-ffmpeg"
                color: Theme.fgMuted
                font.pixelSize: Theme.fontSmall
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Mirror.close()
    }
}
