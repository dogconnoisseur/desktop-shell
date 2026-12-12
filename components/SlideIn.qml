import QtQuick
import qs.config

// A pane arriving from the side, one pane at a time (Settings', Software's narrow tile): a page
// in from the right, over where the list was; the list back in from the left. A short slide and
// a fade, only when it's called: nothing moves while you use the pane.
//   SlideIn { id: pageIn; target: pageArea; from: 48 }   … pageIn.run()
Item {
    id: fx
    required property Item target
    property real from: 48               // where it starts, px to the right (negative: the left)
    visible: false
    Translate { id: shift }
    Component.onCompleted: target.transform = [shift]   // its own: the pane has no other
    function run() { arrive.restart() }
    ParallelAnimation {
        id: arrive
        NumberAnimation { target: fx.target; property: "opacity"; from: 0; to: 1; duration: Theme.motionMedium; easing.type: Theme.ease }
        NumberAnimation { target: shift; property: "x"; from: fx.from; to: 0; duration: Theme.motionMedium; easing.type: Theme.ease }
    }
}
