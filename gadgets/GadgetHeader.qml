import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// A gadget's header, styled like the shell's section headings (Settings' groups): the name in
// bold accent, its icon beside it, and a dim detail flush right, which fades while the card's
// hover × sits over it.
RowLayout {
    id: head
    property string icon
    property string title
    property string detail
    Layout.fillWidth: true
    Layout.preferredHeight: 18
    spacing: 7
    // The Gadget this header sits in, found up the parent chain
    readonly property Item card: {
        for (let p = parent; p; p = p.parent)
            if (p.closeShown !== undefined) return p
        return null
    }
    Icon { text: parent.icon; size: Theme.iconSmall; color: Theme.accentLight }
    Label {
        text: parent.title
        color: Theme.accentLight
        font.weight: Font.Bold
    }
    Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignRight
        text: parent.detail
        color: Theme.fgDim
        font.pixelSize: Theme.fontSmall
        elide: Text.ElideRight
        opacity: head.card && head.card.closeShown ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
    }
}
