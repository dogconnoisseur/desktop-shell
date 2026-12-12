import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Settings' Shortcuts page: every key binding (config/Shortcuts.qml, the same list as the
// SUPER+/ cheat sheet), a card per group, the keys as key caps. j/k scroll. A shortcut opened
// from the search scrolls into view and lights up for a moment.
Flickable {
    id: page
    // Scrolled past its title: the header shows it instead (Settings.titleUp)
    onContentYChanged: if (visible) Settings.titleUp = contentY > 40
    onVisibleChanged: if (visible) Settings.titleUp = contentY > 40
    TouchpadMomentum { id: touchpad }   // touchpad swipes coast on
    ScrollThumb { flick: page }
    PageIn { target: page }   // fades in when shown
    contentHeight: body.implicitHeight + 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    // Keys glide the page; a touchpad moves it itself (an animation there would lag and stop its coasting)
    Behavior on contentY { enabled: !touchpad.active; SmoothedAnimation { duration: Theme.motionMedium; velocity: -1 } }

    property bool compact: false
    function scroll(dy) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + dy)) }

    property string lit: ""                 // the shortcut lit up after a search
    Timer { id: unlight; interval: 1600; onTriggered: page.lit = "" }
    Connections {
        target: Settings
        function onShortcutFocusChanged() {
            if (!Settings.shortcutFocus) return
            page.lit = Settings.shortcutFocus
            unlight.restart()
            Qt.callLater(() => {
                const row = page.rows[Settings.shortcutFocus]
                if (!row) return
                const y = row.mapToItem(body, 0, 0).y + body.y
                page.contentY = Math.max(0, Math.min(Math.max(0, page.contentHeight - page.height), y - page.height / 3))
            })
        }
    }
    property var rows: ({})                 // shortcut text -> its row, to scroll to

    ColumnLayout {
        id: body
        readonly property int pad: page.compact ? 16 : 26
        x: pad; y: 16
        width: page.width - pad * 2
        spacing: 6

        UiLabel {
            text: "Shortcuts"
            font.pixelSize: Theme.fontHeading
            font.weight: Font.DemiBold
            Layout.bottomMargin: 14
        }

        Repeater {
            model: Shortcuts.groups
            ColumnLayout {
                id: group
                required property var modelData
                Layout.fillWidth: true
                Layout.topMargin: 14
                spacing: 8

                UiLabel {
                    text: group.modelData.title
                    color: Theme.fgDim
                    font.weight: Font.DemiBold
                    font.pixelSize: Theme.fontSmall
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: list.implicitHeight
                    radius: Theme.radiusLarge
                    color: Theme.well
                    border.width: 1
                    border.color: Theme.hairline

                    Column {
                        id: list
                        width: parent.width
                        Repeater {
                            model: group.modelData.items
                            Item {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property bool lit: page.lit === modelData.text
                                width: list.width
                                height: Math.max(42, what.implicitHeight + 18, caps.height + 16)
                                Component.onCompleted: page.rows[modelData.text] = row

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: Theme.radiusLarge - 3
                                    color: Qt.alpha(Theme.accent, 0.22)
                                    opacity: row.lit ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: Theme.motionSlow } }
                                }
                                Rectangle {
                                    visible: row.index > 0
                                    anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                                    height: 1
                                    color: Theme.fill
                                }
                                UiLabel {
                                    id: what
                                    anchors { left: parent.left; leftMargin: 14; right: caps.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    text: row.modelData.text
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideNone
                                }
                                // The keys, as key caps joined by +
                                Flow {
                                    id: caps
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                    width: Math.min(implicitCapsWidth, parent.width * 0.55)
                                    readonly property real implicitCapsWidth: {
                                        let w = 0
                                        for (let i = 0; i < children.length; i++) w += children[i].width + (i ? spacing : 0)
                                        return w + 1
                                    }
                                    layoutDirection: Qt.RightToLeft
                                    spacing: 5
                                    Repeater {
                                        // Right to left, so last key first
                                        model: row.modelData.keys.slice().reverse()
                                        Rectangle {
                                            required property string modelData
                                            width: cap.implicitWidth + 14
                                            height: 24
                                            radius: Theme.radiusSmall
                                            color: Theme.fill
                                            border.width: 1
                                            border.color: Theme.hairline
                                            Rectangle {   // the key's lower edge
                                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                                                height: 2
                                                radius: 1
                                                color: Qt.rgba(0, 0, 0, 0.18)
                                            }
                                            UiLabel {
                                                mono: true
                                                id: cap
                                                anchors.centerIn: parent
                                                anchors.verticalCenterOffset: -1
                                                text: modelData
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Font.DemiBold
                                                color: Theme.fg
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
