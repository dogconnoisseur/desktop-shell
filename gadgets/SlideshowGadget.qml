import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// A photo frame cycling through your pictures (Config.slideshowDir, screenshots left out)
// every 20 seconds, in a lavender glass frame. Hover for the control bar: back,
// pause/play, next, and open.
Gadget {
    id: s
    key: "slideshow"
    w: 252
    h: 180

    property var pics: []
    property int index: 0
    property bool paused: false
    readonly property string current: pics.length ? pics[index % pics.length] : ""

    Process {
        id: scan
        running: true
        command: ["sh", "-c", 'find "$1" -maxdepth 3 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) -not -path "*/Screenshots/*" | shuf', "sh", Config.slideshowDir]
        stdout: StdioCollector { onStreamFinished: s.pics = text.split("\n").filter(p => p !== "") }
    }
    Timer { interval: 600000; running: true; repeat: true; onTriggered: if (!scan.running) scan.running = true }

    function go(step) {
        if (s.pics.length < 2) return
        fade.step = step
        fade.restart()
    }
    Timer { interval: 20000; running: s.pics.length > 1 && !s.paused && !s.hovered; repeat: true; onTriggered: s.go(1) }

    Glass { anchors.fill: parent; radius: 16 }

    Rectangle {
        id: mat
        anchors { fill: parent; margins: 9 }
        color: "#b7a8f3"
        clip: true
        Image {
            id: photo
            anchors.fill: parent
            source: s.current ? "file://" + s.current : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 480
            smooth: true
        }
        SequentialAnimation {
            id: fade
            property int step: 1
            NumberAnimation { target: photo; property: "opacity"; to: 0; duration: 350 }
            ScriptAction { script: s.index = (s.index + fade.step + s.pics.length) % s.pics.length }
            PauseAnimation { duration: 60 }
            NumberAnimation { target: photo; property: "opacity"; to: 1; duration: 450 }
        }
        Text {
            anchors.centerIn: parent
            visible: s.pics.length === 0 && !scan.running
            text: "No pictures in " + Config.slideshowDir.replace(Quickshell.env("HOME"), "~")
            color: "#3b2f73"
            font.family: Theme.font
            font.pixelSize: 12
        }

        // Control bar along the bottom, on hover
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 32
            opacity: s.hovered && s.pics.length > 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0.36, 0.29, 0.70, 0.75) }
                GradientStop { position: 1; color: Qt.rgba(0.22, 0.17, 0.48, 0.9) }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top }
                        height: 1; color: Qt.rgba(1, 1, 1, 0.2) }
            Row {
                anchors.centerIn: parent
                spacing: 14
                Repeater {
                    model: [
                        { glyph: "\u{F04AE}", act: "back" },
                        { glyph: s.paused ? "\u{F040A}" : "\u{F03E4}", act: "pause" },
                        { glyph: "\u{F04AD}", act: "next" },
                        { glyph: "\u{F03CC}", act: "open" }
                    ]
                    Text {
                        required property var modelData
                        text: modelData.glyph
                        font.family: Theme.font
                        font.pixelSize: modelData.act === "pause" ? 20 : 17
                        anchors.verticalCenter: parent.verticalCenter
                        color: ctl.containsMouse ? "#f6d2ff" : "white"
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.6)
                        MouseArea {
                            id: ctl
                            anchors.fill: parent
                            anchors.margins: -5
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.act === "back") s.go(-1)
                                else if (modelData.act === "next") s.go(1)
                                else if (modelData.act === "pause") s.paused = !s.paused
                                else if (s.current) Quickshell.execDetached(["xdg-open", s.current])
                            }
                        }
                    }
                }
            }
        }
    }
}
