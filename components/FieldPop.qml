import QtQuick
import qs.config

// A password field opening and closing, as the lock screen's pill arrives: it grows in from a
// little smaller with a small overshoot, and shrinks back as it fades when it closes.
//   FieldPop { id: pop; target: field }   then pop.open(), pop.close(), or pop.snap() (open, no motion)
Item {
    id: fx
    required property Item target
    visible: false
    function open() { out.stop(); inn.restart() }
    function close() { inn.stop(); out.restart() }
    function snap() { inn.stop(); out.stop(); target.opacity = 1; target.scale = 1 }
    ParallelAnimation {
        id: inn
        NumberAnimation { target: fx.target; property: "opacity"; from: 0; to: 1; duration: Theme.motionFast; easing.type: Theme.ease }
        NumberAnimation { target: fx.target; property: "scale"; from: 0.85; to: 1; duration: Theme.motionMedium; easing.type: Theme.easePop }
    }
    ParallelAnimation {
        id: out
        NumberAnimation { target: fx.target; property: "opacity"; to: 0; duration: Theme.motionFast; easing.type: Theme.easeIn }
        NumberAnimation { target: fx.target; property: "scale"; to: 0.85; duration: Theme.motionFast; easing.type: Theme.easeIn }
    }
}
