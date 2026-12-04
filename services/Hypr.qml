pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Thin wrapper over Quickshell.Hyprland. Your Hyprland uses the Lua config, so
// dispatches are Lua expressions (same as `hyprctl dispatch 'hl.dsp.exit()'`).
Singleton {
    id: root

    readonly property var workspaces: Hyprland.workspaces.values
    // Guarded: during a reload this can briefly report undefined.
    readonly property int focusedId: {
        const id = Hyprland.focusedWorkspace?.id
        return typeof id === "number" ? id : -1
    }

    // Focused program. Debounced so the title and app id are filled in before we report it.
    readonly property var activeToplevel: Hyprland.activeToplevel
    signal focusedAppChanged(string appId, string title, int workspace)
    signal emptyWorkspaceFocused(int id)

    // Workspace switches and focus changes arrive as separate events; debounce so a
    // switch to a workspace with windows reports only the app.
    onActiveToplevelChanged: focusDebounce.restart()
    onFocusedIdChanged: focusDebounce.restart()
    Timer {
        id: focusDebounce
        interval: 80
        onTriggered: {
            const t = root.activeToplevel
            const onThisWs = t && (t.workspace?.id ?? root.focusedId) === root.focusedId
            if (!onThisWs || !root.isOccupied(root.focusedId)) {
                if (root.focusedId > 0) root.emptyWorkspaceFocused(root.focusedId)
                return
            }
            const appId = t.wayland?.appId || t.lastIpcObject?.class || ""
            if (appId || t.title) root.focusedAppChanged(appId, t.title ?? "", root.focusedId)
        }
    }

    function dispatch(lua) { Hyprland.dispatch(lua) }

    function isOccupied(id) {
        const ws = workspaces.find(w => w.id === id)
        return ws ? (ws.toplevels?.values?.length ?? 0) > 0 : false
    }
}
