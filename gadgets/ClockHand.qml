import QtQuick

// One clock hand, turning around (center, center), with a soft shadow under it.
Item {
    id: hand
    property real center
    property real angle
    property real len
    property real tail
    property real thick
    property color color
    property bool shadow: true
    anchors.fill: parent

    Rectangle {
        visible: hand.shadow
        width: hand.thick; height: hand.len; radius: width / 2; antialiasing: true
        x: hand.center - width / 2 + 1.5; y: hand.center - (hand.len - hand.tail) + 2.5
        color: Qt.rgba(0, 0, 0, 0.22)
        transform: Rotation { origin.x: hand.thick / 2; origin.y: hand.len - hand.tail; angle: hand.angle }
    }
    Rectangle {
        width: hand.thick; height: hand.len; radius: width / 2; antialiasing: true
        x: hand.center - width / 2; y: hand.center - (hand.len - hand.tail)
        color: hand.color
        transform: Rotation { origin.x: hand.thick / 2; origin.y: hand.len - hand.tail; angle: hand.angle }
    }
}
