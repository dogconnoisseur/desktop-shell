import QtQuick
import QtQuick.Effects

// A desktop gadget in the Vista sidebar manner: drag it anywhere (it remembers where), and on
// hover a little toolbar appears beside it with a close button and a drag grip.
// Content goes in a w × h body; the toolbar sits in a gutter to its right.
// Set gripHeight to drag the body only by a strip along its top (the sticky note).
Item {
    id: g
    required property string key
    required property var store
    property real homeX: 0
    property real homeY: 0
    property real w: 100
    property real h: 100
    property real gripHeight: 0          // 0 = drag by the whole body
    default property alias content: body.data
    readonly property bool dragging: bodyDrag.active || gripDrag.active
    readonly property bool hovered: hover.hovered

    width: w + 28
    height: Math.max(h, 56)
    visible: !store.hidden[key]

    property real dx: 0
    property real dy: 0
    readonly property var saved: store.pos[key]
    x: Math.max(0, Math.min(parent.width - width, (saved ? saved.x : homeX) + dx))
    y: Math.max(0, Math.min(parent.height - height, (saved ? saved.y : homeY) + dy))
    function moved(t) { dx = t.x; dy = t.y }
    function dropped() {
        const nx = x, ny = y
        dx = 0; dy = 0
        store.place(key, nx, ny)
    }

    scale: dragging ? 1.03 : 1
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    z: dragging ? 10 : 0

    HoverHandler { id: hover }

    Item {
        width: g.w
        height: g.gripHeight > 0 ? g.gripHeight : g.h
        DragHandler {
            id: bodyDrag
            target: null
            cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
            onActiveTranslationChanged: g.moved(activeTranslation)
            onActiveChanged: if (!active) g.dropped()
        }
    }
    Item { id: body; width: g.w; height: g.h }

    // The hover toolbar: close, then a dotted grip to drag by
    Column {
        x: g.w + 6
        y: 2
        spacing: 3
        opacity: g.hovered || g.dragging ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        component ToolGlass: Rectangle {
            width: 20
            radius: 4
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0.88, 0.85, 1, 0.95) }
                GradientStop { position: 1; color: Qt.rgba(0.69, 0.62, 0.96, 0.95) }
            }
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.8)
        }
        ToolGlass {
            height: 20
            color: "transparent"
            Rectangle {      // turns red on hover, like the real thing
                anchors.fill: parent
                anchors.margins: 1
                radius: 3
                color: "#d9463b"
                opacity: closeMouse.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
            Text {
                anchors.centerIn: parent
                text: "✕"
                color: closeMouse.containsMouse ? "white" : "#3b2f73"
                font.pixelSize: 11
                font.bold: true
            }
            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: g.store.hide(g.key)
            }
        }
        ToolGlass {
            height: 34
            Grid {
                anchors.centerIn: parent
                columns: 2
                spacing: 3
                Repeater {
                    model: 8
                    Rectangle { width: 2.5; height: 2.5; radius: 1.25; color: Qt.rgba(0.23, 0.18, 0.45, 0.7) }
                }
            }
            DragHandler {
                id: gripDrag
                target: null
                cursorShape: Qt.SizeAllCursor
                onActiveTranslationChanged: g.moved(activeTranslation)
                onActiveChanged: if (!active) g.dropped()
            }
        }
    }

    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "black"
        shadowOpacity: g.dragging ? 0.6 : 0.45
        shadowBlur: 0.8
        shadowVerticalOffset: g.dragging ? 8 : 4
        autoPaddingEnabled: true
    }
}
