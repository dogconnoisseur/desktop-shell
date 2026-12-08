//@ pragma UseQApplication
//@ pragma IconTheme Reversal
// Entry point. Run with:  qs -p ~/Documents/Projects/islet
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.lock
import qs.island
import qs.desktop
import qs.cheatsheet
import qs.widgets
import qs.overview
import qs.settings
import qs.config

ShellRoot {
    // One island window per monitor.
    Variants {
        model: Quickshell.screens
        IslandWindow {}
    }

    // Click-and-drag selection box on the empty desktop.
    Variants {
        model: Quickshell.screens
        DesktopWindow {}
    }

    // Widgets on the widget workspace (Config.widgetWorkspace).
    Variants {
        model: Quickshell.screens
        WidgetsWindow {}
    }

    // Shortcut cheat sheet (SUPER + /).
    CheatSheet {}

    // Settings: theme and wallpaper (SUPER+comma, or "settings" in the launcher).
    SettingsWindow {}

    // The lock screen (SUPER+L, the launcher's Lock, idle and sleep through hypridle): the
    // compositor's session lock, with LockContent on every screen. Lock.locked survives reloads.
    WlSessionLock {
        locked: Lock.locked
        WlSessionLockSurface {
            color: Theme.island
            LockContent { anchors.fill: parent }
        }
    }

    // Workspace overview (SUPER+N, or the top-right hot corner).
    OverviewWindow {}
    Variants {
        model: Quickshell.screens
        HotCorner {}
    }
}
