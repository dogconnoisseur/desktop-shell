import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.config
import qs.services
import qs.components

// Cropping a picture for your profile picture: a pop-up over Settings (Settings.chooseAvatar).
// The picture moves under a fixed circle, which is what ~/.face will be. Drag or h/j/k/l move
// it, scroll or +/- zoom, Enter or "Use picture" saves it, Esc, Cancel or a click outside closes.
// The keys come through the window (SettingsWindow), as the page's do.
Rectangle {
    id: root

    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.45)
    opacity: Settings.cropping ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
    MouseArea { anchors.fill: parent; onClicked: Settings.cropClose() }   // a click outside cancels

    Rectangle {
        id: card
        width: Math.min(400, parent.width - 40)
        height: column.implicitHeight + 32
        anchors.centerIn: parent
        radius: Theme.radiusLarge
        color: Theme.ink
        border.width: 1
        border.color: Theme.hairline
        scale: Settings.cropping ? 1 : Theme.enterScale
        Behavior on scale { NumberAnimation { duration: Theme.motionMedium; easing.type: Theme.ease } }
        MouseArea { anchors.fill: parent }   // clicks here stay here

        ColumnLayout {
            id: column
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            spacing: 8

            UiLabel {
                text: "Picture"
                color: Theme.fgDim
                font.weight: Font.DemiBold
                font.pixelSize: Theme.fontSmall
            }
            UiLabel {
                text: Settings.cropPath.split("/").pop()
                color: Theme.fgDim
                font.pixelSize: Theme.fontLabel
                elide: Text.ElideMiddle
                Layout.fillWidth: true
            }

            // The picture under the circle
            Rectangle {
                id: view
                Layout.fillWidth: true
                Layout.preferredHeight: width
                Layout.topMargin: 4
                radius: Theme.radiusMedium
                color: Theme.sunken
                clip: true

                readonly property real d: width - 40              // the circle
                readonly property real iw: pic.implicitWidth       // the picture, as loaded
                readonly property real ih: pic.implicitHeight
                readonly property real k: iw > 0 ? d / (Settings.cropSize * Math.min(iw, ih)) : 1

                Image {
                    id: pic
                    source: Settings.cropPath ? "file://" + Settings.cropPath : ""
                    sourceSize: Qt.size(1600, 1600)   // sharp enough zoomed in, and quick to load
                    asynchronous: true
                    autoTransform: true
                    smooth: true
                    mipmap: true
                    visible: status === Image.Ready
                    width: view.iw * view.k
                    height: view.ih * view.k
                    x: view.width / 2 - Settings.cropX * width
                    y: view.height / 2 - Settings.cropY * height
                    onStatusChanged: if (status === Image.Ready) Settings.cropAspect = implicitWidth / implicitHeight
                }

                // Dim outside the circle, and its edge
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    visible: pic.visible
                    ShapePath {
                        fillColor: Qt.rgba(0, 0, 0, 0.55)
                        strokeColor: "transparent"
                        fillRule: ShapePath.OddEvenFill
                        PathRectangle { width: view.width; height: view.height }
                        PathAngleArc {
                            centerX: view.width / 2; centerY: view.height / 2
                            radiusX: view.d / 2; radiusY: view.d / 2
                            startAngle: 0; sweepAngle: 360
                            moveToStart: true
                        }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.rgba(1, 1, 1, 0.7)
                        strokeWidth: 1.5
                        PathAngleArc {
                            centerX: view.width / 2; centerY: view.height / 2
                            radiusX: view.d / 2; radiusY: view.d / 2
                            startAngle: 0; sweepAngle: 360
                            moveToStart: true
                        }
                    }
                }

                UiLabel {
                    anchors.centerIn: parent
                    visible: pic.status !== Image.Ready
                    text: pic.status === Image.Error ? "Can't open this picture" : "Loading…"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontLabel
                }

                // Drag to move the picture, scroll to zoom
                MouseArea {
                    anchors.fill: parent
                    enabled: pic.visible
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property point last
                    onPressed: mouse => last = Qt.point(mouse.x, mouse.y)
                    onPositionChanged: mouse => {
                        Settings.cropTo(Settings.cropX - (mouse.x - last.x) / pic.width,
                                        Settings.cropY - (mouse.y - last.y) / pic.height)
                        last = Qt.point(mouse.x, mouse.y)
                    }
                    onWheel: wheel => Settings.cropZoom(Math.pow(0.9, wheel.angleDelta.y / 120))
                }
            }

            KeyHints {
                hints: [["drag", "move"], ["scroll", "zoom"], ["↵", "use"], ["Esc", "cancel"]]
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 8
                Item { Layout.fillWidth: true }
                Repeater {
                    model: [{ label: "Cancel", run: () => Settings.cropClose() },
                            { label: "Use picture", run: () => Settings.cropUse(), main: true }]
                    Rectangle {
                        id: btn
                        required property var modelData
                        implicitWidth: btnLabel.implicitWidth + 20
                        implicitHeight: 28
                        radius: Theme.radiusMedium
                        color: modelData.main || btnMouse.containsMouse ? Theme.accent : Theme.fill
                        opacity: btnMouse.containsMouse && modelData.main ? 0.85 : 1
                        Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
                        UiLabel {
                            id: btnLabel
                            anchors.centerIn: parent
                            text: btn.modelData.label
                            font.pixelSize: Theme.fontLabel
                            font.weight: btn.modelData.main ? Font.DemiBold : Font.Normal
                            color: btn.modelData.main || btnMouse.containsMouse ? Theme.onAccent : Theme.fgDim
                        }
                        MouseArea {
                            id: btnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: btn.modelData.run()
                        }
                    }
                }
            }
        }
    }
}
