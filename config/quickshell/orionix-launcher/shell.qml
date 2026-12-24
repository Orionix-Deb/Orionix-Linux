// Orionix app launcher — one panel on the first screen.
// Adwaita gives real app icons for every installed app; missing icons fall
// back to the built-in monochrome drawings.
//@ pragma IconTheme Adwaita
import Quickshell
import QtQuick

ShellRoot {
    Variants {
        model: Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
        delegate: Component {
            LauncherWindow {
                required property var modelData
                screen: modelData
            }
        }
    }
}
