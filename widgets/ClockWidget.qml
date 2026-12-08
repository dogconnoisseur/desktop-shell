import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components

Card {
    SystemClock { id: clock; precision: SystemClock.Seconds }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 2
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6
            Label {
                text: Qt.formatDateTime(clock.date, Config.clock24 ? "HH:mm" : "h:mm")
                font.pixelSize: 56
                font.weight: Font.DemiBold
            }
            Column {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                Label { text: Qt.formatDateTime(clock.date, "ss"); color: Theme.accentLight; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
                Label { visible: !Config.clock24; text: Qt.formatDateTime(clock.date, "AP"); color: Theme.fgDim; font.pixelSize: Theme.fontTitle }
            }
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM yyyy")
            color: Theme.fgSoft
            font.pixelSize: Theme.fontTitle
        }
    }
}
