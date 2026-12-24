// Orionix installer UI — full screen on the live image.
import Quickshell
import QtQuick

ShellRoot {
    Variants {
        model: Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
        delegate: Component {
            InstallerWindow {
                required property var modelData
                screen: modelData
            }
        }
    }
}
