pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// GitHub (scripts/github.py, through the gh CLI): pull requests waiting for your review and
// unread notifications (the dashboard shows a row only while there's one), and your
// contributions (the desktop gadget).
// Every 10 minutes; every 30 seconds until it works (e.g. right after you sign in).
Singleton {
    id: root

    property var data: ({})
    readonly property bool ready: data.login !== undefined
    readonly property int reviews: ready ? data.reviews.count : 0
    readonly property int unread: ready ? data.unread : 0
    readonly property bool needsYou: reviews > 0 || unread > 0
    // For the desktop gadget: the last 20 weeks (Sunday first, levels 0–4), and this year's total
    readonly property var weeks: ready ? data.weeks : []
    readonly property int total: ready ? data.total : 0
    readonly property string login: ready ? data.login : ""

    // "1 review waiting · 3 unread"
    readonly property string summary: [
        reviews > 0 ? reviews + (reviews === 1 ? " review waiting" : " reviews waiting") : "",
        unread > 0 ? unread + " unread" : ""
    ].filter(s => s).join("  ·  ")

    // The one review, else every review request, else the inbox
    function openIt() {
        const url = reviews === 1 && data.reviews.items.length ? data.reviews.items[0].url
                  : reviews > 0 ? "https://github.com/pulls/review-requested"
                  : "https://github.com/notifications"
        Quickshell.execDetached(["xdg-open", url])
    }
    function refresh() { if (!fetch.running) fetch.running = true }

    Process {
        id: fetch
        command: [Quickshell.shellDir + "/scripts/github.py"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.data = JSON.parse(text) } catch (e) {} }
        }
    }
    Timer { interval: root.ready ? 600000 : 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
}
