import QtQuick
import qs.config

// A few lines of Lua as Neovim shows them in a theme: tab line, line numbers, the current line,
// the code colours and a status line, all in that theme's colours. Settings shows the theme
// under the pointer (or picked with the keyboard) here, before it's applied. The keyboard stops
// on it between the code colours and the wallpapers: a ring marks it then, as on the cards.
Rectangle {
    id: box
    property var colors: ({})
    property string name: ""
    property bool picked: false       // the keyboard (or the pointer) is on it: a ring, as on the cards
    signal hovered()
    function c(key, fallback) { return colors?.[key] ?? fallback }

    // Neovim's code colours in this theme (themes/<id>.json, code*; themes/templates/nvim-theme.lua)
    readonly property var syn: ({
        k: c("codePurple", "#d79ef0"),   // keywords
        f: c("codeBlue", "#73a0ff"),     // functions
        s: c("codeGreen", "#9cc5a1"),    // strings
        n: c("codeOrange", "#f0a45a"),   // numbers, nil, true
        b: c("codeCyan", "#6cb6e6"),     // built-ins
        r: c("codeRed", "#ff7f9a"),      // errors
    })
    // Each line: [kind, text] pieces; kind t is plain text, c a comment
    readonly property var code: [
        [["c", "-- Islet: try a theme before using it"]],
        [["k", "local"], ["t", " theme = "], ["b", "require"], ["t", "("], ["s", "\"islet.theme\""], ["t", ")"]],
        [],
        [["k", "local function"], ["t", " "], ["f", "apply"], ["t", "(name, opts)"]],
        [["t", "  opts = opts "], ["k", "or"], ["t", " { reload = "], ["n", "true"], ["t", ", fade = "], ["n", "0.25"], ["t", " }"]],
        [["t", "  "], ["k", "if not"], ["t", " theme."], ["f", "exists"], ["t", "(name) "], ["k", "then"]],
        [["t", "    "], ["k", "return"], ["t", " "], ["n", "nil"], ["t", ", "], ["s", "\"no theme \""], ["t", " .. name"]],
        [["t", "  "], ["k", "end"]],
        [["t", "  "], ["k", "return"], ["t", " theme."], ["f", "set"], ["t", "(name, opts)"]],
        [["k", "end"]],
    ]
    readonly property int currentLine: 9
    property int size: 11
    property string fontFamily: Theme.font   // the terminal's, as Neovim would show it

    function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/ /g, "&nbsp;") }
    function html(line) {
        return line.map(([kind, text]) => {
            const col = kind === "t" ? c("text", "#c0bccc") : kind === "c" ? c("codeComment", c("grey5", "#7d7790")) : syn[kind]
            return "<font color=\"" + col + "\">" + esc(text) + "</font>"
        }).join("")
    }

    implicitHeight: tabs.height + lines.height + status.height + 12 + 2 * Theme.focusWidth
    color: "transparent"
    HoverHandler { onHoveredChanged: if (hovered) box.hovered() }
    clip: true

    // The editor, with the tab line and status line in a darker shade (their contents below)
    CardFill {
        color: box.c("bg", "#26232e")
        barColor: box.c("bgDarkest", "#201d27")
        topBar: tabs.y + tabs.height
        bottomBar: status.height + Theme.focusWidth
        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
        Behavior on barColor { ColorAnimation { duration: Theme.motionFast } }
    }

    // Tab line: one open buffer
    Item {
        id: tabs
        x: Theme.focusWidth; y: Theme.focusWidth
        width: parent.width - 2 * Theme.focusWidth; height: 24
        Rectangle {
            x: 12; height: parent.height
            width: tabName.implicitWidth + 20
            color: box.c("bg", "#26232e")
            Rectangle { width: parent.width; height: 2; color: box.c("accentLight", "#b49dff") }
            Text {
                id: tabName
                anchors.centerIn: parent
                text: "theme.lua"
                font.family: box.fontFamily
                font.pixelSize: box.size
                color: box.c("textActive", "#c4c0d0")
            }
        }
        Text {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: box.name
            font.family: box.fontFamily
            font.pixelSize: box.size
            font.weight: Font.DemiBold
            color: box.c("accentLight", "#b49dff")
        }
    }

    // Gutter and code
    Column {
        id: lines
        x: Theme.focusWidth; y: tabs.y + tabs.height + 6
        width: parent.width - 2 * Theme.focusWidth
        Repeater {
            model: box.code
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool cur: index + 1 === box.currentLine
                width: lines.width; height: box.size + 7
                color: cur ? box.c("bgRaised", "#2e2a37") : "transparent"
                Text {
                    width: 26
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: index + 1
                    font.family: box.fontFamily
                    font.pixelSize: box.size
                    color: parent.cur ? box.c("accentLight", "#b49dff") : box.c("grey3", "#5b566b")
                }
                Text {
                    x: 38
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 44
                    clip: true
                    textFormat: Text.StyledText
                    text: box.html(modelData)
                    font.family: box.fontFamily
                    font.pixelSize: box.size
                }
            }
        }
    }

    // Status line: the mode in the accent, the file type and place on the right
    Item {
        id: status
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.focusWidth }
        height: 24
        Rectangle {
            x: 8; anchors.verticalCenter: parent.verticalCenter
            width: mode.implicitWidth + 16; height: 16; radius: 8
            color: box.c("accentLight", "#b49dff")
            Text {
                id: mode
                anchors.centerIn: parent
                text: "NORMAL"
                font.family: box.fontFamily
                font.pixelSize: box.size - 2
                font.weight: Font.Bold
                color: box.c("bgDarkest", "#201d27")
            }
        }
        Text {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: "lua   " + box.currentLine + ":3"
            font.family: box.fontFamily
            font.pixelSize: box.size
            color: box.c("grey6", "#8e8a9c")
        }
    }

    CardRing { on: box.picked }
}
