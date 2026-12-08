import QtQuick
import qs.config

// The time as the resting pills show it: regular-weight digits (bold popped too much; full
// white against the dimmer date is enough), and on the 12-hour clock a smaller,
// lighter "am"/"pm" sitting on the same baseline, so it doesn't weigh as much as the time.
Row {
    property date time
    spacing: 2
    Label {
        id: digits
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatDateTime(parent.time, Config.clock24 ? "HH:mm" : "h:mm")
    }
    Label {
        visible: !Config.clock24
        anchors.baseline: digits.baseline
        text: Qt.formatDateTime(parent.time, "AP").toLowerCase()
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.fgDim
    }
}
