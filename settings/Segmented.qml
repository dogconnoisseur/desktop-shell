import QtQuick
import qs.config

// A choice of a few, as a desktop draws it: the options in one dark track, the one in use on a
// lighter segment that slides to it, its text white. The accent is kept for what's on (switches),
// so a page of choices doesn't read as a row of coloured chips.
Rectangle {
    id: seg
    property var options: []        // [{ label, value }]
    property var value               // the one in use
    property int picked: -1          // the keyboard's, ringed; -1: the keyboard is elsewhere
    property bool off: false         // can't be changed now: takes no clicks (the row dims it)
    property int segHeight: 26
    property int fontSize: Theme.fontLabel
    signal chosen(var value)
    signal hovered(int index)
    // An option's own item: for a ring that glides over the page to it (Settings' Code & terminal)
    function segmentAt(i) { return rep.itemAt(i) }

    readonly property int current: options.findIndex(o => o.value === value)
    readonly property int inset: 2
    implicitWidth: row.implicitWidth + 2 * inset
    implicitHeight: segHeight
    radius: Theme.radiusMedium
    color: Theme.fill

    // The segment in use. Looked up as the options are made (the Repeater's count comes before
    // its items), and slides only once it has been placed, not in from the left on opening
    property Item at: null
    property bool placed: false
    function find() { at = current >= 0 ? rep.itemAt(current) : null; if (at) Qt.callLater(() => seg.placed = true) }
    onCurrentChanged: find()
    Rectangle {
        visible: !!seg.at
        x: seg.at ? row.x + seg.at.x : 0
        y: seg.inset
        width: seg.at ? seg.at.width : 0
        height: seg.height - 2 * seg.inset
        radius: seg.radius - seg.inset
        color: Theme.surfaceHover
        Behavior on x { enabled: seg.placed; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
        Behavior on width { enabled: seg.placed; NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
    }

    Row {
        id: row
        x: seg.inset; y: seg.inset
        height: seg.height - 2 * seg.inset
        Repeater {
            id: rep
            model: seg.options
            onItemAdded: seg.find()
            Item {
                id: opt
                required property var modelData
                required property int index
                readonly property bool on: index === seg.current
                width: lbl.implicitWidth + 20
                height: row.height
                // A line between two that aren't in use: none beside the segment
                Rectangle {
                    visible: opt.index > 0 && !opt.on && opt.index - 1 !== seg.current
                    width: 1; height: parent.height * 0.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.hairline
                }
                Rectangle {
                    anchors.fill: parent
                    radius: seg.radius - seg.inset
                    color: mouse.containsMouse && !opt.on && !seg.off ? Theme.hover : "transparent"
                    border.width: Theme.focusWidth
                    border.color: seg.picked === opt.index ? Theme.focusRing : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                    Behavior on border.color { ColorAnimation { duration: Theme.motionQuick } }
                }
                UiLabel {
                    id: lbl
                    anchors.centerIn: parent
                    text: opt.modelData.label
                    font.pixelSize: seg.fontSize
                    font.weight: opt.on ? Font.DemiBold : Font.Normal
                    color: opt.on ? Theme.fg : Theme.fgDim
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: seg.off ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onEntered: seg.hovered(opt.index)
                    onClicked: if (!seg.off) seg.chosen(opt.modelData.value)
                }
            }
        }
    }
}
