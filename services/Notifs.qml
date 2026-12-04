pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon (replaces swaync/dunst). Keeps history in trackedNotifications.
Singleton {
    id: root

    readonly property list<Notification> list: server.trackedNotifications.values
    readonly property int count: list.length
    property bool dnd: false

    signal arrived(Notification notification)

    function clearAll() {
        for (const n of list.slice()) n.dismiss()
    }

    NotificationServer {
        id: server
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true
        keepOnReload: true

        onNotification: n => {
            n.tracked = true
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.arrived(n)
        }
    }
}
