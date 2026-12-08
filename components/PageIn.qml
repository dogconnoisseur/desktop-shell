import QtQuick
import qs.config

// A page arriving: fades in while rising a few pixels, each time `target` is shown. Quick
// (~150 ms), so switching pages feels smooth without making you wait.
//   PageIn { target: page }   (inside the page; it takes the page's transform)
Item {
    id: fx
    required property Item target
    visible: false
    Translate { id: shift }
    Component.onCompleted: target.transform = [shift]
    Connections {
        target: fx.target
        function onVisibleChanged() { if (fx.target.visible) arrive.restart() }
    }
    ParallelAnimation {
        id: arrive
        NumberAnimation { target: fx.target; property: "opacity"; from: 0; to: 1; duration: Theme.motionFast; easing.type: Theme.ease }
        NumberAnimation { target: shift; property: "y"; from: 6; to: 0; duration: Theme.motionFast; easing.type: Theme.ease }
    }
}
