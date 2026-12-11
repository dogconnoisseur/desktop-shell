import QtQuick
import qs.config

// A slim scroll bar for a Flickable: how much there is and where you are in it. Shown only when
// there's something to scroll; faint at rest, brighter while scrolling or under the pointer.
// Drag it to scroll, or click above or below it to jump there.
//   ScrollThumb { flick: someFlickable }   (it places itself on the Flickable's right edge)
Item {
    id: bar
    required property Flickable flick
    parent: flick                      // on the Flickable itself, so it doesn't scroll with the content
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: 8                           // easier to grab than the thumb you see
    z: 10

    readonly property real span: flick.contentHeight - flick.height
    visible: span > 1
    readonly property real thumbH: Math.max(24, height * flick.height / Math.max(1, flick.contentHeight))
    // Brighter while it moves however it's moved (a flick, the touchpad, keys), and a moment after
    readonly property bool active: flick.moving || justMoved.running || area.containsMouse || area.pressed
    Timer { id: justMoved; interval: 700 }
    Connections { target: bar.flick; function onContentYChanged() { justMoved.restart() } }

    Rectangle {
        id: thumb
        anchors.right: parent.right
        width: bar.active ? 4 : 3
        height: bar.thumbH
        radius: width / 2
        y: bar.span > 0 ? (bar.height - height) * Math.max(0, Math.min(1, bar.flick.contentY / bar.span)) : 0
        // The theme's accent: easy to find at a glance, and of a piece with the rest
        color: Theme.accent
        opacity: area.pressed ? 1 : bar.active ? 0.85 : 0.4
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        Behavior on width { NumberAnimation { duration: Theme.motionQuick } }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property real grab: 0          // where on the thumb it was taken hold of
        function scrollTo(thumbTop) {
            const room = bar.height - bar.thumbH
            bar.flick.contentY = room > 0 ? Math.max(0, Math.min(1, thumbTop / room)) * bar.span : 0
        }
        onPressed: m => {
            const onThumb = m.y >= thumb.y && m.y <= thumb.y + thumb.height
            grab = onThumb ? m.y - thumb.y : bar.thumbH / 2
            if (!onThumb) scrollTo(m.y - grab)          // a click on the track: jump there
        }
        onPositionChanged: m => { if (pressed) scrollTo(m.y - grab) }
    }
}
