import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.config
import qs.services
import qs.components

View {
    id: v
    readonly property var ev: IslandState.currentStatus
    readonly property bool hasImage: (ev?.image ?? "") !== ""

    // Focus changes and apps asking for attention drop down into a wider pill.
    readonly property bool attention: (ev?.key ?? "").startsWith("urgent:")
    readonly property bool focusEvent: ev?.key === "focus" || attention
    // Click to open (a capture, a download) or to go to the window asking for you
    // A drive just plugged in: click to open it
    readonly property bool driveEvent: (ev?.key ?? "").startsWith("drive:") && !!ev?.dev
    readonly property bool clickable: ev?.key === "shot" || ev?.key === "rec" || ev?.key === "download" || attention || driveEvent
    readonly property bool shotEvent: ev?.key === "shot" || ev?.key === "rec" || (ev?.key === "clip" && hasImage)   // image preview
    // A plain status is as wide as its text needs (290–460); longer text gets "…"
    readonly property real textW: 14 + 16 + 10 + statusTitle.implicitWidth + 24 + statusSub.implicitWidth + 16
    // A copy: the text right after "Copied", the pill only as wide as both
    readonly property bool compact: ev?.key === "clip" && !hasImage
    readonly property real compactW: 14 + 12 + 6 + statusTitle.implicitWidth + 8 + statusSub.implicitWidth + 16
    // A key you pressed (Caps Lock, mic mute, a layout switch): a badge and its name
    readonly property bool keyEvent: ev?.press === true
    wantW: isShot ? 320 : shotEvent || focusEvent ? Theme.dropWidth
         : keyEvent ? keyRow.implicitWidth + 28
         : compact ? Math.min(460, compactW)
         : Math.min(460, Math.max(290, textW))
    wantH: shotEvent ? 76 : focusEvent ? 56 : 34

    // ---- regular status: one row ----
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 16
        spacing: v.compact ? 6 : 10
        visible: !v.focusEvent && !v.shotEvent && !v.keyEvent

        // A copy's clipboard: small and lavender, right by "Copied"
        Icon {
            visible: v.ev?.key !== "shift"
            // An agent's mark (✻, ◆) is a text character, so it reads smaller than an icon
            size: v.compact ? 12 : v.ev?.key === "claude" ? 20 : 16
            text: v.ev?.icon ?? ""
            color: v.compact ? Theme.icon : Theme.tint(v.ev?.color ?? Theme.icon)
        }
        WorkIcon { visible: v.ev?.key === "shift"; size: Theme.iconLarge }
        Label {
            id: statusTitle
            Layout.maximumWidth: 230
            text: v.ev?.title ?? ""
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Item { Layout.fillWidth: true; visible: !v.compact }
        Label {
            id: statusSub
            Layout.fillWidth: v.compact
            Layout.leftMargin: v.compact ? 2 : 0
            Layout.maximumWidth: 240
            text: v.ev?.subtitle ?? ""
            color: v.ev?.color ?? Theme.fgDim
            elide: Text.ElideRight
        }
    }

    // ---- a key you pressed (Caps Lock, the mic mute key, a layout switch): a small badge for
    // it, its name, and what it's set to now. The badge fills when the key's state wants noticing
    // (Caps Lock on, the mic muted; a layout always). Pressed again while it shows, the pop-up
    // stays and they flip ----
    //   { key, press: true, mark: "A" or a glyph (markIcon), round, on, fill, title, state, stateColor }
    RowLayout {
        id: keyRow
        anchors.centerIn: parent
        spacing: 10
        visible: v.keyEvent
        readonly property bool on: v.ev?.on ?? false
        readonly property color fill: v.ev?.fill ?? Theme.accent
        Rectangle {
            implicitWidth: Math.max(22, markText.implicitWidth + 12)
            implicitHeight: 22
            radius: v.ev?.round ? height / 2 : 6
            color: keyRow.on ? keyRow.fill : "transparent"
            border.width: 1.5
            border.color: keyRow.on ? keyRow.fill : Theme.fgDim
            Behavior on color { ColorAnimation { duration: Theme.motionFast } }
            Behavior on border.color { ColorAnimation { duration: Theme.motionFast } }
            Behavior on implicitWidth { NumberAnimation { duration: Theme.motionFast; easing.type: Theme.ease } }
            Label {
                id: markText
                visible: !v.ev?.markIcon
                anchors.centerIn: parent
                text: v.ev?.mark ?? ""
                color: keyRow.on ? Theme.onAccent : Theme.fgSoft
                font.pixelSize: (v.ev?.mark ?? "").length > 1 ? Theme.fontSmall : Theme.fontBody
                font.weight: Font.Bold
            }
            Icon {
                visible: !!v.ev?.markIcon
                anchors.centerIn: parent
                text: v.ev?.mark ?? ""
                size: Theme.iconSmall
                color: keyRow.on ? Theme.onAccent : Theme.fgSoft
            }
        }
        Label { text: v.ev?.title ?? ""; font.weight: Font.DemiBold }
        Label {
            text: v.ev?.state ?? ""
            color: v.ev?.stateColor ?? Theme.fgDim
            elide: Text.ElideRight
            Layout.maximumWidth: 200
        }
    }

    // ---- focused program: icon + name, window title underneath ----
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 10
        visible: v.focusEvent

        IconImage {
            visible: v.hasImage
            implicitSize: 26
            source: v.ev?.image ?? ""
        }
        Icon {
            visible: !v.hasImage && !v.ev?.badge
            size: Theme.iconXLarge
            text: v.ev?.icon ?? ""
        }
        // Number badge (empty workspace)
        Rectangle {
            visible: !!v.ev?.badge
            implicitWidth: 28
            implicitHeight: 28
            radius: Theme.radiusMedium
            color: Theme.surface
            Label {
                anchors.centerIn: parent
                text: v.ev?.badge ?? ""
                font.pixelSize: Theme.fontTitle
                font.weight: Font.Bold
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                Layout.fillWidth: true
                text: v.ev?.title ?? ""
                font.weight: Font.DemiBold
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: v.ev?.subtitle ?? ""
                color: Theme.fgDim
                font.pixelSize: Theme.fontSmall
            }
        }
        // Workspace number of the focused window
        Rectangle {
            visible: (v.ev?.workspace ?? -1) > 0
            implicitWidth: 22
            implicitHeight: 22
            radius: Theme.radiusSmall
            color: Theme.surface
            Label {
                anchors.centerIn: parent
                text: v.ev?.workspace ?? ""
                font.pixelSize: Theme.fontBody
                font.weight: Font.Bold
            }
        }
    }

    // ---- screenshot: thumbnail + text; click to open, drag it into an app ----
    // Pointing at it holds it there; the buttons show the file, edit it, or bin it.
    readonly property bool isShot: ev?.key === "shot"
    HoverHandler {
        id: hover
        enabled: v.shotEvent
        onHoveredChanged: IslandState.statusHold = hovered && v.shotEvent
    }
    onEvChanged: if (!shotEvent) IslandState.statusHold = false

    RowLayout {
        anchors.fill: parent
        anchors.margins: 10
        anchors.leftMargin: 12
        // Room for the buttons while they show
        anchors.rightMargin: v.isShot && hover.hovered ? shotButtons.width + 14 : 12
        spacing: 12
        visible: v.shotEvent

        ClippingRectangle {
            id: thumb
            implicitWidth: 96
            implicitHeight: 54
            radius: Theme.radiusMedium
            color: Theme.surface
            // Dragged out as the file (into a chat, a browser, the file manager)
            Drag.active: thumbDrag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": "file://" + (v.ev?.path ?? "") + "\r\n" })
            Drag.imageSource: v.isShot ? v.ev.image : ""
            DragHandler { id: thumbDrag; enabled: v.isShot; target: null }
            Image {
                anchors.fill: parent
                source: v.shotEvent ? v.ev.image : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize.width: 240
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label { Layout.fillWidth: true; text: v.ev?.title ?? ""; font.weight: Font.DemiBold }
            Label {
                Layout.fillWidth: true
                text: hover.hovered && v.isShot ? "Drag to share" : v.ev?.subtitle ?? ""
                color: Theme.fgDim
                font.pixelSize: Theme.fontSmall
                elide: Text.ElideRight
            }
        }
    }
    // Shown while pointing at it, so the resting preview stays calm
    Row {
        id: shotButtons
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        visible: v.isShot && opacity > 0
        opacity: hover.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionQuick } }
        spacing: 0
        z: 2
        IconButton {
            visible: Screenshot.editor !== ""
            icon: Theme.icons.pencil; iconSize: Theme.iconMedium
            onClicked: { Screenshot.edit(v.ev.path); v.done() }
        }
        IconButton {
            icon: Theme.icons.folder; iconSize: Theme.iconMedium
            onClicked: { Screenshot.reveal(v.ev.path); v.done() }
        }
        IconButton {
            icon: Theme.icons.trash; iconSize: Theme.iconMedium
            iconColor: Theme.red
            onClicked: { Screenshot.trash(v.ev.path); v.done() }
        }
    }
    function done() { IslandState.statusHold = false; IslandState.nextStatus() }
    // Click anywhere else on it: open the screenshot (under the buttons, which take their clicks)
    MouseArea {
        anchors.fill: parent
        z: -1
        visible: v.clickable
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (v.attention) Hypr.dispatch(`hl.dsp.focus({ window = "address:${v.ev.address}" })`)
            else if (v.driveEvent) { const d = Drives.find(v.ev.dev); if (d) Drives.open(d) }
            else Screenshot.open(v.ev.path)
            v.done()
        }
    }
}
