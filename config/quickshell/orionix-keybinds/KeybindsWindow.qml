// Orionix keybindings menu — opens on Super+K.
// A centered rounded panel with a search field on top and a two-column
// list below: keys on the left, action on the right. Type to filter,
// arrows to move, Esc or a click outside closes.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: win

    // ── theme (same palette as the dock and launcher) ────────────────────────
    property string mode: "dark"
    readonly property bool darkMode: mode !== "light"
    readonly property color ink: darkMode ? "#f2f2f2" : "#111111"
    readonly property color dimInk: darkMode
        ? Qt.rgba(0.949, 0.949, 0.949, 0.55)
        : Qt.rgba(0.067, 0.067, 0.067, 0.55)
    readonly property color cardSurface: darkMode
        ? Qt.rgba(0.043, 0.043, 0.043, 0.82)
        : Qt.rgba(0.973, 0.973, 0.973, 0.88)
    readonly property color cardBorder: darkMode
        ? Qt.rgba(1, 1, 1, 0.42)
        : Qt.rgba(0, 0, 0, 0.34)
    readonly property color line: darkMode
        ? Qt.rgba(1, 1, 1, 0.30)
        : Qt.rgba(0, 0, 0, 0.22)
    readonly property color selectFill: darkMode
        ? Qt.rgba(1, 1, 1, 0.10)
        : Qt.rgba(0, 0, 0, 0.07)

    readonly property string home: Quickshell.env("HOME")
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || home + "/.local/state"
    readonly property string themeFilePath: Quickshell.env("ORIONIX_THEME_FILE") || stateDir + "/orionix/theme"

    FileView {
        path: win.themeFilePath
        watchChanges: true
        printErrors: false
        onLoaded: {
            var value = String(text()).trim()
            win.mode = value === "light" ? "light" : "dark"
        }
        onFileChanged: reload()
    }

    // ── keybindings (kept in sync with config/hypr/hyprland.lua) ─────────────
    readonly property var bindings: [
        { keys: "super + return", action: "Open terminal" },
        { keys: "super + space", action: "Open app launcher" },
        { keys: "super + k", action: "Show keybindings" },
        { keys: "super + e", action: "Open files" },
        { keys: "super + b", action: "Open Zen Browser" },
        { keys: "super + q", action: "Close window" },
        { keys: "super + shift + q", action: "Quit Hyprland (log out)" },
        { keys: "super + f", action: "Toggle fullscreen" },
        { keys: "super + v", action: "Toggle floating window" },
        { keys: "super + l", action: "Lock screen" },
        { keys: "super + shift + r", action: "Switch light / dark" },
        { keys: "super + p", action: "Screenshot region to clipboard" },
        { keys: "super + left", action: "Focus window left" },
        { keys: "super + right", action: "Focus window right" },
        { keys: "super + up", action: "Focus window up" },
        { keys: "super + down", action: "Focus window down" },
        { keys: "super + shift + left", action: "Swap window left" },
        { keys: "super + shift + right", action: "Swap window right" },
        { keys: "super + shift + up", action: "Swap window up" },
        { keys: "super + shift + down", action: "Swap window down" },
        { keys: "super + 1..9", action: "Switch workspace" },
        { keys: "super + shift + 1..9", action: "Move window to workspace" },
        { keys: "super + mouse drag", action: "Move window" },
        { keys: "super + mouse right drag", action: "Resize window" },
        { keys: "volume keys", action: "Volume up / down / mute" },
        { keys: "brightness keys", action: "Brightness up / down" },
        { keys: "media keys", action: "Play / pause, next, previous" }
    ]

    property string query: ""
    property int selected: 0

    readonly property var filtered: {
        var q = win.query.trim().toLowerCase()
        if (!q) return win.bindings
        var out = []
        for (var i = 0; i < win.bindings.length; i++) {
            var b = win.bindings[i]
            if (b.keys.toLowerCase().indexOf(q) !== -1
                || b.action.toLowerCase().indexOf(q) !== -1) out.push(b)
        }
        return out
    }

    onQueryChanged: {
        selected = 0
        list.positionViewAtBeginning()
    }

    function move(step) {
        var total = win.filtered.length
        if (total === 0) return
        var next = win.selected + step
        if (next < 0) next = 0
        if (next > total - 1) next = total - 1
        win.selected = next
        list.positionViewAtIndex(win.selected, ListView.Contain)
    }

    // ── surface ──────────────────────────────────────────────────────────────
    color: "transparent"
    WlrLayershell.namespace: "orionix-keybinds"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    // A click on the empty background closes the menu.
    MouseArea {
        anchors.fill: parent
        onClicked: Qt.quit()
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(680, parent.width - 64)
        // Header (62) + divider (1) + list padding (18) + 10 whole rows (360).
        height: Math.min(441, parent.height - 64)
        radius: 18
        color: win.cardSurface
        border.width: 1
        border.color: win.cardBorder

        // Clicks on empty card space keep the menu open and focus the search.
        MouseArea {
            anchors.fill: parent
            onClicked: search.forceActiveFocus()
        }

        Item {
            id: header
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 62

            Image {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: 24
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                source: Qt.resolvedUrl("icons/search.svg")
                sourceSize: Qt.size(40, 40)
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    saturation: 0.0
                    colorization: 1.0
                    colorizationColor: win.ink
                }
            }

            TextInput {
                id: search
                anchors.left: searchIcon.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 24
                anchors.verticalCenter: parent.verticalCenter
                focus: true
                color: win.ink
                selectionColor: win.selectFill
                selectedTextColor: win.ink
                font.family: "Poppins"
                font.pixelSize: 16
                clip: true
                renderType: Text.NativeRendering

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text.length === 0
                    text: "Search keybinds..."
                    color: win.dimInk
                    font.family: "Poppins"
                    font.pixelSize: 16
                    renderType: Text.NativeRendering
                }

                onTextChanged: win.query = text
                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) {
                        Qt.quit()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Down) {
                        win.move(1); event.accepted = true
                    } else if (event.key === Qt.Key_Up) {
                        win.move(-1); event.accepted = true
                    } else if (event.key === Qt.Key_PageDown) {
                        win.move(8); event.accepted = true
                    } else if (event.key === Qt.Key_PageUp) {
                        win.move(-8); event.accepted = true
                    }
                }
                Component.onCompleted: forceActiveFocus()
            }
        }

        Rectangle {
            id: divider
            anchors.top: header.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: win.line
        }

        ListView {
            id: list
            anchors.top: divider.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickDeceleration: 6000
            model: win.filtered
            currentIndex: win.selected
            spacing: 0

            delegate: Item {
                id: row
                width: list.width
                height: 36
                readonly property bool current: index === win.selected

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    radius: 8
                    color: win.selectFill
                    opacity: row.current ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 32
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(80, card.width * 0.40 - 40)
                    text: modelData.keys
                    color: win.ink
                    opacity: row.current ? 1.0 : 0.88
                    font.family: "Poppins"
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Math.max(196, card.width * 0.42)
                    anchors.right: parent.right
                    anchors.rightMargin: 24
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.action
                    color: win.ink
                    opacity: row.current ? 1.0 : 0.88
                    font.family: "Poppins"
                    font.pixelSize: 14
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    onEntered: {
                        if (win.selected !== index) win.selected = index
                    }
                    onClicked: {
                        win.selected = index
                        search.forceActiveFocus()
                    }
                }
            }
        }

        Text {
            anchors.centerIn: list
            visible: win.filtered.length === 0
            text: "No keybindings found"
            color: win.dimInk
            font.family: "Poppins"
            font.pixelSize: 14
            renderType: Text.NativeRendering
        }
    }

    Component.onCompleted: search.forceActiveFocus()
}
