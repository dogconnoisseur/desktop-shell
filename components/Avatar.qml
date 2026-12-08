import QtQuick
import QtQuick.Effects
import qs.config
import qs.services

// The user's picture in a circle (~/.face, set in Settings' Profile page), or their initials on
// the accent when there's none. `source` and `text` show a picture or initials other than the user's.
// Masked with MultiEffect, not ClippingRectangle, so the edge stays smooth at fractional scales.
Item {
    id: av
    property string source: Settings.avatarUrl
    property string text: Settings.initials
    property real size: 40

    width: size; height: size

    // The accent with initials; behind a picture, a soft circle for transparent ones
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: img.status === Image.Ready ? Qt.rgba(1, 1, 1, 0.08) : Theme.accent
        Text {
            anchors.centerIn: parent
            visible: img.status !== Image.Ready
            text: av.text
            font.family: Theme.font
            font.pixelSize: Math.round(av.size * 0.38)
            font.weight: Font.Bold
            color: "white"
        }
    }
    Image {
        id: img
        anchors.fill: parent
        source: av.source
        // Fixed per size, and cached: the user's own picture changes its URL (?v=) when it changes
        sourceSize: Qt.size(Math.ceil(av.size * 2), Math.ceil(av.size * 2))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: width / 2
        visible: false
        layer.enabled: true
        layer.smooth: true
    }
    MultiEffect {
        anchors.fill: parent
        visible: img.status === Image.Ready
        source: img
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
