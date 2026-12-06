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

    // Focus changes drop down into a wider pill.
    readonly property bool focusEvent: ev?.key === "focus"
    readonly property bool shotEvent: ev?.key === "shot" || ev?.key === "rec"   // image preview + click to open
    // A plain status is as wide as its text needs (290–460); longer text gets "…"
    readonly property real textW: 14 + 16 + 10 + statusTitle.implicitWidth + 24 + statusSub.implicitWidth + 16
    wantW: shotEvent || focusEvent ? Theme.dropWidth : Math.min(460, Math.max(290, textW))
    wantH: shotEvent ? 76 : focusEvent ? 56 : 34

    // ---- regular status: one row ----
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 16
        spacing: 10
        visible: !v.focusEvent && !v.shotEvent

        Icon { visible: v.ev?.key !== "shift"; size: 16; text: v.ev?.icon ?? ""; color: v.ev?.color ?? Theme.fg }
        WorkIcon { visible: v.ev?.key === "shift"; size: 18 }
        Label {
            id: statusTitle
            Layout.maximumWidth: 230
            text: v.ev?.title ?? ""
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Item { Layout.fillWidth: true }
        Label {
            id: statusSub
            Layout.maximumWidth: 240
            text: v.ev?.subtitle ?? ""
            color: v.ev?.color ?? Theme.fgDim
            elide: Text.ElideRight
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
            size: 22
            text: v.ev?.icon ?? ""
        }
        // Number badge (empty workspace)
        Rectangle {
            visible: !!v.ev?.badge
            implicitWidth: 28
            implicitHeight: 28
            radius: 8
            color: Qt.rgba(1, 1, 1, 0.14)
            Label {
                anchors.centerIn: parent
                text: v.ev?.badge ?? ""
                font.pixelSize: 15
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
                font.pixelSize: Theme.fontSizeSmall
            }
        }
        // Workspace number of the focused window
        Rectangle {
            visible: (v.ev?.workspace ?? -1) > 0
            implicitWidth: 22
            implicitHeight: 22
            radius: 7
            color: Qt.rgba(1, 1, 1, 0.14)
            Label {
                anchors.centerIn: parent
                text: v.ev?.workspace ?? ""
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }
    }

    // ---- screenshot: thumbnail + text; click to open ----
    RowLayout {
        anchors.fill: parent
        anchors.margins: 10
        anchors.leftMargin: 12
        spacing: 12
        visible: v.shotEvent

        ClippingRectangle {
            implicitWidth: 96
            implicitHeight: 54
            radius: 8
            color: Theme.surface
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
                text: v.ev?.subtitle ?? ""
                color: Theme.fgDim
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        visible: v.shotEvent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Screenshot.open(v.ev.path)
            IslandState.nextStatus()
        }
    }
}
