import QtQuick

// The lock screen's "no": a quick, small shudder sideways. Put it on what should shake
// (`transform: Shake { id: shake }`) and call shake.play() when a password is wrong.
Translate {
    id: root
    function play() { anim.restart() }
    property SequentialAnimation anim: SequentialAnimation {
        NumberAnimation { target: root; property: "x"; to: -5; duration: 40 }
        NumberAnimation { target: root; property: "x"; to: 5; duration: 50 }
        NumberAnimation { target: root; property: "x"; to: -4; duration: 50 }
        NumberAnimation { target: root; property: "x"; to: 4; duration: 50 }
        NumberAnimation { target: root; property: "x"; to: -3; duration: 50 }
        NumberAnimation { target: root; property: "x"; to: 2; duration: 50 }
        NumberAnimation { target: root; property: "x"; to: -1; duration: 40 }
        NumberAnimation { target: root; property: "x"; to: 0; duration: 30 }
    }
}
