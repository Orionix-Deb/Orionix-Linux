// Orionix graphical installer — full screen on the live image.
// Left: steps. Right: the page for the current option, with "ORIONIX
// INSTALLER" on top. Collects time zone, keyboard, region, disk and user
// details, then runs orionix-install and shows the progress.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: win

    // ── theme ────────────────────────────────────────────────────────────────
    readonly property color ink: "#f2f2f2"
    readonly property color dimInk: Qt.rgba(0.949, 0.949, 0.949, 0.62)
    readonly property color faintInk: Qt.rgba(0.949, 0.949, 0.949, 0.38)
    readonly property color line: Qt.rgba(1, 1, 1, 0.55)
    readonly property color softLine: Qt.rgba(1, 1, 1, 0.16)
    readonly property color selectFill: Qt.rgba(1, 1, 1, 0.12)
    readonly property color fieldBg: Qt.rgba(1, 1, 1, 0.06)
    readonly property color btnBg: "#f2f2f2"
    readonly property color btnFg: "#0b0b0b"

    FontLoader { id: fontRegular; source: "file:///opt/orionix/branding/fonts/Poppins-Regular.ttf" }
    FontLoader { id: fontMedium; source: "file:///opt/orionix/branding/fonts/Poppins-Medium.ttf" }
    FontLoader { id: fontSemi; source: "file:///opt/orionix/branding/fonts/Poppins-SemiBold.ttf" }
    FontLoader { id: fontBold; source: "file:///opt/orionix/branding/fonts/Poppins-Bold.ttf" }

    // ── state ────────────────────────────────────────────────────────────────
    readonly property var stepNames: ["Time zone", "Keyboard", "Region", "Disk", "User", "Summary"]
    property int step: 0
    property var timezones: []
    property string tzQuery: ""
    property var keymaps: [
        { code: "us", xkb: "us", name: "English (US)" },
        { code: "uk", xkb: "gb", name: "English (UK)" },
        { code: "de", xkb: "de", name: "German" },
        { code: "fr", xkb: "fr", name: "French" },
        { code: "es", xkb: "es", name: "Spanish" },
        { code: "it", xkb: "it", name: "Italian" },
        { code: "pt-latin1", xkb: "pt", name: "Portuguese" },
        { code: "br-abnt2", xkb: "br", name: "Portuguese (Brazil)" },
        { code: "nl", xkb: "nl", name: "Dutch" },
        { code: "pl", xkb: "pl", name: "Polish" },
        { code: "sv-latin1", xkb: "se", name: "Swedish" },
        { code: "dk", xkb: "dk", name: "Danish" },
        { code: "no", xkb: "no", name: "Norwegian" },
        { code: "fi", xkb: "fi", name: "Finnish" },
        { code: "gr", xkb: "gr", name: "Greek" },
        { code: "ru", xkb: "ru", name: "Russian" },
        { code: "trq", xkb: "tr", name: "Turkish" },
        { code: "us", xkb: "ara", name: "Arabic" },
        { code: "us", xkb: "in", name: "English (India)" },
        { code: "il", xkb: "il", name: "Hebrew" },
        { code: "jp106", xkb: "jp", name: "Japanese" },
        { code: "us", xkb: "kr", name: "Korean" },
        { code: "us", xkb: "cn", name: "Chinese" }
    ]
    property var locales: [
        { code: "en_US.UTF-8", name: "English (United States)" },
        { code: "en_GB.UTF-8", name: "English (United Kingdom)" },
        { code: "de_DE.UTF-8", name: "German" },
        { code: "fr_FR.UTF-8", name: "French" },
        { code: "es_ES.UTF-8", name: "Spanish" },
        { code: "it_IT.UTF-8", name: "Italian" },
        { code: "pt_BR.UTF-8", name: "Portuguese (Brazil)" },
        { code: "pt_PT.UTF-8", name: "Portuguese (Portugal)" },
        { code: "nl_NL.UTF-8", name: "Dutch" },
        { code: "pl_PL.UTF-8", name: "Polish" },
        { code: "sv_SE.UTF-8", name: "Swedish" },
        { code: "ru_RU.UTF-8", name: "Russian" },
        { code: "tr_TR.UTF-8", name: "Turkish" },
        { code: "ar_SA.UTF-8", name: "Arabic" },
        { code: "C.UTF-8", name: "English (C, UTF-8)" }
    ]
    property var disks: []
    property bool isUefi: false
    property bool probeDone: false
    property string tz: "UTC"
    property string keymap: "us"
    property string localeCode: "en_US.UTF-8"
    property string selectedDiskDev: ""
    property string username: "orionix"
    property string hostname: "orionix"
    property string password: ""
    property string password2: ""
    property bool confirmOpen: false
    property string currentTask: "Preparing..."
    property string installLog: ""
    property string failText: ""
    property int logLines: 0
    property string installedDisk: ""
    property string installedUser: ""
    property string installedHost: ""

    readonly property var selectedDisk: {
        for (var i = 0; i < win.disks.length; i++) {
            if (win.disks[i].dev === win.selectedDiskDev) return win.disks[i]
        }
        return null
    }
    readonly property var selectedKeymap: {
        for (var i = 0; i < win.keymaps.length; i++) {
            if (win.keymaps[i].xkb === win.keymap) return win.keymaps[i]
        }
        return win.keymaps[0]
    }
    readonly property var selectedLocale: {
        for (var i = 0; i < win.locales.length; i++) {
            if (win.locales[i].code === win.localeCode) return win.locales[i]
        }
        return win.locales[0]
    }
    readonly property string diskLabel: win.selectedDisk
        ? (win.selectedDisk.dev + "  (" + win.selectedDisk.size + ", " + win.selectedDisk.model + ")")
        : "No disk selected"
    readonly property string firmwareLabel: win.isUefi
        ? "UEFI (systemd-boot)" : "BIOS (GRUB)"
    readonly property string layoutLabel: win.isUefi
        ? "1 GB EFI system partition + ext4 root partition"
        : "512 MB boot partition + ext4 root partition"

    readonly property var filteredZones: {
        var q = win.tzQuery.trim().toLowerCase()
        if (!q) return win.timezones
        var out = []
        for (var i = 0; i < win.timezones.length; i++) {
            var z = win.timezones[i]
            if (z.toLowerCase().indexOf(q) !== -1) out.push(z)
        }
        return out
    }

    function validUsername(v) {
        return /^[a-z_][a-z0-9_-]{0,31}$/.test(String(v))
    }
    function validHostname(v) {
        return /^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$/.test(String(v))
    }
    readonly property bool usernameOk: win.username.length === 0 || validUsername(win.username)
    readonly property bool hostnameOk: win.hostname.length === 0 || validHostname(win.hostname)
    readonly property bool passwordOk: win.password.length > 0 && win.password === win.password2
    readonly property bool userOk: win.username.length > 0 && validUsername(win.username)
        && win.hostname.length > 0 && validHostname(win.hostname) && win.passwordOk
    readonly property bool canContinue: {
        if (win.step === 3) return win.selectedDiskDev.length > 0
        if (win.step === 4) return win.userOk
        return true
    }

    // ── probe (firmware, time zones, disks) ──────────────────────────────────
    Process {
        id: probeProc
        running: true
        command: ["/usr/local/bin/orionix-probe"]
        stdout: SplitParser {
            onRead: function(line) {
                var value = String(line).trim()
                if (value.indexOf("uefi=") === 0) {
                    win.isUefi = value.slice(5) === "1"
                } else if (value.indexOf("tz=") === 0) {
                    var zone = value.slice(3)
                    if (zone && win.timezones.indexOf(zone) === -1)
                        win.timezones = win.timezones.concat([zone])
                } else if (value.indexOf("disk=") === 0) {
                    var parts = value.slice(5).split("|")
                    if (parts[0]) {
                        win.disks = win.disks.concat([{
                            dev: parts[0],
                            size: parts[1] || "",
                            model: parts[2] || "-"
                        }])
                    }
                }
            }
        }
        onExited: function(code) {
            win.probeDone = true
            if (win.disks.length === 1) win.selectedDiskDev = win.disks[0].dev
        }
    }

    // ── install process ──────────────────────────────────────────────────────
    Process {
        id: installProc
        running: false
        stdout: SplitParser {
            onRead: function(line) { win.addLogLine(String(line)) }
        }
        stderr: SplitParser {
            onRead: function(line) { win.addLogLine(String(line)) }
        }
        onExited: function(code) {
            if (code === 0) {
                win.currentTask = "Finished"
                win.step = 7
            } else {
                win.failText = "The installer stopped with exit code " + code + "."
                win.step = 8
            }
        }
    }

    function addLogLine(line) {
        if (line.length === 0) return
        var mark = line.indexOf("==>")
        if (mark !== -1) win.currentTask = line.slice(mark + 3).trim()
        win.logLines += 1
        win.installLog += line + "\n"
        if (win.installLog.length > 40000) {
            win.installLog = win.installLog.slice(win.installLog.length - 30000)
        }
    }

    function startInstall() {
        win.confirmOpen = false
        win.installedDisk = win.selectedDiskDev
        win.installedUser = win.username
        win.installedHost = win.hostname
        win.installLog = ""
        win.failText = ""
        win.logLines = 0
        win.currentTask = "Preparing the disk..."
        win.step = 6
        installProc.command = [
            "/usr/local/bin/orionix-install",
            "--yes",
            "--disk", win.selectedDiskDev,
            "--user", win.username,
            "--password", win.password,
            "--hostname", win.hostname,
            "--timezone", win.tz,
            "--keymap", win.selectedKeymap.code,
            "--xkb", win.selectedKeymap.xkb,
            "--locale", win.localeCode,
            "--no-reboot"
        ]
        installProc.running = true
    }

    Process {
        id: powerProc
        running: false
    }
    function rebootNow() {
        powerProc.command = ["bash", "-c", "sync; reboot -f"]
        powerProc.running = true
    }
    function poweroffNow() {
        powerProc.command = ["bash", "-c", "sync; poweroff -f"]
        powerProc.running = true
    }

    // ── navigation ───────────────────────────────────────────────────────────
    function goNext() {
        if (win.step === 5) {
            win.confirmOpen = true
            return
        }
        if (win.step < 5) win.step = win.step + 1
    }
    function goBack() {
        if (win.step > 0 && win.step <= 5) win.step = win.step - 1
    }
    function goStep(index) {
        if (win.step <= 5 && index >= 0 && index <= 5) win.step = index
    }

    // ── surface ──────────────────────────────────────────────────────────────
    color: "transparent"
    WlrLayershell.namespace: "orionix-installer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    // Backdrop: the dune wallpaper under a dark veil.
    Image {
        anchors.fill: parent
        source: "file:///opt/orionix/branding/wallpapers/orionix-dark.jpg"
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.02, 0.02, 0.02, 0.84) }
            GradientStop { position: 1.0; color: Qt.rgba(0.02, 0.02, 0.02, 0.72) }
        }
    }

    // ── shared components ────────────────────────────────────────────────────
    component NavButton: Rectangle {
        id: btn
        property string label: "Next"
        property bool primary: false
        signal clicked()
        width: Math.max(96, btnLabel.implicitWidth + 46)
        height: 42
        radius: 10
        color: primary
            ? win.ink
            : (mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
        border.width: primary ? 0 : 1
        border.color: win.line
        opacity: btn.enabled ? 1 : 0.4
        Behavior on color { ColorAnimation { duration: 120 } }
        Text {
            id: btnLabel
            anchors.centerIn: parent
            text: btn.label
            color: btn.primary ? win.btnFg : win.ink
            font.family: "Poppins"
            font.pixelSize: 13
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: btn.enabled
            onClicked: btn.clicked()
        }
    }

    component PickRow: Rectangle {
        id: prow
        property string title: ""
        property string subtitle: ""
        property bool selected: false
        signal picked()
        width: parent ? parent.width : 0
        height: prow.subtitle.length > 0 ? 54 : 40
        radius: 10
        color: prow.selected
            ? win.selectFill
            : (hover.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
        border.width: prow.selected ? 1 : 0
        border.color: Qt.rgba(1, 1, 1, 0.35)
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                text: prow.title
                color: win.ink
                font.family: "Poppins"
                font.pixelSize: 14
                font.weight: prow.selected ? Font.Medium : Font.Regular
                elide: Text.ElideRight
                width: parent.width
                renderType: Text.NativeRendering
            }
            Text {
                visible: prow.subtitle.length > 0
                text: prow.subtitle
                color: win.dimInk
                font.family: "Poppins"
                font.pixelSize: 11
                elide: Text.ElideRight
                width: parent.width
                renderType: Text.NativeRendering
            }
        }
        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: prow.picked()
        }
    }

    component LabeledField: Column {
        id: field
        property string label: ""
        property string value: ""
        property bool secret: false
        property bool autoFocus: false
        property string error: ""
        signal edited(string value)
        spacing: 7
        Text {
            text: field.label
            color: win.dimInk
            font.family: "Poppins"
            font.pixelSize: 12
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }
        Rectangle {
            width: parent.width
            height: 42
            radius: 10
            color: win.fieldBg
            border.width: 1
            border.color: input.activeFocus ? Qt.rgba(0.949, 0.949, 0.949, 0.72) : win.softLine
            TextInput {
                id: input
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                color: win.ink
                selectionColor: win.selectFill
                selectedTextColor: win.ink
                font.family: "Poppins"
                font.pixelSize: 14
                echoMode: field.secret ? TextInput.Password : TextInput.Normal
                selectByMouse: true
                focus: field.autoFocus && win.step === 4
                text: field.value
                onTextChanged: {
                    if (text !== field.value) field.edited(text)
                }
                Keys.onReturnPressed: if (win.step <= 5) win.goNext()
                Keys.onEnterPressed: if (win.step <= 5) win.goNext()
            }
        }
        Text {
            visible: field.error.length > 0
            text: field.error
            color: win.dimInk
            font.family: "Poppins"
            font.pixelSize: 11
            renderType: Text.NativeRendering
        }
    }

    component SummaryLine: Item {
        id: sline
        property string label: ""
        property string value: ""
        width: parent ? parent.width : 0
        height: 34
        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: sline.label
            color: win.dimInk
            font.family: "Poppins"
            font.pixelSize: 13
            renderType: Text.NativeRendering
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 220
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: sline.value
            color: win.ink
            font.family: "Poppins"
            font.pixelSize: 13
            font.weight: Font.Medium
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
    }

    // ── frame ────────────────────────────────────────────────────────────────
    Rectangle {
        id: frame
        anchors.fill: parent
        anchors.margins: 32
        color: Qt.rgba(0, 0, 0, 0.28)
        border.width: 1
        border.color: win.line

        // Sidebar: the steps.
        Item {
            id: sidebar
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 248

            Column {
                id: stepColumn
                anchors.top: parent.top
                anchors.topMargin: 92
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 36
                spacing: 6
                Repeater {
                    model: win.stepNames
                    delegate: Rectangle {
                        width: stepColumn.width
                        height: 42
                        radius: 10
                        color: (index === win.step && win.step <= 5)
                            ? win.selectFill : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: (index === win.step && win.step <= 5)
                                ? win.ink : win.dimInk
                            font.family: "Poppins"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.goStep(index)
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 26
                text: "ORIONIX 0.1.0"
                color: win.faintInk
                font.family: "Poppins"
                font.pixelSize: 10
                font.weight: Font.Medium
                font.letterSpacing: 1.5
                renderType: Text.NativeRendering
            }
        }

        Rectangle {
            anchors.left: sidebar.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: win.line
        }

        // Main area.
        Item {
            id: main
            anchors.left: sidebar.right
            anchors.leftMargin: 1
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom

            Item {
                id: header
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 118

                Text {
                    id: titleText
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 38
                    text: "ORIONIX INSTALLER"
                    color: win.ink
                    font.family: "Poppins"
                    font.pixelSize: 27
                    font.weight: Font.Bold
                    font.letterSpacing: 1.6
                    renderType: Text.NativeRendering
                }
                Rectangle {
                    anchors.horizontalCenter: titleText.horizontalCenter
                    anchors.top: titleText.bottom
                    anchors.topMargin: 6
                    width: titleText.implicitWidth
                    height: 2
                    color: win.ink
                }
            }

            // Footer with Back / Next.
            Item {
                id: footer
                visible: win.step <= 5
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 92

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 48
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Orionix installer"
                    color: win.faintInk
                    font.family: "Poppins"
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                }
                NavButton {
                    id: nextBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 48
                    anchors.verticalCenter: parent.verticalCenter
                    label: win.step === 5 ? "Install Orionix" : "Next"
                    primary: true
                    enabled: win.canContinue
                    onClicked: win.goNext()
                }
                NavButton {
                    id: backBtn
                    visible: win.step > 0
                    anchors.right: nextBtn.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Back"
                    onClicked: win.goBack()
                }
            }

            // Current page.
            Item {
                id: content
                anchors.left: parent.left
                anchors.leftMargin: 48
                anchors.right: parent.right
                anchors.rightMargin: 48
                anchors.top: header.bottom
                anchors.bottom: footer.top

                // ── 0: Time zone ────────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 0

                    Rectangle {
                        id: tzSearchBox
                        width: 420
                        height: 44
                        radius: 10
                        color: win.fieldBg
                        border.width: 1
                        border.color: tzSearch.activeFocus ? Qt.rgba(0.949, 0.949, 0.949, 0.72) : win.softLine
                        TextInput {
                            id: tzSearch
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            color: win.ink
                            selectionColor: win.selectFill
                            selectedTextColor: win.ink
                            font.family: "Poppins"
                            font.pixelSize: 14
                            focus: win.step === 0
                            onTextChanged: win.tzQuery = text
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: tzSearch.text.length === 0
                                text: "Search time zones..."
                                color: win.dimInk
                                font.family: "Poppins"
                                font.pixelSize: 14
                                renderType: Text.NativeRendering
                            }
                        }
                    }

                    ListView {
                        id: tzList
                        anchors.top: tzSearchBox.bottom
                        anchors.topMargin: 14
                        anchors.bottom: parent.bottom
                        width: 420
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickDeceleration: 6000
                        model: win.filteredZones
                        spacing: 2
                        delegate: PickRow {
                            title: modelData
                            selected: modelData === win.tz
                            onPicked: win.tz = modelData
                        }
                    }

                    Item {
                        anchors.left: tzList.right
                        anchors.leftMargin: 64
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 24
                        Text {
                            text: win.tz
                            color: win.ink
                            font.family: "Poppins"
                            font.pixelSize: 34
                            font.weight: Font.SemiBold
                            elide: Text.ElideRight
                            width: parent.width
                            renderType: Text.NativeRendering
                        }
                        Text {
                            anchors.top: parent.top
                            anchors.topMargin: 54
                            text: "Selected time zone"
                            color: win.dimInk
                            font.family: "Poppins"
                            font.pixelSize: 12
                            renderType: Text.NativeRendering
                        }
                        Text {
                            anchors.top: parent.top
                            anchors.topMargin: 100
                            width: parent.width
                            text: "Type in the search box to filter the list. UTC is the default."
                            color: win.faintInk
                            wrapMode: Text.WordWrap
                            font.family: "Poppins"
                            font.pixelSize: 12
                            renderType: Text.NativeRendering
                        }
                    }
                }

                // ── 1: Keyboard layout ──────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 1

                    ListView {
                        id: keymapList
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 420
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickDeceleration: 6000
                        model: win.keymaps
                        spacing: 2
                        delegate: PickRow {
                            title: modelData.name
                            subtitle: modelData.xkb
                            selected: modelData.xkb === win.selectedKeymap.xkb
                            onPicked: win.keymap = modelData.xkb
                        }
                    }

                    Item {
                        anchors.left: keymapList.right
                        anchors.leftMargin: 64
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 24
                        Text {
                            text: win.selectedKeymap.xkb
                            color: win.ink
                            font.family: "Poppins"
                            font.pixelSize: 34
                            font.weight: Font.SemiBold
                            renderType: Text.NativeRendering
                        }
                        Text {
                            anchors.top: parent.top
                            anchors.topMargin: 48
                            text: win.selectedKeymap.name
                            color: win.dimInk
                            font.family: "Poppins"
                            font.pixelSize: 14
                            renderType: Text.NativeRendering
                        }
                        Text {
                            anchors.top: parent.top
                            anchors.topMargin: 96
                            width: parent.width
                            text: "This layout is used in the console and in Hyprland."
                            color: win.faintInk
                            wrapMode: Text.WordWrap
                            font.family: "Poppins"
                            font.pixelSize: 12
                            renderType: Text.NativeRendering
                        }
                    }
                }

                // ── 2: Region / language ────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 2

                    ListView {
                        id: localeList
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 420
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickDeceleration: 6000
                        model: win.locales
                        spacing: 2
                        delegate: PickRow {
                            title: modelData.code
                            subtitle: modelData.name
                            selected: modelData.code === win.localeCode
                            onPicked: win.localeCode = modelData.code
                        }
                    }

                    Item {
                        anchors.left: localeList.right
                        anchors.leftMargin: 64
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 24
                        Text {
                            text: win.selectedLocale.code
                            color: win.ink
                            font.family: "Poppins"
                            font.pixelSize: 34
                            font.weight: Font.SemiBold
                            renderType: Text.NativeRendering
                        }
                        Text {
                            anchors.top: parent.top
                            anchors.topMargin: 48
                            text: win.selectedLocale.name
                            color: win.dimInk
                            font.family: "Poppins"
                            font.pixelSize: 14
                            renderType: Text.NativeRendering
                        }
                        Text {
                            anchors.top: parent.top
                            anchors.topMargin: 96
                            width: parent.width
                            text: "This sets the system language and locale."
                            color: win.faintInk
                            wrapMode: Text.WordWrap
                            font.family: "Poppins"
                            font.pixelSize: 12
                            renderType: Text.NativeRendering
                        }
                    }
                }

                // ── 3: Disk ─────────────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 3

                    ListView {
                        id: diskList
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 230
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: win.disks
                        spacing: 4
                        delegate: PickRow {
                            title: modelData.dev + "   " + modelData.size
                            subtitle: modelData.model
                            selected: modelData.dev === win.selectedDiskDev
                            onPicked: win.selectedDiskDev = modelData.dev
                        }
                    }

                    Text {
                        visible: win.probeDone && win.disks.length === 0
                        anchors.top: parent.top
                        text: "No disk found. Connect a disk and start again."
                        color: win.ink
                        font.family: "Poppins"
                        font.pixelSize: 14
                        renderType: Text.NativeRendering
                    }

                    Rectangle {
                        visible: win.selectedDiskDev.length > 0
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 250
                        height: 150
                        radius: 12
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: win.softLine
                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 22
                            anchors.right: parent.right
                            anchors.rightMargin: 22
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Text {
                                text: "All data on " + win.selectedDiskDev + " will be erased."
                                color: win.ink
                                font.family: "Poppins"
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                renderType: Text.NativeRendering
                            }
                            Text {
                                text: "Firmware: " + win.firmwareLabel + "   ·   Layout: " + win.layoutLabel
                                color: win.dimInk
                                wrapMode: Text.WordWrap
                                width: parent.width
                                font.family: "Poppins"
                                font.pixelSize: 12
                                renderType: Text.NativeRendering
                            }
                            Text {
                                text: "The installer partitions, formats and installs Orionix on this disk."
                                color: win.faintInk
                                wrapMode: Text.WordWrap
                                width: parent.width
                                font.family: "Poppins"
                                font.pixelSize: 12
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                }

                // ── 4: User ─────────────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 4

                    Column {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.topMargin: 10
                        width: 360
                        spacing: 20
                        LabeledField {
                            label: "Username"
                            width: parent.width
                            autoFocus: true
                            value: win.username
                            error: !win.usernameOk
                                ? "Use lower-case letters, digits, _ and - (max 32)." : ""
                            onEdited: win.username = value
                        }
                        LabeledField {
                            label: "Computer name"
                            width: parent.width
                            value: win.hostname
                            error: !win.hostnameOk
                                ? "Use letters, digits and - only." : ""
                            onEdited: win.hostname = value
                        }
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 410
                        anchors.top: parent.top
                        anchors.topMargin: 10
                        width: 360
                        spacing: 20
                        LabeledField {
                            label: "Password"
                            width: parent.width
                            secret: true
                            value: win.password
                            onEdited: win.password = value
                        }
                        LabeledField {
                            label: "Repeat password"
                            width: parent.width
                            secret: true
                            value: win.password2
                            error: win.password2.length > 0 && win.password !== win.password2
                                ? "The passwords do not match." : ""
                            onEdited: win.password2 = value
                        }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.topMargin: 260
                        width: 770
                        wrapMode: Text.WordWrap
                        text: win.userOk
                            ? "The user is added to the wheel group and can use sudo."
                            : "Choose a user name, a computer name and a password to continue."
                        color: win.dimInk
                        font.family: "Poppins"
                        font.pixelSize: 12
                        renderType: Text.NativeRendering
                    }
                }

                // ── 5: Summary ──────────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 5

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 760
                        height: 292
                        radius: 14
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: win.softLine
                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.topMargin: 16
                            anchors.leftMargin: 26
                            anchors.rightMargin: 26
                            SummaryLine { label: "Time zone"; value: win.tz }
                            SummaryLine { label: "Keyboard layout"; value: win.keymap + "  (" + win.selectedKeymap.name + ")" }
                            SummaryLine { label: "Region / language"; value: win.localeCode }
                            SummaryLine { label: "Disk"; value: win.diskLabel }
                            SummaryLine { label: "Firmware"; value: win.firmwareLabel }
                            SummaryLine { label: "User"; value: win.username }
                            SummaryLine { label: "Computer name"; value: win.hostname }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 316
                        text: "Everything on " + win.selectedDiskDev + " will be erased."
                        color: win.ink
                        font.family: "Poppins"
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 346
                        text: "The installer downloads the Arch packages. Keep the network connected."
                        color: win.dimInk
                        font.family: "Poppins"
                        font.pixelSize: 12
                        renderType: Text.NativeRendering
                    }
                }

                // ── 6: Installing ───────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        text: "Installing Orionix"
                        color: win.ink
                        font.family: "Poppins"
                        font.pixelSize: 22
                        font.weight: Font.SemiBold
                        renderType: Text.NativeRendering
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 48
                        width: parent.width - 120
                        horizontalAlignment: Text.AlignHCenter
                        text: win.currentTask
                        color: win.dimInk
                        font.family: "Poppins"
                        font.pixelSize: 13
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Rectangle {
                        id: progressTrack
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 84
                        height: 4
                        radius: 2
                        color: Qt.rgba(1, 1, 1, 0.12)
                        clip: true
                        Rectangle {
                            id: progressBar
                            width: parent.width * 0.28
                            height: parent.height
                            radius: 2
                            color: win.ink
                            x: -width
                            SequentialAnimation on x {
                                running: win.step === 6
                                loops: Animation.Infinite
                                NumberAnimation {
                                    from: -progressBar.width
                                    to: progressTrack.width
                                    duration: 1500
                                    easing.type: Easing.InOutCubic
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 108
                        anchors.bottom: parent.bottom
                        radius: 12
                        color: Qt.rgba(0, 0, 0, 0.32)
                        border.width: 1
                        border.color: win.softLine
                        clip: true

                        Flickable {
                            id: logFlick
                            anchors.fill: parent
                            anchors.margins: 16
                            contentWidth: width
                            contentHeight: logText.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            Text {
                                id: logText
                                width: logFlick.width
                                text: win.installLog
                                color: win.dimInk
                                font.family: "JetBrains Mono"
                                font.pixelSize: 11
                                lineHeight: 1.25
                                wrapMode: Text.WrapAtAnyWidth
                                renderType: Text.NativeRendering
                            }
                            onContentHeightChanged: {
                                var maxY = Math.max(0, contentHeight - height)
                                contentY = maxY
                            }
                        }
                    }
                }

                // ── 7: Done ─────────────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 7

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 40
                        text: "Orionix is installed"
                        color: win.ink
                        font.family: "Poppins"
                        font.pixelSize: 28
                        font.weight: Font.SemiBold
                        renderType: Text.NativeRendering
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 92
                        text: "User " + win.installedUser + "  ·  Computer " + win.installedHost
                            + "  ·  Disk " + win.installedDisk
                        color: win.dimInk
                        font.family: "Poppins"
                        font.pixelSize: 13
                        renderType: Text.NativeRendering
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 128
                        text: "Remove the install medium, then restart the computer."
                        color: win.dimInk
                        font.family: "Poppins"
                        font.pixelSize: 13
                        renderType: Text.NativeRendering
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 190
                        spacing: 12
                        NavButton {
                            label: "Reboot"
                            primary: true
                            onClicked: win.rebootNow()
                        }
                        NavButton {
                            label: "Power off"
                            onClicked: win.poweroffNow()
                        }
                    }
                }

                // ── 8: Error ────────────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: win.step === 8

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 20
                        text: "Install failed"
                        color: win.ink
                        font.family: "Poppins"
                        font.pixelSize: 24
                        font.weight: Font.SemiBold
                        renderType: Text.NativeRendering
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 62
                        text: win.failText
                        color: win.dimInk
                        font.family: "Poppins"
                        font.pixelSize: 13
                        renderType: Text.NativeRendering
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 100
                        height: 290
                        radius: 12
                        color: Qt.rgba(0, 0, 0, 0.32)
                        border.width: 1
                        border.color: win.softLine
                        clip: true
                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 16
                            contentWidth: width
                            contentHeight: errText.height
                            clip: true
                            Text {
                                id: errText
                                width: parent.width
                                text: win.installLog
                                color: win.dimInk
                                font.family: "JetBrains Mono"
                                font.pixelSize: 11
                                wrapMode: Text.WrapAtAnyWidth
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        spacing: 12
                        NavButton {
                            label: "Back to summary"
                            onClicked: {
                                win.step = 5
                            }
                        }
                    }
                }
            }
        }
    }

    // Confirmation before the disk is erased.
    Rectangle {
        visible: win.confirmOpen
        anchors.fill: parent
        z: 200
        color: Qt.rgba(0, 0, 0, 0.6)
        MouseArea {
            anchors.fill: parent
            onClicked: win.confirmOpen = false
        }
        Rectangle {
            anchors.centerIn: parent
            width: 470
            height: 220
            radius: 16
            color: "#151515"
            border.width: 1
            border.color: win.line
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 30
                text: "Erase disk and install?"
                color: win.ink
                font.family: "Poppins"
                font.pixelSize: 18
                font.weight: Font.SemiBold
                renderType: Text.NativeRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 70
                width: parent.width - 64
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "All data on " + win.selectedDiskDev + " will be erased. This cannot be undone."
                color: win.dimInk
                font.family: "Poppins"
                font.pixelSize: 13
                renderType: Text.NativeRendering
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                spacing: 12
                NavButton {
                    label: "Cancel"
                    onClicked: win.confirmOpen = false
                }
                NavButton {
                    label: "Erase and install"
                    primary: true
                    onClicked: win.startInstall()
                }
            }
        }
    }
}
