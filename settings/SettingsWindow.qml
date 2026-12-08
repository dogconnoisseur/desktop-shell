import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// The Settings app: an ordinary window (Hyprland tiles it: hypr/shell.lua), a header bar on top, pages
// down the left (you at the top: Profile; then Appearance, About). Picking a theme recolours this window too, as a live preview.
//   h/j/k/l or arrows   move          Enter or Space   use it
//   Tab                 themes / wallpapers             Esc or SUPER+W   close
//   1 / 2 / 3           Profile / Appearance / About    (j/k scroll About)
// Only exists while open.
LazyLoader {
    active: Settings.open

    FloatingWindow {
        id: win
        title: "Settings"
        implicitWidth: 900
        implicitHeight: 660
        minimumSize: Qt.size(320, 280)  // small enough for any tile
        // Narrow tile: the page list shrinks to icons
        readonly property bool compact: width < 720
        color: Theme.ink                 // the terminal's background
        // Closed by the window manager (SUPER+W, the close button): close here too
        onVisibleChanged: if (!visible) Settings.close()

        Item {
            id: content
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
                const k = e.key
                const about = Settings.pageId === "about" && !Settings.inList
                if (Settings.editingName) return              // the name field has the keys
                if (k === Qt.Key_I && Settings.pageId === "profile" && !Settings.inList && Settings.profileSection === 0) {
                    Settings.editingName = true; e.accepted = true; return
                }
                if (k === Qt.Key_Escape) Settings.close()
                else if (k >= Qt.Key_1 && k < Qt.Key_1 + Settings.pages.length) Settings.page = k - Qt.Key_1
                else if (about && (k === Qt.Key_K || k === Qt.Key_Up)) aboutPage.scroll(-60)
                else if (about && (k === Qt.Key_J || k === Qt.Key_Down)) aboutPage.scroll(60)
                else if (about && (k === Qt.Key_Tab || k === Qt.Key_Backtab)) return
                else if (k === Qt.Key_H || k === Qt.Key_Left) Settings.move(-1, 0)
                else if (k === Qt.Key_L || k === Qt.Key_Right) Settings.move(1, 0)
                else if (k === Qt.Key_K || k === Qt.Key_Up) Settings.move(0, -1)
                else if (k === Qt.Key_J || k === Qt.Key_Down) Settings.move(0, 1)
                else if ((k === Qt.Key_Tab || k === Qt.Key_Backtab) && Settings.pageId === "profile") Settings.profileSection = Settings.profileSection ? 0 : 1
                else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) Settings.section = Settings.section ? 0 : (Settings.wallpapers.length ? 1 : 0)
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) Settings.activate()
                else return
                e.accepted = true
            }

            ColumnLayout {
                id: panel
                anchors.fill: parent
                spacing: 0

                // ---- header bar: the app's title and a close button ----
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 56

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: win.compact ? 18 : 24
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Theme.icons.cog
                            size: 16
                            color: Theme.accentLight
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Settings"
                            font.pixelSize: Theme.fontSize + 1
                            font.weight: Font.Bold
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !!Settings.busy
                            text: "Applying…"
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        Rectangle {
                            width: 24; height: 24
                            radius: 12
                            color: closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                            Behavior on color { ColorAnimation { duration: 100 } }
                            Icon {
                                anchors.centerIn: parent
                                text: Theme.icons.close
                                size: 12
                                color: closeMouse.containsMouse ? Theme.fg : Theme.fgDim
                            }
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Settings.close()
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // ---- pages ----
                    ColumnLayout {
                        Layout.preferredWidth: win.compact ? 36 : 170
                        Layout.maximumWidth: win.compact ? 36 : 170
                        Layout.fillWidth: false
                        Layout.fillHeight: true
                        Layout.margins: win.compact ? 10 : 14
                        spacing: 4

                        Repeater {
                            model: Settings.pages
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool active: Settings.page === index
                                // The first entry is you: your picture and name, a little taller
                                readonly property bool isProfile: modelData.id === "profile"
                                Layout.fillWidth: true
                                Layout.bottomMargin: isProfile ? 21 : 0   // room for the line under it
                                implicitHeight: isProfile && !win.compact ? 52 : 36   // square in the narrow list
                                radius: 10
                                // Ring: the keyboard is in the page list
                                border.width: 2
                                border.color: active && Settings.inList ? Theme.accentPalest : "transparent"
                                Behavior on border.color { ColorAnimation { duration: 120 } }
                                color: active ? Qt.rgba(1, 1, 1, 0.08) : pageMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                                Behavior on color { ColorAnimation { duration: 100 } }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: win.compact ? 0 : 10
                                    spacing: 10
                                    // Centred in the narrow list, at the left beside the name otherwise
                                    Item {
                                        visible: isProfile
                                        Layout.fillWidth: win.compact
                                        Layout.fillHeight: true
                                        implicitWidth: av.size
                                        Avatar {
                                            id: av
                                            anchors.centerIn: parent
                                            size: win.compact ? 28 : 34
                                        }
                                    }
                                    ColumnLayout {
                                        visible: isProfile && !win.compact
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Label {
                                            text: Settings.shownName
                                            font.weight: Font.DemiBold
                                            Layout.fillWidth: true
                                        }
                                        Label {
                                            text: "Profile"
                                            color: Theme.fgDim
                                            font.pixelSize: Theme.fontSizeSmall
                                            Layout.fillWidth: true
                                        }
                                    }
                                    Icon {
                                        visible: !isProfile
                                        text: Theme.icons[modelData.icon]; size: 17
                                        color: active ? Theme.accentLight : Theme.fgDim
                                        Layout.alignment: win.compact ? Qt.AlignHCenter : Qt.AlignLeft
                                        Layout.fillWidth: win.compact
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    Label {
                                        visible: !win.compact && !isProfile
                                        text: modelData.name
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                        color: active ? Theme.fg : Theme.fgDim
                                        Layout.fillWidth: true
                                    }
                                }
                                // You, apart from the pages: a line under the profile
                                Rectangle {
                                    visible: isProfile
                                    anchors { top: parent.bottom; topMargin: 10; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
                                    height: 1
                                    color: Qt.rgba(1, 1, 1, 0.08)
                                }
                                MouseArea {
                                    id: pageMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Settings.page = index; Settings.inList = false }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        Label {
                            visible: !win.compact && win.height > 420
                            text: Settings.inList ? "j/k  pages\nl/Enter  open\nEsc  close"
                                : Settings.editingName ? "Enter  save\nEsc  cancel"
                                : Settings.pageId === "about" ? "j/k  scroll\nh  pages\nEsc  close"
                                : Settings.pageId === "profile" ? "h/j/k/l  move\ni/Enter  edit name\nEnter  use picture\nh  pages\nEsc  close"
                                : "h/j/k/l  move\nEnter  use it\nTab  next section\nh  pages\nEsc  close"
                            color: Theme.fgDim
                            font.pixelSize: Theme.fontSizeSmall
                            lineHeight: 1.3
                            Layout.leftMargin: 8
                            Layout.bottomMargin: 4
                        }
                    }

                    Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: Qt.rgba(1, 1, 1, 0.07) }

                    // ---- Profile ----
                    ProfilePage {
                        id: profilePage
                        visible: Settings.pageId === "profile"
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        onDoneEditing: content.forceActiveFocus()
                    }

                    // ---- About ----
                    AboutPage {
                        id: aboutPage
                        visible: Settings.pageId === "about"
                        compact: win.compact
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    // ---- Appearance ----
                    Flickable {
                        id: page
                        visible: Settings.pageId === "appearance"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: body.implicitHeight + 48
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        // Keep the picked item in view when moving with the keyboard
                        function reveal(item) {
                            if (!item) return
                            const y = item.mapToItem(body, 0, 0).y + 24
                            if (y < contentY + 10) contentY = Math.max(0, y - 40)
                            else if (y + item.height > contentY + height - 10) contentY = Math.min(contentHeight - height, y + item.height - height + 40)
                        }
                        Behavior on contentY { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            id: body
                            readonly property int pad: win.compact ? 16 : 26
                            x: pad; y: 16
                            width: page.width - pad * 2
                            spacing: 6

                            Label {
                                text: "Appearance"
                                font.pixelSize: Theme.fontSizeLarge + 2
                                font.weight: Font.DemiBold
                                Layout.bottomMargin: 14
                            }

                            // Theme
                            Label {
                                text: "Theme"
                                color: Theme.accentLight
                                font.weight: Font.Bold
                            }
                            Label {
                                text: "One accent for the shell, Alacritty, Neovim, Zellij, Starship, eza, Yazi, fastfetch and the window border"
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontSizeSmall + 1
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                Layout.bottomMargin: 8
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 14
                                // How many cards fit in a row, for j/k between rows
                                readonly property int columns: Math.max(1, Math.floor((width + spacing) / (112 + spacing)))
                                onColumnsChanged: Settings.themeColumns = columns
                                Component.onCompleted: Settings.themeColumns = columns
                                Repeater {
                                    model: Settings.themes
                                    ThemeCard {
                                        required property var modelData
                                        required property int index
                                        colors: modelData.colors
                                        name: modelData.name
                                        current: modelData.id === Settings.theme
                                        picked: !Settings.inList && Settings.section === 0 && Settings.themeIndex === index
                                        busy: Settings.busy === modelData.id
                                        onHovered: { Settings.inList = false; Settings.section = 0; Settings.themeIndex = index }
                                        onClicked: Settings.applyTheme(modelData.id)
                                    }
                                }
                            }

                            // Wallpaper
                            Label {
                                text: "Wallpaper"
                                color: Theme.accentLight
                                font.weight: Font.Bold
                                Layout.topMargin: 26
                            }
                            Label {
                                text: Settings.wallpapers.length ? "Pictures in ~/Pictures" : "No pictures in ~/Pictures yet: put PNG or JPEG images there"
                                color: Theme.fgDim
                                font.pixelSize: Theme.fontSizeSmall + 1
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                Layout.bottomMargin: 8
                            }
                            Grid {
                                id: walls
                                // Wallpapers about 200-300px wide, however big the tile is
                                columns: Math.max(1, Math.min(6, Math.floor((body.width + spacing) / 230)))
                                onColumnsChanged: Settings.wallColumns = columns
                                Component.onCompleted: Settings.wallColumns = columns
                                spacing: 12
                                readonly property real cellW: Math.floor((body.width - spacing * (columns - 1)) / columns)
                                Repeater {
                                    id: wallRepeater
                                    model: Settings.wallpapers
                                    WallpaperTile {
                                        required property string modelData
                                        required property int index
                                        width: walls.cellW
                                        height: Math.round(walls.cellW * 10 / 16)
                                        path: modelData
                                        current: modelData === Settings.wallpaper
                                        picked: !Settings.inList && Settings.section === 1 && Settings.wallIndex === index
                                        busy: Settings.busy === modelData
                                        onHovered: { Settings.inList = false; Settings.section = 1; Settings.wallIndex = index }
                                        onClicked: Settings.setWallpaper(modelData)
                                    }
                                }
                            }
                        }

                        Connections {
                            target: Settings
                            function onWallIndexChanged() { if (Settings.section === 1) page.reveal(wallRepeater.itemAt(Settings.wallIndex)) }
                            function onSectionChanged() { if (Settings.section === 0) page.contentY = 0; else page.reveal(wallRepeater.itemAt(Settings.wallIndex)) }
                        }
                    }
                }
            }
        }
    }
}
