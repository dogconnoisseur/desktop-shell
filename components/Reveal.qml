import QtQuick
import qs.config

// A piece of a Row that fades and slides in and out instead of popping: its width eases
// between 0 and its content's, so the things beside it (and the pill around it) move smoothly.
// alignRight keeps the content's right edge in place, for something left of what it leaves.
Item {
    id: r
    property bool shown: true
    property bool alignRight: false
    default property alias content: box.data

    implicitWidth: shown ? box.childrenRect.width : 0
    implicitHeight: box.childrenRect.height
    clip: true
    opacity: shown ? 1 : 0
    Behavior on implicitWidth { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }

    Item {
        id: box
        width: childrenRect.width
        height: parent.height
        x: r.alignRight ? r.width - width : 0
    }
}
