import QtQuick

// Back with the mouse's back button, as native apps take it. Laid over a window's content: it
// takes only that button, and every other click, scroll and hover passes through to what's
// under it.
//   BackGestures { onBack: … }      (Alt+Left is the window's own key handler)
MouseArea {
    id: g
    signal back()
    anchors.fill: parent
    z: 2000
    acceptedButtons: Qt.BackButton
    onClicked: g.back()
}
