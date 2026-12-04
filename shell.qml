//@ pragma UseQApplication
// Entry point. Run with:  qs -p ~/Documents/Projects/desktop_shell
import QtQuick
import Quickshell
import qs.island

ShellRoot {
    // One island window per monitor.
    Variants {
        model: Quickshell.screens
        IslandWindow {}
    }
}
