// Orionix Dock — a monochrome application dock for Hyprland.
// Reads ~/.config/orionix/dock.json and the active mode from
// ~/.local/state/orionix/theme. Icons and colors follow the theme
// (light/dark) live.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: win

    // ── theme ────────────────────────────────────────────────────────────────
    property string mode: "dark"
    readonly property bool darkMode: mode !== "light"
    readonly property color ink: darkMode ? "#f2f2f2" : "#111111"
    readonly property color surface: darkMode
        ? Qt.rgba(0.043, 0.043, 0.043, 0.86)
        : Qt.rgba(0.984, 0.984, 0.984, 0.88)
    readonly property color borderColor: darkMode
        ? Qt.rgba(1, 1, 1, 0.10)
        : Qt.rgba(0, 0, 0, 0.10)
    readonly property color hoverFill: darkMode
        ? Qt.rgba(1, 1, 1, 0.08)
        : Qt.rgba(0, 0, 0, 0.055)
    readonly property color activeFill: darkMode
        ? Qt.rgba(1, 1, 1, 0.13)
        : Qt.rgba(0, 0, 0, 0.085)
    readonly property color shadowColor: darkMode
        ? Qt.rgba(0, 0, 0, 0.55)
        : Qt.rgba(0, 0, 0, 0.22)
    readonly property color tileGlyph: darkMode ? "#0b0b0b" : "#fafafa"
    readonly property color tipBg: darkMode ? "#1b1b1b" : "#ffffff"
    readonly property color tipFg: darkMode ? "#ededed" : "#111111"
    readonly property color tipBorder: darkMode
        ? Qt.rgba(1, 1, 1, 0.14)
        : Qt.rgba(0, 0, 0, 0.12)
    readonly property color separatorColor: darkMode
        ? Qt.rgba(1, 1, 1, 0.12)
        : Qt.rgba(0, 0, 0, 0.10)

    readonly property string home: Quickshell.env("HOME")
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || home + "/.local/state"
    readonly property string themeFilePath: Quickshell.env("ORIONIX_THEME_FILE") || stateDir + "/orionix/theme"
    readonly property string configFilePath: Quickshell.env("ORIONIX_DOCK_CONFIG") || home + "/.config/orionix/dock.json"

    property var pinnedIds: []
    property string launcherCommand: ""
    property bool configLoaded: false
    // Auto-hide: slide down when the pointer is not on the dock.
    property bool autohide: false
    property bool revealed: false
    // Right-click pin menu state
    property var pinTarget: null
    property bool menuOpen: false
    property real menuCenterX: 0
    readonly property bool menuPinned: pinTarget ? isPinned(pinTarget) : false
    // Right-click on the dock (not on an app): dock settings.
    property bool settingsOpen: false
    readonly property bool hidden: autohide && !revealed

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

    FileView {
        path: win.configFilePath
        watchChanges: true
        printErrors: false
        onLoaded: win.loadConfig(String(text()))
        onFileChanged: reload()
    }

    function loadConfig(raw) {
        try {
            var data = JSON.parse(raw)
            win.configLoaded = true
            if (data && Array.isArray(data.pinned)) win.pinnedIds = data.pinned.map(String)
            if (data && typeof data.launcher === "string") win.launcherCommand = data.launcher
            if (data && typeof data.autohide === "boolean") win.autohide = data.autohide
        } catch (error) {
            // Keep whatever was loaded before when the file is malformed.
        }
    }

    // ── application entries ──────────────────────────────────────────────────
    function normalize(id) {
        var value = String(id || "").trim()
        if (value.slice(-8) === ".desktop") value = value.slice(0, -8)
        return value
    }

    function byId(id) {
        var value = String(id || "").trim()
        if (!value) return null
        var base = normalize(value)
        return DesktopEntries.byId(base) || DesktopEntries.byId(base + ".desktop") || null
    }

    function entryForAppId(appId) {
        var id = String(appId || "").trim()
        if (!id) return null
        var entry = DesktopEntries.heuristicLookup(id)
        if (entry) return entry
        var values = DesktopEntries.applications.values
        var needle = id.toLowerCase()
        for (var i = 0; i < values.length; i++) {
            var candidate = values[i]
            if (normalize(candidate.id).toLowerCase() === needle
                || String(candidate.startupClass || "").toLowerCase() === needle) return candidate
        }
        return null
    }

    function defaultPinned() {
        return [
            "foot.desktop",
            "zen.desktop"
        ]
    }

    // Pinned apps that exist, then any other running app, in window order.
    readonly property var items: {
        var appsRevision = DesktopEntries.applications.values.length
        var toplevels = Hyprland.toplevels.values
        var out = []
        var seen = ({})
        var pins = win.configLoaded ? win.pinnedIds : defaultPinned()
        for (var i = 0; i < pins.length; i++) {
            var entry = byId(pins[i])
            if (!entry) continue
            var key = normalize(entry.id).toLowerCase()
            if (seen[key]) continue
            seen[key] = true
            out.push({ key: key, id: entry.id, name: String(entry.name || key) })
        }
        for (var j = 0; j < toplevels.length; j++) {
            var toplevel = toplevels[j]
            var appId = String(toplevel.wayland ? toplevel.wayland.appId || "" : "")
            if (!appId) continue
            var found = entryForAppId(appId)
            var runningKey = (found ? normalize(found.id) : appId).toLowerCase()
            if (seen[runningKey]) continue
            seen[runningKey] = true
            out.push({
                key: runningKey,
                id: found ? found.id : "",
                name: found ? String(found.name || runningKey) : appId
            })
        }
        return out
    }

    function windowsFor(key) {
        var toplevels = Hyprland.toplevels.values
        var target = String(key || "").toLowerCase()
        var out = []
        for (var i = 0; i < toplevels.length; i++) {
            var toplevel = toplevels[i]
            var appId = String(toplevel.wayland ? toplevel.wayland.appId || "" : "")
            if (!appId) continue
            var entry = entryForAppId(appId)
            var foundKey = (entry ? normalize(entry.id) : appId).toLowerCase()
            if (foundKey === target) out.push(toplevel)
        }
        return out
    }

    // ── icons ────────────────────────────────────────────────────────────────
    function iconKey(text) {
        var value = String(text || "").toLowerCase()
        if (/foot|alacritty|kitty|ghostty|terminal|konsole|wezterm|xterm|console/.test(value)) return "terminal"
        if (/chrome|chromium|brave|firefox|zen-|helium|browser|edge/.test(value)) return "browser"
        if (/folio|nautilus|thunar|dolphin|nemo|files|file.manager/.test(value)) return "files"
        if (/code|zed|obsidian|nvim|neovim|helix|editor|omawrite|sublime|emacs/.test(value)) return "editor"
        if (/spotify|music|cliamp|rhythmbox|audacious|amberol|elisa|mpv|vlc|video/.test(value)) return "music"
        if (/settings|control.center|pavucontrol|preferences|fcitx/.test(value)) return "settings"
        if (/pinta|gimp|eog|imv|omaview|image|papers|loupe|inkscape|photo/.test(value)) return "image"
        return ""
    }

    function entryForItem(item) {
        return item && item.id ? byId(item.id) : null
    }

    // The app's real icon from the desktop entry (any app, also ones installed
    // later). Built-in line icons are the fallback when no theme icon exists.
    function iconFor(item, active) {
        var entry = entryForItem(item)
        // AppImage apps (their icon is packed in the AppImage) keep color.
        var appimage = !!(entry && /\\.appimage/i.test((entry.command || []).join(" ")))
        var names = []
        if (entry && entry.icon) {
            var icon = String(entry.icon)
            if (icon.indexOf("file://") === 0 || icon.indexOf("image://") === 0)
                return { source: icon, builtin: false, appimage: appimage }
            if (icon.charAt(0) === "/")
                return { source: "file://" + icon, builtin: false, appimage: appimage }
            names.push(icon)
        }
        names.push(normalize(item.key))
        if (entry && entry.startupClass) names.push(String(entry.startupClass))
        for (var i = 0; i < names.length; i++) {
            var path = Quickshell.iconPath(names[i], true)
            if (path) return { source: path, builtin: false, appimage: appimage }
        }
        var key = iconKey(normalize(item.key) + " " + String(entry && entry.icon || ""))
        if (key) return { source: Qt.resolvedUrl("icons/" + key + (active ? "-fill" : "") + ".svg"), builtin: true, appimage: false }
        var fallback = Quickshell.iconPath("application-x-executable", true)
        if (fallback) return { source: fallback, builtin: true, appimage: false }
        return { source: Qt.resolvedUrl("icons/generic.svg"), builtin: true, appimage: false }
    }

    // ── pin / unpin (right-click menu) ───────────────────────────────────────
    function effectivePins() {
        return win.configLoaded ? win.pinnedIds.slice() : defaultPinned()
    }

    function isPinned(item) {
        if (!item) return false
        var target = String(item.key || "").toLowerCase()
        var pins = effectivePins()
        for (var i = 0; i < pins.length; i++) {
            if (normalize(pins[i]).toLowerCase() === target) return true
        }
        return false
    }

    function writeConfig(ids) {
        var clean = []
        for (var i = 0; i < ids.length; i++) {
            clean.push('"' + String(ids[i]).replace(/["\\]/g, "") + '"')
        }
        var fields = ['"pinned":[' + clean.join(",") + ']',
                      '"autohide":' + (win.autohide ? "true" : "false")]
        if (win.launcherCommand) {
            fields.push('"launcher":"' + String(win.launcherCommand).replace(/["\\]/g, "") + '"')
        }
        var json = '{' + fields.join(",") + '}'
        var dir = win.home + "/.config/orionix"
        Quickshell.execDetached(["bash", "-c",
            'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/dock.json"',
            "orionix-dock", dir, json])
    }

    function togglePin(item) {
        if (!item) return
        var target = String(item.key || "").toLowerCase()
        var id = item.id ? String(item.id) : (normalize(item.key) + ".desktop")
        if (id.slice(-8) !== ".desktop") id += ".desktop"
        var pins = effectivePins()
        var out = []
        var found = false
        for (var i = 0; i < pins.length; i++) {
            var p = String(pins[i])
            if (normalize(p).toLowerCase() === target) { found = true; continue }
            out.push(p)
        }
        if (!found) out.push(id)
        win.pinnedIds = out
        win.configLoaded = true
        writeConfig(out)
    }

    function toggleAutohide() {
        if (!win.configLoaded) {
            win.pinnedIds = defaultPinned()
            win.configLoaded = true
        }
        win.autohide = !win.autohide
        win.revealed = true
        writeConfig(win.pinnedIds)
    }

    function openPinMenu(item, centerX) {
        if (!item) return
        win.pinTarget = item
        win.menuCenterX = centerX
        win.settingsOpen = false
        win.menuOpen = true
    }

    function openSettings() {
        win.menuOpen = false
        win.settingsOpen = true
        win.revealed = true
    }

    // ── actions ──────────────────────────────────────────────────────────────
    function launch(item) {
        var entry = entryForItem(item)
        if (!entry) return
        var id = String(entry.id || "")
        if (id) {
            Quickshell.execDetached(["gtk-launch", normalize(id) + ".desktop"])
            return
        }
        var command = (entry.command || []).filter(function(word) {
            return !/^%[a-zA-Z]$/.test(String(word))
        })
        if (command.length > 0) Quickshell.execDetached(command)
    }

    // Focus the next window of the app, or launch it when it has none.
    function activate(item) {
        var windows = windowsFor(item.key)
        if (windows.length === 0) {
            launch(item)
            return
        }
        var activeIndex = -1
        for (var i = 0; i < windows.length; i++) {
            if (windows[i].activated) activeIndex = i
        }
        windows[(activeIndex + 1) % windows.length].activate()
    }

    function runLauncher() {
        var command = win.launcherCommand
        if (!command) {
            command = "if [ -x \"$HOME/.local/bin/orionix-launcher\" ]; then exec \"$HOME/.local/bin/orionix-launcher\"; "
                + "elif command -v fuzzel >/dev/null 2>&1; then exec fuzzel; "
                + "elif command -v omarchy-menu >/dev/null 2>&1; then exec omarchy-menu; fi"
        }
        Quickshell.execDetached(["bash", "-lc", command])
    }

    // ── surface ──────────────────────────────────────────────────────────────
    color: "transparent"
    WlrLayershell.namespace: "orionix-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    anchors.left: true
    anchors.right: true
    anchors.bottom: true
    anchors.top: false
    implicitHeight: 230

    // Where the popups sit when the dock is fully shown. The mask follows the
    // shown position so the pointer stays inside while the dock slides.
    readonly property real bodyShownY: win.height - 68
    readonly property real popupTop: win.settingsOpen
        ? bodyShownY - 104
        : (win.menuOpen ? bodyShownY - 46 : bodyShownY)
    readonly property real popupX: win.settingsOpen
        ? settingsBox.x
        : (win.menuOpen ? pinMenuBox.x : body.x)
    readonly property real popupWidth: win.settingsOpen
        ? settingsBox.width
        : (win.menuOpen ? pinMenuBox.width : body.width)
    mask: Region {
        x: win.hidden ? body.x : Math.min(body.x, win.popupX)
        y: win.hidden ? win.height - 10 : win.popupTop
        width: win.hidden ? body.width
            : Math.max(body.x + body.width, win.popupX + win.popupWidth) - Math.min(body.x, win.popupX)
        height: win.hidden ? 10 : win.height - win.popupTop
    }

    // Show the dock when the pointer touches it; hide it after it leaves.
    HoverHandler {
        id: dockHover
        onHoveredChanged: {
            if (hovered) {
                win.revealed = true
                hideTimer.stop()
            } else if (win.autohide || win.menuOpen || win.settingsOpen) {
                hideTimer.restart()
            }
        }
    }
    Timer {
        id: hideTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (dockHover.hovered) return
            win.menuOpen = false
            win.settingsOpen = false
            if (win.autohide) win.revealed = false
        }
    }


    // One dock cell. 48 px square, 24 px line icon, 3 px running dot.
    component DockSlot: Item {
        id: slot
        property var item: null
        property bool launcher: false
        readonly property bool hovered: pointer.containsMouse
        readonly property var wins: launcher || !item ? [] : win.windowsFor(item.key)
        readonly property bool running: wins.length > 0
        readonly property bool active: {
            for (var i = 0; i < wins.length; i++) {
                if (wins[i].activated) return true
            }
            return false
        }
        readonly property string title: launcher ? "Applications" : (item ? item.name : "")
        readonly property var iconRes: launcher
            ? { source: Qt.resolvedUrl("icons/launcher.svg"), builtin: true, appimage: false }
            : win.iconFor(item, active)

        width: 50
        height: 50
        anchors.verticalCenter: parent.verticalCenter
        scale: pointer.pressed ? 0.96 : 1.0
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: win.hoverFill
            opacity: slot.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
        Image {
            id: icon
            anchors.centerIn: parent
            width: slot.launcher ? 24 : (slot.iconRes.builtin ? 26 : 34)
            height: width
            source: slot.iconRes.source
            sourceSize: Qt.size(68, 68)
            smooth: true
            mipmap: true
            opacity: slot.launcher ? (slot.hovered ? 1.0 : 0.94) : 1.0
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            // Real app icons show with no background tile, in grayscale (logo
            // detail kept). AppImage apps keep their own colors. The launcher
            // grid and built-in fallback drawings are flat-tinted to the ink.
            layer.enabled: slot.launcher || slot.iconRes.builtin || !slot.iconRes.appimage
            layer.effect: MultiEffect {
                saturation: (slot.iconRes.builtin || slot.iconRes.appimage) ? 0.0 : -1.0
                colorization: (slot.launcher || slot.iconRes.builtin) ? 1.0 : 0.0
                colorizationColor: win.ink
            }
        }

        Rectangle {
            visible: !slot.launcher && slot.running
            width: 3
            height: 3
            radius: 1.5
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            color: win.ink
            opacity: slot.active ? 1.0 : 0.45
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }

        Rectangle {
            id: tip
            z: 10
            visible: opacity > 0.001
            opacity: slot.hovered ? 1 : 0
            width: tipLabel.implicitWidth + 18
            height: 26
            radius: 8
            color: win.tipBg
            border.width: 1
            border.color: win.tipBorder
            anchors.horizontalCenter: parent.horizontalCenter
            y: -height - 10 + (slot.hovered ? 0 : 3)
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Text {
                id: tipLabel
                anchors.centerIn: parent
                text: slot.title
                color: win.tipFg
                font.family: "Poppins"
                font.pixelSize: 11
                font.weight: Font.Medium
                renderType: Text.NativeRendering
            }
        }

                    MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onEntered: {
                if (win.menuOpen && (!win.pinTarget || !slot.item || win.pinTarget.key !== slot.item.key))
                    win.menuOpen = false
            }
            onClicked: function(event) {
                if (event.button === Qt.RightButton) {
                    if (slot.launcher)
                        win.openSettings()
                    else
                        win.openPinMenu(slot.item, slot.mapToItem(null, slot.width / 2, 0).x)
                    return
                }
                win.menuOpen = false
                win.settingsOpen = false
                win.revealed = true
                if (slot.launcher) {
                    win.runLauncher()
                } else if (event.button === Qt.MiddleButton) {
                    win.launch(slot.item)
                } else {
                    win.activate(slot.item)
                }
            }
        }
    }

    Rectangle {
        id: body
        anchors.horizontalCenter: parent.horizontalCenter
        width: row.implicitWidth + 24
        height: 68
        // Slides down with a short ease when auto-hide is on, with a small
        // edge left visible so the pointer can bring it back.
        y: win.hidden ? win.height - 6 : win.height - height
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        // Rounded top corners, square bottom corners: the dock sits on the
        // bottom edge like a rectangle from below.
        radius: 0
        topLeftRadius: 24
        topRightRadius: 24
        bottomLeftRadius: 0
        bottomRightRadius: 0
        color: win.surface
        border.width: 1
        border.color: win.borderColor
        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

        RectangularShadow {
            anchors.fill: parent
            radius: 24
            blur: 16
            spread: 0
            offset: Qt.vector2d(0, 2)
            color: win.shadowColor
            z: -1
        }

        // Right-click on the empty dock body opens dock settings. App slots
        // sit above this area, so right-clicking an app shows the pin menu.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: function(event) {
                if (event.button === Qt.RightButton) {
                    win.openSettings()
                } else {
                    win.menuOpen = false
                    win.settingsOpen = false
                }
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            height: 50
            spacing: 6

            DockSlot { launcher: true }

            Item { width: 4; height: 1 }

            Repeater {
                model: win.items
                DockSlot { item: modelData }
            }
        }
    }

    // Right-click on the dock: dock settings.
    Item {
        id: settingsBox
        visible: win.settingsOpen
        z: 24
        width: 268
        height: 92
        x: Math.max(6, Math.min(win.width / 2 - width / 2, win.width - width - 6))
        y: body.y - height - 12
        Rectangle {
            anchors.fill: parent
            radius: 14
            color: win.tipBg
            border.width: 1
            border.color: win.tipBorder
            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 12
                spacing: 4
                Text {
                    text: "DOCK SETTINGS"
                    color: win.tipFg
                    opacity: 0.55
                    font.family: "Poppins"
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    font.letterSpacing: 1.2
                    renderType: Text.NativeRendering
                }
                Item {
                    id: toggleRow
                    width: parent.width
                    height: 38
                    Text {
                        text: "Auto-hide dock"
                        color: win.tipFg
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: "Poppins"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }
                    Rectangle {
                        id: toggleSwitch
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38
                        height: 22
                        radius: 11
                        color: win.autohide ? win.ink : "transparent"
                        border.width: 1
                        border.color: win.autohide ? win.ink : win.tipBorder
                        Rectangle {
                            width: 16
                            height: 16
                            radius: 8
                            anchors.verticalCenter: parent.verticalCenter
                            x: win.autohide ? parent.width - width - 3 : 3
                            color: win.autohide ? (win.darkMode ? "#0b0b0b" : "#fafafa") : win.tipFg
                            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.toggleAutohide()
                    }
                }
            }
        }
    }

    // Right-click menu: pin or unpin the app from the dock.
    Item {
        id: pinMenuBox
        visible: win.menuOpen
        z: 20
        width: pinLabel.implicitWidth + 30
        height: 36
        x: Math.max(6, Math.min(win.menuCenterX - width / 2, win.width - width - 6))
        y: body.y - height - 10
        Rectangle {
            anchors.fill: parent
            radius: 10
            color: win.tipBg
            border.width: 1
            border.color: win.tipBorder
            Text {
                id: pinLabel
                anchors.centerIn: parent
                text: win.menuPinned ? "Unpin from dock" : "Pin to dock"
                color: win.tipFg
                font.family: "Poppins"
                font.pixelSize: 11
                font.weight: Font.Medium
                renderType: Text.NativeRendering
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                win.togglePin(win.pinTarget)
                win.menuOpen = false
            }
        }
    }
}
