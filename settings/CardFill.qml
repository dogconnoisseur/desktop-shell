import QtQuick
import QtQuick.Shapes
import qs.config

// The inside of a card with a ring (theme cards, the code preview): its fill, and a bar across
// the top and one across the bottom, each rounded where the card is. Drawn as exact curves and
// stopped halfway under the ring (CardRing, on top), so no edge can show around its corners.
// The bars are the card's own rounded ends cut off straight: a bar drawn as a rounded rectangle
// shorter than twice the corner radius gets sharper corners (the radius is capped at half its
// height), which poke out past the ring.
Shape {
    id: fill

    property color color
    property color barColor
    property real topBar: 0          // heights, counted from the card's edge; at least the corner
    property real bottomBar: 0

    readonly property real inset: Theme.focusWidth / 2
    readonly property real r: Theme.radiusLarge - inset
    readonly property real x0: inset
    readonly property real x1: width - inset
    readonly property real y0: inset
    readonly property real y1: height - inset

    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: fill.color
        strokeColor: "transparent"
        PathRectangle { x: fill.x0; y: fill.y0; width: fill.x1 - fill.x0; height: fill.y1 - fill.y0; radius: fill.r }
    }
    // The top bar: down the left side from its bottom edge, round the top corners, back down
    ShapePath {
        fillColor: fill.topBar > 0 ? fill.barColor : "transparent"
        strokeColor: "transparent"
        startX: fill.x0; startY: Math.max(fill.topBar, fill.y0 + fill.r)
        PathLine { x: fill.x0; y: fill.y0 + fill.r }
        PathArc { x: fill.x0 + fill.r; y: fill.y0; radiusX: fill.r; radiusY: fill.r }
        PathLine { x: fill.x1 - fill.r; y: fill.y0 }
        PathArc { x: fill.x1; y: fill.y0 + fill.r; radiusX: fill.r; radiusY: fill.r }
        PathLine { x: fill.x1; y: Math.max(fill.topBar, fill.y0 + fill.r) }
    }
    // The bottom bar, the same upside down
    ShapePath {
        fillColor: fill.bottomBar > 0 ? fill.barColor : "transparent"
        strokeColor: "transparent"
        startX: fill.x0; startY: Math.min(fill.height - fill.bottomBar, fill.y1 - fill.r)
        PathLine { x: fill.x0; y: fill.y1 - fill.r }
        PathArc { x: fill.x0 + fill.r; y: fill.y1; radiusX: fill.r; radiusY: fill.r; direction: PathArc.Counterclockwise }
        PathLine { x: fill.x1 - fill.r; y: fill.y1 }
        PathArc { x: fill.x1; y: fill.y1 - fill.r; radiusX: fill.r; radiusY: fill.r; direction: PathArc.Counterclockwise }
        PathLine { x: fill.x1; y: Math.min(fill.height - fill.bottomBar, fill.y1 - fill.r) }
    }
}
