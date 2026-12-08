import QtQuick
import qs.config

// The keys a pop-up or page takes, shown the same way everywhere: each key bright (in the
// terminal font), what it does dim, " · " between them, or one per line (`stacked`).
//   KeyHints { hints: [["↵", "use"], ["m", "mute"], ["Esc", "close"]] }
// An entry with only a word (["Password"]) is shown dim, as a lead-in. Falsy entries are skipped,
// so a hint can come and go: cond ? ["x", "forget"] : null
Label {
    property var hints: []
    property bool stacked: false

    textFormat: Text.StyledText
    color: Theme.fgDim
    font.pixelSize: Theme.fontCaption
    lineHeight: stacked ? 1.3 : 1

    function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
    text: hints.filter(h => h).map(h => h.length < 2 ? esc(h[0])
        : `<font face="${Theme.font}" color="${Theme.fg}">${esc(h[0])}</font>&nbsp;&nbsp;${esc(h[1])}`)
        .join(stacked ? "<br>" : "&nbsp;&nbsp;·&nbsp;&nbsp;")
}
