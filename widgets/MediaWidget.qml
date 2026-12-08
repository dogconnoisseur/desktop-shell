import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

Card {
    id: card
    title: "Now playing"
    readonly property bool hasMedia: Media.player !== null && Media.title !== ""

    function fmt(s) {
        s = Math.max(0, Math.floor(s))
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = String(s % 60).padStart(2, "0")
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${sec}` : `${m}:${sec}`
    }

    Label {
        anchors.centerIn: parent
        visible: !card.hasMedia
        text: "Nothing playing"
        color: Theme.fgDim
    }

    ColumnLayout {
        anchors.fill: parent
        visible: card.hasMedia
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            ClippingRectangle {
                implicitWidth: 76
                implicitHeight: 76
                radius: Theme.radiusLarge
                color: Theme.surface
                Image {
                    id: art
                    anchors.fill: parent
                    source: Media.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 160
                    sourceSize.height: 160
                }
                Icon {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    text: Theme.icons.music
                    size: Theme.iconHuge
                    color: Theme.icon
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Label {
                    Layout.fillWidth: true
                    text: Media.title
                    font.pixelSize: Theme.fontTitle
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Label {
                    Layout.fillWidth: true
                    text: Media.artist || (Media.player?.identity ?? "")
                    color: Theme.fgSoft
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: Media.length > 0
            spacing: 8
            Label { text: card.fmt(Media.position); color: Theme.fgDim; font.pixelSize: Theme.fontSmall }
            Track {
                Layout.fillWidth: true
                implicitHeight: 4
                value: Media.length > 0 ? Media.shownPosition / Media.length : 0
                interactive: Media.player?.canSeek ?? false
                onMoved: val => Media.seek(val)
            }
            Label { text: card.fmt(Media.length); color: Theme.fgDim; font.pixelSize: Theme.fontSmall }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 22
            IconButton { icon: Theme.icons.prev; iconSize: Theme.iconXLarge; onClicked: Media.previous() }
            IconButton { icon: Media.playing ? Theme.icons.pause : Theme.icons.play; iconSize: Theme.iconHuge; onClicked: Media.toggle() }
            IconButton { icon: Theme.icons.next; iconSize: Theme.iconXLarge; onClicked: Media.next() }
        }
    }
}
