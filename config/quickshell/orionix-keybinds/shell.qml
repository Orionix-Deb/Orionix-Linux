// Orionix keybindings menu — one panel on the first screen, opened on Super+K.
//@ pragma IconTheme Adwaita
import Quickshell
import QtQuick

ShellRoot {
    Variants {
        model: Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
        delegate: Component {
            KeybindsWindow {
                required property var modelData
                screen: modelData
            }
        }
    }
}
