//@ pragma UseQApplication
//@ pragma IconTheme Reversal
// Entry point. Run with:  qs -p ~/Documents/Projects/desktop_shell
import QtQuick
import Quickshell
import qs.island
import qs.desktop
import qs.cheatsheet
import qs.widgets
import qs.overview
import qs.settings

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

    // Workspace overview (SUPER+N, or the top-right hot corner).
    OverviewWindow {}
    Variants {
        model: Quickshell.screens
        HotCorner {}
    }
}
