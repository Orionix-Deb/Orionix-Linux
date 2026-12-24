// Orionix app launcher — opens on Super+Space.
// Full-screen app grid: search field on top, 7 columns of apps below.
// Icons are the real app icons in grayscale (default icons keep their
// detail); only AppImage apps keep their own colors. Type to filter,
// arrows to move, Enter to open, Esc or a click outside the grid closes.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: win

    // ── theme (same palette as the dock) ─────────────────────────────────────
    property string mode: "dark"
    readonly property bool darkMode: mode !== "light"
    readonly property color ink: darkMode ? "#f2f2f2" : "#111111"
    readonly property color dimInk: darkMode
        ? Qt.rgba(0.949, 0.949, 0.949, 0.55)
        : Qt.rgba(0.067, 0.067, 0.067, 0.55)
    readonly property color surface: darkMode ? "#0a0a0a" : "#f7f7f7"
    readonly property color line: darkMode
        ? Qt.rgba(1, 1, 1, 0.12)
        : Qt.rgba(0, 0, 0, 0.10)
    readonly property color selectFill: darkMode
        ? Qt.rgba(1, 1, 1, 0.12)
        : Qt.rgba(0, 0, 0, 0.085)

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

    // ── app list ─────────────────────────────────────────────────────────────
    property string query: ""
    property int selected: 0
    readonly property int cols: 7

    // ── dock pins (right-click on an app) ────────────────────────────────────
    readonly property string dockConfigPath: Quickshell.env("ORIONIX_DOCK_CONFIG") || home + "/.config/orionix/dock.json"
    property var pinnedIds: ["zen.desktop", "foot.desktop"]
    property bool configLoaded: false
    property bool dockAutohide: false
    property string dockLauncher: ""
    property bool menuOpen: false
    property var menuApp: null
    property real menuX: 0
    property real menuY: 0
    readonly property bool menuPinned: menuApp ? isPinnedId(menuApp.id) : false

    FileView {
        path: win.dockConfigPath
        watchChanges: true
        printErrors: false
        onLoaded: {
            try {
                var data = JSON.parse(String(text()))
                if (data && Array.isArray(data.pinned)) {
                    win.pinnedIds = data.pinned.map(String)
                    win.configLoaded = true
                }
                if (data && typeof data.autohide === "boolean") win.dockAutohide = data.autohide
                if (data && typeof data.launcher === "string") win.dockLauncher = data.launcher
            } catch (error) {
                // Keep the default pins when the file is malformed.
            }
        }
        onFileChanged: reload()
    }

    function isPinnedId(id) {
        var target = String(id || "").replace(/\.desktop$/, "").toLowerCase()
        for (var i = 0; i < win.pinnedIds.length; i++) {
            if (String(win.pinnedIds[i]).replace(/\.desktop$/, "").toLowerCase() === target) return true
        }
        return false
    }

    function writePinned(ids) {
        var clean = []
        for (var i = 0; i < ids.length; i++) {
            clean.push('"' + String(ids[i]).replace(/["\\]/g, "") + '"')
        }
        var fields = ['"pinned":[' + clean.join(",") + ']',
                      '"autohide":' + (win.dockAutohide ? "true" : "false")]
        if (win.dockLauncher) {
            fields.push('"launcher":"' + String(win.dockLauncher).replace(/["\\]/g, "") + '"')
        }
        var json = '{' + fields.join(",") + '}'
        var dir = win.home + "/.config/orionix"
        Quickshell.execDetached(["bash", "-c",
            'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/dock.json"',
            "orionix-pin", dir, json])
    }

    function togglePin(app) {
        if (!app) return
        var target = String(app.id || "").replace(/\.desktop$/, "").toLowerCase()
        var id = String(app.id || "")
        if (id.slice(-8) !== ".desktop") id += ".desktop"
        var out = []
        var found = false
        for (var i = 0; i < win.pinnedIds.length; i++) {
            var p = String(win.pinnedIds[i])
            if (String(p).replace(/\.desktop$/, "").toLowerCase() === target) { found = true; continue }
            out.push(p)
        }
        if (!found) out.push(id)
        win.pinnedIds = out
        writePinned(out)
    }

    function openAppMenu(app, posX, posY) {
        if (!app) return
        win.menuApp = app
        win.menuX = posX
        win.menuY = posY
        win.menuOpen = true
    }

    readonly property var apps: {
        var out = []
        var values = DesktopEntries.applications.values
        for (var i = 0; i < values.length; i++) {
            var e = values[i]
            if (!e || !e.name) continue
            if (e.noDisplay) continue
            if (win.isHiddenEntry(String(e.id || ""))) continue
            var cmd = e.command || []
            if (cmd.length === 0) continue
            var id = String(e.id || "")
            var name = String(e.name)
            var icon = String(e.icon || "")
            var startupClass = String(e.startupClass || "")
            var key = win.iconKey(id + " " + name + " " + icon)
            var real = win.findIcon(icon, id.replace(/\.desktop$/, ""), startupClass)
            out.push({
                id: id,
                name: name,
                key: key,
                source: real ? real : Qt.resolvedUrl("icons/" + key + ".svg"),
                builtin: !real,
                appimage: /\.appimage/i.test(cmd.join(" "))
            })
        }
        out.sort(function(a, b) {
            var x = a.name.toLowerCase(), y = b.name.toLowerCase()
            return x < y ? -1 : (x > y ? 1 : 0)
        })
        return out
    }

    readonly property var filtered: {
        var q = query.trim().toLowerCase()
        if (!q) return apps
        var out = []
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i]
            if (a.name.toLowerCase().indexOf(q) !== -1 || a.id.toLowerCase().indexOf(q) !== -1) out.push(a)
        }
        return out
    }

    // Helper tools whose desktop files lack NoDisplay but are not real apps.
    function isHiddenEntry(id) {
        var value = String(id || "").toLowerCase()
        var hidden = ["footclient", "foot-client", "foot-server", "qv4l2", "qvidcap",
                      "avahi-discover", "bssh", "bvnc", "destkop", "xcape"]
        for (var i = 0; i < hidden.length; i++) {
            if (value.indexOf(hidden[i]) !== -1) return true
        }
        return false
    }

    // Map an app to one of the built-in monochrome drawings.
    function iconKey(text) {
        var value = String(text || "").toLowerCase()
        if (/foot|alacritty|kitty|ghostty|terminal|konsole|wezterm|xterm|console/.test(value)) return "terminal"
        if (/chrome|chromium|brave|firefox|zen-|helium|browser|edge/.test(value)) return "browser"
        if (/folio|nautilus|thunar|dolphin|nemo|files|file.manager/.test(value)) return "files"
        if (/code|zed|obsidian|nvim|neovim|helix|editor|omawrite|sublime|emacs|vim|gedit|texteditor/.test(value)) return "editor"
        if (/spotify|music|cliamp|rhythmbox|audacious|amberol|elisa|mpv|vlc|video/.test(value) && /spotify|music|cliamp|rhythmbox|audacious|amberol|elisa/.test(value)) return "music"
        if (/settings|control.center|pavucontrol|preferences|fcitx/.test(value)) return "settings"
        if (/pinta|gimp|eog|imv|omaview|image|papers|loupe|inkscape|photo|snapshot|camera/.test(value)) return "image"
        if (/video|totem|mpv|vlc/.test(value)) return "video"
        if (/mail|thunderbird|evolution|geary/.test(value)) return "mail"
        if (/chat|discord|telegram|signal|whatsapp|slack|element|conversations/.test(value)) return "chat"
        if (/calendar|clocks|clock|alarm/.test(value)) return "calendar"
        if (/calculator|calc|kcalc|qalc/.test(value)) return "calculator"
        if (/notes|writer|libreoffice|plain/.test(value)) return "notes"
        if (/archive|file-roller|ark/.test(value)) return "archive"
        if (/download|transmission|qbittorrent/.test(value)) return "download"
        if (/user|avatar/.test(value)) return "user"
        return "apps"
    }

    // Real app icon from the desktop entry (any app, also ones installed
    // later). Returns "" when no theme icon exists; the built-in drawing is
    // used then.
    function findIcon(icon, appId, startupClass) {
        icon = String(icon || "")
        if (icon.indexOf("file://") === 0 || icon.indexOf("image://") === 0) return icon
        if (icon.charAt(0) === "/") return "file://" + icon
        var names = []
        if (icon) names.push(icon)
        if (appId) names.push(appId)
        if (startupClass) names.push(startupClass)
        for (var i = 0; i < names.length; i++) {
            var path = Quickshell.iconPath(names[i], true)
            if (path) return path
        }
        return ""
    }

    function launch(app) {
        if (!app) return
        var id = String(app.id || "")
        if (id.slice(-8) === ".desktop") id = id.slice(0, -8)
        if (id) Quickshell.execDetached(["gtk-launch", id + ".desktop"])
        Qt.quit()
    }

    function move(dx, dy) {
        var total = filtered.length
        if (total === 0) return
        var next = selected
        if (dx === 1) next = selected + 1
        else if (dx === -1) next = selected - 1
        else if (dy === 1) next = selected + cols
        else if (dy === -1) next = selected - cols
        if (next < 0) next = 0
        if (next > total - 1) next = total - 1
        selected = next
        grid.positionViewAtIndex(selected, GridView.Contain)
    }

    onQueryChanged: {
        selected = 0
        grid.positionViewAtBeginning()
    }

    // ── surface ──────────────────────────────────────────────────────────────
    color: win.surface
    WlrLayershell.namespace: "orionix-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    // A click on the empty background closes the menu, then the launcher.
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (win.menuOpen) win.menuOpen = false
            else Qt.quit()
        }
    }

    Item {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 88

        TextInput {
            id: search
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 34
            anchors.rightMargin: 34
            anchors.verticalCenter: parent.verticalCenter
            focus: true
            color: win.ink
            selectionColor: win.selectFill
            selectedTextColor: win.ink
            font.family: "Poppins"
            font.pixelSize: 17
            clip: true
            renderType: Text.NativeRendering

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: search.text.length === 0
                text: "Search apps..."
                color: win.dimInk
                font.family: "Poppins"
                font.pixelSize: 17
                renderType: Text.NativeRendering
            }

            onTextChanged: win.query = text
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    if (win.menuOpen) win.menuOpen = false
                    else Qt.quit()
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    win.launch(win.filtered[win.selected]); event.accepted = true
                } else if (event.key === Qt.Key_Right) {
                    win.move(1, 0); event.accepted = true
                } else if (event.key === Qt.Key_Left) {
                    win.move(-1, 0); event.accepted = true
                } else if (event.key === Qt.Key_Down) {
                    win.move(0, 1); event.accepted = true
                } else if (event.key === Qt.Key_Up) {
                    win.move(0, -1); event.accepted = true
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

    GridView {
        id: grid
        anchors.top: divider.bottom
        anchors.topMargin: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.right: parent.right
        anchors.rightMargin: 18
        cellWidth: width / win.cols
        cellHeight: 136
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 6000
        model: win.filtered
        currentIndex: win.selected

        delegate: Item {
            id: cell
            width: grid.cellWidth
            height: grid.cellHeight
            readonly property bool current: index === win.selected

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                radius: 14
                color: win.selectFill
                opacity: cell.current ? 1 : (pointer.containsMouse ? 0.55 : 0)
                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            }

            Column {
                anchors.centerIn: parent
                spacing: 9

                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 60
                    height: 60
                    source: modelData.source
                    sourceSize: Qt.size(120, 120)
                    smooth: true
                    mipmap: true
                    // Real icons stay grayscale so their logo detail shows
                    // (light on dark, dark on light). Built-in drawings are
                    // flat-tinted to the ink color. AppImage apps (their icon
                    // is packed in the AppImage) keep their own colors.
                    layer.enabled: !modelData.appimage
                    layer.effect: MultiEffect {
                        saturation: modelData.builtin ? 0.0 : -1.0
                        colorization: modelData.builtin ? 1.0 : 0.0
                        colorizationColor: win.ink
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, grid.cellWidth - 18)
                    text: modelData.name
                    color: win.ink
                    opacity: cell.current ? 1.0 : 0.86
                    font.family: "Poppins"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    renderType: Text.NativeRendering
                }
            }

            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(event) {
                    if (event.button === Qt.RightButton) {
                        var p = pointer.mapToItem(null, event.x, event.y)
                        win.openAppMenu(modelData, p.x, p.y)
                        return
                    }
                    win.menuOpen = false
                    win.selected = index
                    win.launch(modelData)
                }
            }
        }
    }

    // Keeps the search field focused when the panel is clicked.
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: search.forceActiveFocus()
    }

    // Right-click menu: pin or unpin the app from the dock.
    Item {
        id: appMenu
        visible: win.menuOpen
        z: 100
        width: appMenuLabel.implicitWidth + 30
        height: 38
        x: Math.max(8, Math.min(win.menuX, win.width - width - 8))
        y: Math.max(8, Math.min(win.menuY, win.height - height - 8))
        Rectangle {
            anchors.fill: parent
            radius: 10
            color: win.darkMode ? "#1b1b1b" : "#ffffff"
            border.width: 1
            border.color: win.darkMode ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.14)
            Text {
                id: appMenuLabel
                anchors.centerIn: parent
                text: win.menuPinned ? "Unpin from dock" : "Pin to dock"
                color: win.ink
                font.family: "Poppins"
                font.pixelSize: 12
                font.weight: Font.Medium
                renderType: Text.NativeRendering
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                win.togglePin(win.menuApp)
                win.menuOpen = false
                search.forceActiveFocus()
            }
        }
    }

    Component.onCompleted: search.forceActiveFocus()
}
