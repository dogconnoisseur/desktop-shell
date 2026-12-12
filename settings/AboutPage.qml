import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Settings' About page: the shell's name, version and theme, then this computer's hardware and
// software (Settings reads them from fastfetch when the page opens). j/k scroll.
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
    Behavior on contentY { enabled: !touchpad.active; SmoothedAnimation { duration: Theme.motionFast; velocity: -1 } }

    property bool compact: false
    function scroll(dy) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + dy)) }

    readonly property string themeName: (Settings.themes.find(t => t.id === Settings.theme) || {}).name || ""

    ColumnLayout {
        id: body
        readonly property int pad: page.compact ? 16 : 26
        x: pad; y: 16
        width: page.width - pad * 2
        spacing: 6

        UiLabel {
            text: "About"
            font.pixelSize: Theme.fontHeading
            font.weight: Font.DemiBold
            Layout.bottomMargin: 14
        }

        // ---- the shell ----
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 76
            radius: Theme.radiusLarge
            color: Theme.well
            border.width: 1
            border.color: Theme.hairline
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14
                Rectangle {
                    implicitWidth: 48; implicitHeight: 48
                    radius: Theme.radiusLarge
                    color: Theme.accent
                    Icon { anchors.centerIn: parent; text: Theme.icons.cog; size: Theme.iconHuge; color: Theme.onAccent }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    UiLabel {
                        text: "Islet"
                        font.pixelSize: Theme.fontTitle
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    UiLabel {
                        mono: true
                        text: [Settings.shellVersion, page.themeName ? page.themeName + " theme" : ""].filter(v => v).join("  ·  ")
                        color: Theme.fgDim
                        font.pixelSize: Theme.fontLabel
                        Layout.fillWidth: true
                    }
                }
            }
        }

        AboutCard {
            title: "This computer"
            rows: Settings.computer
            Layout.topMargin: 22
        }
        AboutCard {
            title: "Software"
            rows: Settings.software.concat(Settings.quickshellVersion ? [{ label: "Quickshell", value: Settings.quickshellVersion }] : [])
            Layout.topMargin: 22
        }
        AboutCard {
            title: "Time"
            rows: Settings.times
            visible: Settings.times.length > 0
            Layout.topMargin: 22
        }
    }

    component AboutCard: ColumnLayout {
        id: card
        property string title
        property var rows: []
        Layout.fillWidth: true
        spacing: 8

        UiLabel {
            text: card.title
            color: Theme.fgDim
            font.weight: Font.DemiBold
            font.pixelSize: Theme.fontSmall
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(44, list.implicitHeight)
            radius: Theme.radiusLarge
            color: Theme.well
            border.width: 1
            border.color: Theme.hairline

            UiLabel {
                visible: !card.rows.length
                anchors.centerIn: parent
                text: "Reading…"
                color: Theme.fgDim
            }
            Column {
                id: list
                width: parent.width
                Repeater {
                    model: card.rows
                    Item {
                        required property var modelData
                        required property int index
                        width: list.width
                        height: Math.max(40, value.implicitHeight + 20)
                        Rectangle {
                            visible: index > 0
                            anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                            height: 1
                            color: Theme.hairline
                        }
                        UiLabel {
                            id: label
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(110, parent.width * 0.35)
                            text: modelData.label
                            color: Theme.fgDim
                        }
                        UiLabel {
                            mono: true
                            id: value
                            anchors { left: label.right; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            horizontalAlignment: Text.AlignRight
                            text: modelData.value
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                }
            }
        }
    }
}
