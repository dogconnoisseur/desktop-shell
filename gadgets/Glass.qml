import QtQuick

// The glossy surface gadgets sit on, in the island's Claude-spinner lavender (#ded5ff):
// a soft gradient around that colour, a thin white rim,
// and a gentle highlight across the top half.
Rectangle {
    id: glass
    property color topColor: Qt.rgba(0.88, 0.85, 1, 0.94)
    property color midColor: Qt.rgba(0.79, 0.74, 0.98, 0.94)
    property color bottomColor: Qt.rgba(0.69, 0.62, 0.96, 0.95)
    radius: 18
    gradient: Gradient {
        GradientStop { position: 0; color: glass.topColor }
        GradientStop { position: 0.55; color: glass.midColor }
        GradientStop { position: 1; color: glass.bottomColor }
    }
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.8)

    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: parent.height * 0.5
        radius: glass.radius - 1
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.45) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
        }
    }
}
