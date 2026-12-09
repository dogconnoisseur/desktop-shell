import QtQuick
import qs.config
import qs.components

// A desktop gadget, island style: a dark card like the island, dragged anywhere by its body
// (it remembers where). On hover a small × in its corner closes it ("Show gadgets" in the
// launcher brings it back). Content goes inside, w × h with the card's padding around it.
// Draws nothing between updates: no shadows or effects, no animation at rest.
Item {
    id: g
    required property string key
    required property var store          // GadgetsWindow: positions and closed gadgets
    property real homeX: 0
    property real homeY: 0
    property real w: 236
    property real h: 100
    readonly property int pad: 14
    default property alias content: body.data
    readonly property bool dragging: drag.active
    readonly property bool closeShown: hover.hovered && !dragging   // GadgetHeader yields its detail

    width: w + pad * 2
    height: h + pad * 2
    visible: !store.hidden[key]

    property real dx: 0
    property real dy: 0
    readonly property var saved: store.pos[key]
    x: Math.max(0, Math.min(parent.width - width, (saved ? saved.x : homeX) + dx))
    y: Math.max(0, Math.min(parent.height - height, (saved ? saved.y : homeY) + dy))

    scale: dragging ? 1.02 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
    z: dragging ? 10 : 0

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusPanel
        color: Theme.island
        border.width: 1
        border.color: g.dragging ? Theme.focusRing : Theme.hairline
    }

    HoverHandler { id: hover }
    DragHandler {
        id: drag
        target: null
        cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onActiveTranslationChanged: { g.dx = activeTranslation.x; g.dy = activeTranslation.y }
        onActiveChanged: if (!active) {
            const nx = g.x, ny = g.y
            g.dx = 0; g.dy = 0
            g.store.place(g.key, nx, ny)
        }
    }

    Item { id: body; x: g.pad; y: g.pad; width: g.w; height: g.h }

    // Close, on hover
    Rectangle {
        anchors { top: parent.top; right: parent.right; margins: 8 }
        width: 22; height: 22
        radius: width / 2
        color: closeMouse.containsMouse ? Theme.dangerFill : Theme.surface
        opacity: g.closeShown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        Icon {
            anchors.centerIn: parent
            text: Theme.icons.close
            size: Theme.iconSmall
            color: closeMouse.containsMouse ? Theme.dangerText : Theme.iconMuted
        }
        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: g.store.hide(g.key)
        }
    }
}
