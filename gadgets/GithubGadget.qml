import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// Your GitHub contributions: the last 20 weeks (a column per week, Sunday at the top) in the
// accent colour, and this year's total. Click it for your profile. Data from Github (shared
// with the dashboard's row), refreshed every 10 minutes.
Gadget {
    id: gh
    key: "github"
    readonly property int cell: 11
    readonly property int gap: 3
    w: 20 * (cell + gap) - gap
    h: 7 * (cell + gap) - gap + 28

    TapHandler {
        enabled: Github.ready
        onTapped: Quickshell.execDetached(["xdg-open", "https://github.com/" + Github.login])
    }
    HoverHandler { cursorShape: Github.ready ? Qt.PointingHandCursor : Qt.ArrowCursor }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        GadgetHeader {
            icon: Theme.icons.github
            title: "GitHub"
            detail: Github.ready ? Github.total.toLocaleString(Qt.locale(), "f", 0) + " this year" : ""
        }
        Item { Layout.preferredHeight: 12 }

        // The graph; or why there's none
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Row {
                visible: Github.ready
                spacing: gh.gap
                Repeater {
                    model: Github.weeks
                    Column {
                        required property var modelData
                        spacing: gh.gap
                        Repeater {
                            model: modelData
                            Rectangle {
                                required property int modelData
                                width: gh.cell; height: gh.cell
                                radius: 3
                                color: modelData === 0 ? Theme.fill
                                     : Qt.alpha(Theme.accent, [0, 0.35, 0.55, 0.78, 1][modelData])
                            }
                        }
                    }
                }
            }
            Label {
                anchors.centerIn: parent
                visible: !Github.ready
                text: Github.data.error === "install" ? "Install the GitHub CLI (github-cli)"
                    : Github.data.error === "login" ? "Sign in: gh auth login"
                    : Github.data.error ? "Couldn't reach GitHub" : "Loading…"
                color: Theme.fgDim
                font.pixelSize: Theme.fontLabel
            }
        }
    }
}
