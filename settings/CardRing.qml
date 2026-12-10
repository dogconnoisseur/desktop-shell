import QtQuick
import QtQuick.Shapes
import qs.config

// The ring around a card (theme cards, the code preview), over what's inside it: an exact curve,
// as thick at the corners as along the sides. It shows only on the picked card, as on the code
// chips and wallpapers. CardFill draws the inside.
Shape {
    id: ring

    property bool on: false
    // Fades from the ring's own colour, see-through, so it doesn't pass through black
    property color color: on ? Theme.focusRing : Qt.rgba(Theme.focusRing.r, Theme.focusRing.g, Theme.focusRing.b, 0)
    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }

    readonly property real w: Theme.focusWidth

    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: "transparent"
        strokeColor: ring.color
        strokeWidth: ring.w
        joinStyle: ShapePath.RoundJoin
        PathRectangle {
            x: ring.w / 2; y: ring.w / 2; width: ring.width - ring.w; height: ring.height - ring.w
            radius: Theme.radiusLarge - ring.w / 2
        }
    }
}
