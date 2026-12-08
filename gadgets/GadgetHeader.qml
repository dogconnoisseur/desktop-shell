import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// A gadget's header, styled like the shell's section headings (Settings' groups): the name in
// bold accent, its icon beside it, and a dim detail at the right.
RowLayout {
    property string icon
    property string title
    property string detail
    Layout.fillWidth: true
    Layout.preferredHeight: 18
    spacing: 7
    Icon { text: parent.icon; size: Theme.iconSmall; color: Theme.accentLight }
    Label {
        text: parent.title
        color: Theme.accentLight
        font.weight: Font.Bold
    }
    Label {
        Layout.fillWidth: true
        Layout.rightMargin: 24   // the × on hover
        horizontalAlignment: Text.AlignRight
        text: parent.detail
        color: Theme.fgDim
        font.pixelSize: Theme.fontSmall
        elide: Text.ElideRight
    }
}
