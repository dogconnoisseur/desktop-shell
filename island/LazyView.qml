import QtQuick
import qs.config

// A view that exists only while it's shown (and while it fades out after), for views that are
// rarely up: the launcher, camera mirror, recording, timer, … Building all of them up front
// cost ~13 MB. Give the view as sourceComponent; it may bind to ids in the island.
Loader {
    id: l
    property bool shown: false
    property bool linger: false        // still fading out

    active: shown || linger
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter

    onShownChanged: if (!shown) { linger = true; lingerTimer.restart() }
    Timer { id: lingerTimer; interval: Theme.motionFast + 150; onTriggered: l.linger = false }

    // Created hidden, then shown a frame later, so it fades in like the others
    onLoaded: Qt.callLater(() => { if (l.item) l.item.shown = Qt.binding(() => l.shown) })
}
