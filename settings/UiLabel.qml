import QtQuick
import qs.config
import qs.components

// The Settings app's text: an interface font (Theme.uiFont), easier to read in sentences than the
// terminal font. `mono` keeps the terminal font for technical values (versions, paths, key caps,
// sizes), where it reads as deliberate and ties the app to the terminal.
Label {
    property bool mono: false
    font.family: mono ? Theme.font : Theme.uiFont
    // The interface font looks smaller than the terminal font at the same size: 1 px more,
    // whatever size the label asks for (the sizes are all fixed, so once is enough)
    Component.onCompleted: if (!mono) font.pixelSize += Theme.uiFontBump
}
