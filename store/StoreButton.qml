import QtQuick
import qs.config
import qs.settings

// A button in the Software app: accent for the main action, red text for Remove (red all over
// once armed: "Sure?"), dimmed while it can't be pressed (Installing…). `hint` is its key.
Rectangle {
    id: db
    property string label: ""
    property string hint: ""
    property bool accent: false
    property bool soft: false           // an accent button at rest: the accent only in its text
    property bool danger: false
    property bool dim: false
    property bool armedState: false
    signal clicked()
    implicitWidth: dbRow.implicitWidth + 24
    implicitHeight: 32
    radius: Theme.radiusMedium
    color: armedState ? Theme.red : dim ? Theme.fill
         : accent && soft && !dbMouse.containsMouse ? Theme.fill
         : accent ? (dbMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent)
         : dbMouse.containsMouse ? (danger ? Theme.dangerFill : Theme.hover) : Theme.fill
    Behavior on color { ColorAnimation { duration: Theme.motionQuick } }
    Row {
        id: dbRow
        anchors.centerIn: parent
        spacing: 7
        UiLabel {
            text: db.label
            font.weight: Font.DemiBold
            font.pixelSize: Theme.fontLabel
            color: db.accent && db.soft && !dbMouse.containsMouse && !db.armedState ? Theme.accentLight
                 : db.armedState || (db.accent && !db.dim) ? Theme.onAccent : db.danger ? Theme.red : db.dim ? Theme.fgDim : Theme.fg
        }
        UiLabel {
            visible: !!db.hint && !db.dim
            text: db.hint
            mono: true
            font.pixelSize: Theme.fontSmall
            opacity: 0.6
            color: db.armedState || db.accent ? Theme.onAccent : Theme.fgDim
        }
    }
    MouseArea { id: dbMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: db.dim ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: if (!db.dim) db.clicked() }
}
