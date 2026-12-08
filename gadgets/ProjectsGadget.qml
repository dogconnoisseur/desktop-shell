import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

// Your projects that need a commit or a push (scripts/projects: each git repo in
// ~/Documents/Projects, local only, no fetch): files changed, commits to push, or a branch
// that's never been pushed. Click one for a terminal there. Every 5 minutes, and whenever the
// gadgets come to the front (SUPER+G).
Gadget {
    id: pj
    key: "projects"
    w: 236
    h: Math.max(48, col.implicitHeight)

    property var list: []         // [{ name, path, branch, changed, ahead, upstream }]
    readonly property var todo: list.filter(p => p.changed > 0 || p.ahead > 0 || !p.upstream)
    readonly property int maxRows: 5

    function refresh() { if (!scan.running) scan.running = true }
    Process {
        id: scan
        command: [Quickshell.shellDir + "/scripts/projects"]
        stdout: StdioCollector { onStreamFinished: { try { pj.list = JSON.parse(text) } catch (e) {} } }
    }
    Timer { interval: 300000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pj.refresh() }

    function what(p) {
        return [p.changed ? p.changed + " changed" : "", p.ahead ? p.ahead + " to push" : "",
                !p.upstream ? "never pushed" : ""].filter(s => s).join("  ·  ")
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Icon { text: Theme.icons.git; size: Theme.iconMedium; color: Theme.icon }
            Label {
                Layout.fillWidth: true
                text: "Projects"
                font.weight: Font.DemiBold
            }
            Label {
                Layout.rightMargin: 26   // the × on hover
                text: pj.todo.length ? pj.todo.length + " to tidy" : ""
                color: Theme.fgDim
                font.pixelSize: Theme.fontSmall
            }
        }

        Repeater {
            model: pj.todo.slice(0, pj.maxRows)
            Rectangle {
                id: row
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Theme.radiusMedium
                color: rowMouse.containsMouse ? Theme.hover : "transparent"
                ColumnLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    spacing: 0
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Label {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            font.pixelSize: Theme.fontLabel
                            elide: Text.ElideRight
                        }
                        Label {
                            text: row.modelData.branch
                            color: Theme.fgMuted
                            font.pixelSize: Theme.fontCaption
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: pj.what(row.modelData)
                        color: row.modelData.ahead || !row.modelData.upstream ? Theme.accentLight : Theme.fgDim
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["alacritty", "--working-directory", row.modelData.path])
                }
            }
        }
        Label {
            visible: pj.todo.length > pj.maxRows
            Layout.leftMargin: 8
            text: "and " + (pj.todo.length - pj.maxRows) + " more"
            color: Theme.fgMuted
            font.pixelSize: Theme.fontCaption
        }
        Label {
            visible: pj.list.length > 0 && pj.todo.length === 0
            Layout.leftMargin: 8
            text: "Everything's committed and pushed"
            color: Theme.fgDim
            font.pixelSize: Theme.fontLabel
        }
    }
}
