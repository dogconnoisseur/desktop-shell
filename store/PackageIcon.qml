import QtQuick
import qs.config
import qs.services
import qs.components

// A package's icon: its app's (installed, or from the AppStream catalog), else a box
Item {
    id: pi
    property var pkg: null
    property int size: 36
    implicitWidth: size
    implicitHeight: size
    Image {
        id: img
        anchors.fill: parent
        source: Store.iconSrc(pi.pkg)
        sourceSize: Qt.size(pi.size * 2, pi.size * 2)
        asynchronous: true
        visible: status === Image.Ready
    }
    Rectangle {
        anchors.fill: parent
        visible: img.status !== Image.Ready
        radius: pi.size * 0.24
        color: Theme.fill
        Icon { anchors.centerIn: parent; text: Theme.g(0xF03D7); size: pi.size * 0.5; color: Theme.fgDim }
    }
}
