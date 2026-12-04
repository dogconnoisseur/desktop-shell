import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

// GitHub at a glance: contribution graph (last 20 weeks, in the violet theme), counts for
// reviews waiting on you / your open PRs / unread notifications, and the PRs themselves.
// Data comes from scripts/github.py via the gh CLI, refreshed every 10 minutes.
Card {
    id: card
    title: "GitHub"

    property var data: ({})
    readonly property bool ready: data.login !== undefined
    readonly property var list: ready ? data.reviews.items.map(i => Object.assign({ review: true }, i))
                                         .concat(data.prs.items) : []

    function open(url) { Quickshell.execDetached(["xdg-open", url]) }

    Process {
        id: fetch
        command: [Quickshell.shellDir + "/scripts/github.py"]
        stdout: StdioCollector {
            onStreamFinished: { try { card.data = JSON.parse(text) } catch (e) {} }
        }
    }
    // Every 10 minutes; every 30 seconds until it works (e.g. right after you sign in)
    Timer { interval: card.ready ? 600000 : 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: if (!fetch.running) fetch.running = true }

    // "@login · 1,234 this year" next to the title
    Label {
        parent: card
        anchors { top: parent.top; right: parent.right; topMargin: 15; rightMargin: 18 }
        visible: card.ready
        text: card.ready ? "@" + card.data.login + "  ·  " + card.data.total.toLocaleString(Qt.locale(), "f", 0) + " this year" : ""
        color: Theme.fgDim
        font.pixelSize: Theme.fontSizeSmall
    }

    // Not set up yet
    Column {
        anchors.centerIn: parent
        visible: !card.ready
        spacing: 6
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: card.data.error === "install" ? "Install the GitHub CLI"
                : card.data.error === "login" ? "Sign in to GitHub"
                : card.data.error ? "Couldn't reach GitHub" : "Loading…"
            color: Theme.fgDim
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: card.data.error === "install" || card.data.error === "login"
            text: card.data.error === "install" ? "sudo pacman -S github-cli" : "gh auth login"
            color: Theme.fgFaint
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    ColumnLayout {
        anchors.fill: parent
        visible: card.ready
        spacing: 10

        // Contribution graph: one column per week, Sunday at the top
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 3
            Repeater {
                model: card.ready ? card.data.weeks : []
                Column {
                    required property var modelData
                    spacing: 3
                    Repeater {
                        model: modelData
                        Rectangle {
                            required property int modelData
                            width: 12; height: 12; radius: 3
                            color: modelData === 0 ? Qt.rgba(1, 1, 1, 0.07)
                                 : Qt.alpha(Theme.accent, [0, 0.35, 0.55, 0.78, 1][modelData])
                        }
                    }
                }
            }
        }

        // Reviews waiting / your PRs / unread notifications
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: card.ready ? [
                    { label: "Reviews", n: card.data.reviews.count, url: "https://github.com/pulls/review-requested", hot: card.data.reviews.count > 0 },
                    { label: "My PRs", n: card.data.prs.count, url: "https://github.com/pulls", hot: false },
                    { label: "Inbox", n: card.data.unread, url: "https://github.com/notifications", hot: false }
                ] : []
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 26
                    radius: 13
                    color: chip.containsMouse ? Qt.rgba(1, 1, 1, 0.16)
                         : modelData.hot ? Qt.alpha(Theme.accent, 0.35) : Qt.rgba(1, 1, 1, 0.08)
                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Label { text: modelData.n; font.weight: Font.Bold; font.pixelSize: Theme.fontSizeSmall + 1 }
                        Label { text: modelData.label; color: Theme.fgDim; font.pixelSize: Theme.fontSizeSmall + 1 }
                    }
                    MouseArea {
                        id: chip
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.open(modelData.url)
                    }
                }
            }
        }

        // The pull requests: review requests first (violet dot), then yours
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 2
            model: card.list
            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                height: 34
                radius: 8
                color: row.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 8
                    Rectangle {
                        implicitWidth: 6; implicitHeight: 6; radius: 3
                        color: modelData.review ? Theme.accent : Qt.rgba(1, 1, 1, 0.3)
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label { Layout.fillWidth: true; text: modelData.title; font.pixelSize: Theme.fontSizeSmall + 1 }
                        Label {
                            Layout.fillWidth: true
                            text: modelData.repo + " #" + modelData.number + (modelData.review ? "  ·  review requested" : "")
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontSizeSmall - 1
                        }
                    }
                }
                MouseArea {
                    id: row
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.open(modelData.url)
                }
            }
            Label {
                anchors.centerIn: parent
                visible: card.ready && card.list.length === 0
                text: "No open pull requests"
                color: Theme.fgFaint
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}
