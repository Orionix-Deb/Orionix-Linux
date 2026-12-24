// Orionix Dock — one dock on each connected screen.
// Adwaita gives real app icons; built-in drawings are the fallback.
//@ pragma IconTheme Adwaita
import Quickshell
import QtQuick

ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Component {
            DockWindow {
                required property var modelData
                screen: modelData
            }
        }
    }
}
