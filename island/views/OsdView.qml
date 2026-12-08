import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

View {
    id: v
    wantW: 300
    wantH: 34

    readonly property bool isVolume: IslandState.osdKind === "volume"
    readonly property real value: isVolume ? Audio.volume : Brightness.value

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 10

        Icon {
            size: Theme.iconMedium
            text: v.isVolume ? Theme.volumeIcon(Audio.volume, Audio.muted) : Theme.icons.bright
            color: Theme.icon
            MouseArea {
                anchors.fill: parent
                enabled: v.isVolume
                cursorShape: Qt.PointingHandCursor
                onClicked: { Audio.toggleMute(); IslandState.holdOsd() }
            }
        }
        Track {
            Layout.fillWidth: true
            value: v.value
            fill: v.isVolume && Audio.muted ? Theme.fgDim : Theme.accent
            onMoved: val => {
                if (v.isVolume) Audio.setVolume(val)
                else Brightness.set(val)
                IslandState.holdOsd()
            }
        }
        Label {
            Layout.preferredWidth: 30
            horizontalAlignment: Text.AlignRight
            color: Theme.fgDim
            text: Math.round(v.value * 100)
        }
    }
}
