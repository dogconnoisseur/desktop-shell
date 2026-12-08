import QtQuick
import qs.config

// A rounded progress bar; drag/click to change when `interactive`.
Item {
    id: root
    property real value: 0           // 0..1
    property color fill: Theme.accent
    property bool interactive: true
    signal moved(real value)

    implicitHeight: 6
    readonly property bool active: mouse.pressed || mouse.containsMouse

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.active ? root.height + 2 : root.height
        radius: height / 2
        color: Theme.fgFaint
        Behavior on height { NumberAnimation { duration: Theme.motionQuick } }

        Rectangle {
            height: parent.height
            radius: parent.radius
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, root.value)))
            color: root.fill
            Behavior on width { enabled: !mouse.pressed; NumberAnimation { duration: Theme.motionQuick } }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -6
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function emitAt(x) { root.moved(Math.max(0, Math.min(1, (x - 6) / root.width))) }
        onPressed: e => emitAt(e.x)
        onPositionChanged: e => { if (pressed) emitAt(e.x) }
    }
}
