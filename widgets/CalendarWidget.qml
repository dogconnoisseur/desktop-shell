import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// Month view, Monday first. Days with a work shift (Shifts) get a dot. Arrows change month; clicking the title returns to today.
Card {
    id: card
    SystemClock { id: clock; precision: SystemClock.Hours }

    property int offset: 0   // months from the current one
    readonly property date today: clock.date
    readonly property date shown: new Date(today.getFullYear(), today.getMonth() + offset, 1)

    readonly property var days: {
        const y = shown.getFullYear(), m = shown.getMonth()
        const lead = (new Date(y, m, 1).getDay() + 6) % 7          // Monday = 0
        const start = new Date(y, m, 1 - lead)
        const out = []
        for (let i = 0; i < 42; i++) {
            const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
            out.push({
                day: d.getDate(),
                inMonth: d.getMonth() === m,
                isToday: d.toDateString() === today.toDateString(),
                work: Shifts.onDay(d)
            })
        }
        return out
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: Qt.formatDate(card.shown, "MMMM yyyy")
                font.pixelSize: Theme.fontTitle
                font.weight: Font.DemiBold
                MouseArea { anchors.fill: parent; onClicked: card.offset = 0; cursorShape: Qt.PointingHandCursor }
            }
            Item { Layout.fillWidth: true }
            IconButton { icon: Theme.g(0xF0141); iconSize: Theme.iconMedium; onClicked: card.offset-- }
            IconButton { icon: Theme.g(0xF0142); iconSize: Theme.iconMedium; onClicked: card.offset++ }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            rowSpacing: 2
            columnSpacing: 2

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                Label {
                    required property string modelData
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSmall
                }
            }
            Repeater {
                model: card.days
                Item {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height, 28)
                        height: width
                        radius: width / 2
                        color: Theme.accent
                        visible: parent.modelData.isToday
                    }
                    Label {
                        anchors.centerIn: parent
                        text: parent.modelData.day
                        font.weight: parent.modelData.isToday ? Font.Bold : Font.Normal
                        color: parent.modelData.isToday ? Theme.onAccent
                             : parent.modelData.inMonth ? Theme.fg : Qt.rgba(1, 1, 1, 0.25)
                    }
                    // A day you work: a dot under the number
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.verticalCenter
                        anchors.topMargin: 9
                        width: 4; height: 4; radius: 2
                        visible: parent.modelData.work
                        color: parent.modelData.isToday ? Theme.onAccent : Theme.accentLight
                        opacity: parent.modelData.inMonth ? 1 : 0.4
                    }
                }
            }
        }
    }
}
