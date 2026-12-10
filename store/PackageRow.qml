import QtQuick
import qs.config
import qs.services
import qs.components
import qs.settings

// One package in the Software app's lists, on one line so many fit: icon, name (and the
// package's own name when the app's differs), AUR, what it is, and its button (Install, Open,
// Installing…). On Updates, the versions instead. Click for its details.
Item {
    id: row
    property var pkg: null
    property int at: 0                  // its place in the whole list (Store.index)
    property bool first: false
    property bool compact: false
    readonly property bool picked: Store.index === at
    readonly property var act: Store.action(pkg)
    readonly property bool update: Store.page === "updates" && !Store.query.trim()
    height: 40

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        radius: Theme.radiusMedium
        color: row.picked ? Theme.selected : "transparent"
        border.width: row.picked && Store.keyboardNav ? Theme.focusWidth : 0
        border.color: Theme.focusRing
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: if (!Store.keyboardNav) Store.index = row.at
        onClicked: { Store.index = row.at; Store.showDetail(row.pkg) }
    }
    PackageIcon { id: icon; pkg: row.pkg; size: 24; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } }

    // Name, the package's name, AUR, then the description in what's left. Widths by hand: the
    // name gets what it needs first
    Item {
        id: names
        anchors { left: icon.right; leftMargin: 10; right: side.left; rightMargin: 10; top: parent.top; bottom: parent.bottom }
        readonly property bool showPkg: !!row.pkg?.title && row.pkg.title.toLowerCase() !== row.pkg.name
        UiLabel {
            id: title
            anchors.verticalCenter: parent.verticalCenter
            text: row.pkg?.title || row.pkg?.name || ""
            font.weight: Font.DemiBold
            width: Math.min(implicitWidth, names.width * 0.6)
        }
        UiLabel {
            id: pkgName
            visible: names.showPkg
            anchors.verticalCenter: parent.verticalCenter
            x: title.width + 7
            text: row.pkg?.name ?? ""
            mono: true
            color: Theme.fgDim
            font.pixelSize: Theme.fontSmall
            width: visible ? Math.min(implicitWidth, names.width * 0.25) : 0
        }
        Rectangle {
            id: aur
            visible: row.pkg?.repo === "aur"
            anchors.verticalCenter: parent.verticalCenter
            x: (names.showPkg ? pkgName.x + pkgName.width : title.width) + 7
            width: visible ? aurText.implicitWidth + 10 : 0
            height: 17
            radius: 8.5
            color: Qt.alpha(Theme.warning, 0.16)
            UiLabel { id: aurText; anchors.centerIn: parent; text: "AUR"; color: Theme.warning; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold }
        }
        UiLabel {
            readonly property real start: (aur.visible ? aur.x + aur.width : names.showPkg ? pkgName.x + pkgName.width : title.width) + 12
            anchors.verticalCenter: parent.verticalCenter
            x: start
            width: Math.max(0, names.width - start)
            visible: width > 40
            text: row.pkg?.desc ?? ""
            color: Theme.fgDim
            font.pixelSize: Theme.fontLabel
        }
    }
    // The version (Updates: from → to; the AUR: votes), and the button
    Row {
        id: side
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        spacing: 10
        UiLabel {
            anchors.verticalCenter: parent.verticalCenter
            visible: !row.compact && text !== ""
            text: row.update ? (row.pkg?.from ?? "") + "  →  " + (row.pkg?.version ?? "")
                : row.pkg?.repo === "aur" && row.pkg?.votes ? row.pkg.votes + " votes" : ""
            mono: true
            color: Theme.fgDim
            font.pixelSize: Theme.fontSmall
        }
        StoreButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: !row.update
            implicitHeight: 26
            label: Store.armed === row.pkg?.name ? "Sure? Remove" : row.act.label === "Get from AUR" ? "Install" : row.act.label
            armedState: Store.armed === row.pkg?.name
            accent: !!row.act.accent
            soft: !row.picked
            dim: !!row.act.busy || !!row.act.dim
            onClicked: { if (Store.armed === row.pkg?.name) Store.removeKey(row.pkg); else if (row.act.run) row.act.run() }
        }
    }
}
