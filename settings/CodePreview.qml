import QtQuick
import qs.config

// A few lines of Lua as Neovim shows them in a theme: tab line, line numbers, the current line,
// the code colours and a status line, all in that theme's colours. Settings shows the theme
// under the pointer (or picked with the keyboard) here, before it's applied. It has a cursor
// you can move with the keyboard (h/j/k/l, as in Neovim) or put on a line with a click.
Rectangle {
    id: box
    property var colors: ({})
    property string name: ""
    property bool focused: false      // the keyboard is here: the cursor shows
    property int line: 9              // the cursor, from 1
    property int col: 3
    signal picked(int line, int col)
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
    readonly property int currentLine: line
    readonly property int size: 11
    function plain(l) { return l.map(p => p[1]).join("") }
    readonly property var lengths: code.map(l => plain(l).length)

    function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/ /g, "&nbsp;") }
    function html(line) {
        return line.map(([kind, text]) => {
            const col = kind === "t" ? c("text", "#c0bccc") : kind === "c" ? c("codeComment", c("grey5", "#7d7790")) : syn[kind]
            return "<font color=\"" + col + "\">" + esc(text) + "</font>"
        }).join("")
    }

    implicitHeight: tabs.height + lines.height + status.height + 12
    // Widths of text in the code's font, for where a click lands
    TextMetrics { id: probe; font.family: Theme.font; font.pixelSize: box.size }
    QtObject {
        id: measure
        function width(t) { probe.text = t.replace(/ /g, "\u00a0"); return probe.advanceWidth }
    }
    radius: Theme.radiusLarge
    color: c("bg", "#26232e")
    border.width: 1
    border.color: Theme.hairline
    clip: true
    Behavior on color { ColorAnimation { duration: Theme.motionFast } }

    // Tab line: one open buffer
    Rectangle {
        id: tabs
        x: 1; y: 1
        width: parent.width - 2; height: 24
        topLeftRadius: 11; topRightRadius: 11
        color: box.c("bgDarkest", "#201d27")
        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
        Rectangle {
            x: 12; height: parent.height
            width: tabName.implicitWidth + 20
            color: box.c("bg", "#26232e")
            Rectangle { width: parent.width; height: 2; color: box.c("accentLight", "#b49dff") }
            Text {
                id: tabName
                anchors.centerIn: parent
                text: "theme.lua"
                font.family: Theme.font
                font.pixelSize: box.size
                color: box.c("textActive", "#c4c0d0")
            }
        }
        Text {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: box.name
            font.family: Theme.font
            font.pixelSize: box.size
            font.weight: Font.DemiBold
            color: box.c("accentLight", "#b49dff")
        }
    }

    // Gutter and code
    Column {
        id: lines
        x: 1; y: tabs.y + tabs.height + 6
        width: parent.width - 2
        Repeater {
            model: box.code
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool cur: index + 1 === box.currentLine
                width: lines.width; height: 18
                color: cur ? box.c("bgRaised", "#2e2a37") : "transparent"
                Text {
                    width: 26
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: index + 1
                    font.family: Theme.font
                    font.pixelSize: box.size
                    color: parent.cur ? box.c("accentLight", "#b49dff") : box.c("grey3", "#5b566b")
                }
                // The cursor: a block over its character, as Neovim draws it in normal mode
                Rectangle {
                    id: cursor
                    readonly property string text: box.plain(parent.modelData)
                    visible: parent.cur && box.focused
                    x: 38 + before.advanceWidth
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(6, under.advanceWidth); height: 15
                    color: box.c("accentLight", "#b49dff")
                    opacity: 0.85
                    TextMetrics { id: before; font.family: Theme.font; font.pixelSize: box.size; text: cursor.text.slice(0, box.col - 1).replace(/ /g, "\u00a0") }
                    TextMetrics { id: under; font.family: Theme.font; font.pixelSize: box.size; text: (cursor.text[box.col - 1] ?? " ").replace(/ /g, "\u00a0") }
                }
                Text {
                    id: codeText
                    x: 38
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 44
                    clip: true
                    textFormat: Text.StyledText
                    text: box.html(modelData)
                    font.family: Theme.font
                    font.pixelSize: box.size
                }
                // A click puts the cursor on this line, at the character under the pointer
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: mouse => {
                        const t = box.plain(parent.modelData)
                        let c = 1
                        while (c < t.length && measure.width(t.slice(0, c)) < mouse.x - 38) c++
                        box.picked(parent.index + 1, c)
                    }
                }
            }
        }
    }

    // Status line: the mode in the accent, the file type and place on the right
    Rectangle {
        id: status
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
        height: 24
        bottomLeftRadius: 11; bottomRightRadius: 11
        color: box.c("bgDarkest", "#201d27")
        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
        Rectangle {
            x: 8; anchors.verticalCenter: parent.verticalCenter
            width: mode.implicitWidth + 16; height: 16; radius: 8
            color: box.c("accentLight", "#b49dff")
            Text {
                id: mode
                anchors.centerIn: parent
                text: "NORMAL"
                font.family: Theme.font
                font.pixelSize: box.size - 2
                font.weight: Font.Bold
                color: box.c("bgDarkest", "#201d27")
            }
        }
        Text {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: "lua   " + box.line + ":" + box.col
            font.family: Theme.font
            font.pixelSize: box.size
            color: box.c("grey6", "#8e8a9c")
        }
    }
}
