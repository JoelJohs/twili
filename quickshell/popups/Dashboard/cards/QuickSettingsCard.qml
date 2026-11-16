import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io
import "../../../"
import "../../../services"

// ============================================================
// Twili Shell - Bento QuickSettingsCard (Right Column)
// 1:1 replica of Brain_Shell QuickSettings bento grid:
// - Brightness slider (0-100%) with Nerd Font icons
// - 2-column reactive tile grid:
//   1. Airplane Mode
//   2. Hotspot
//   3. Night Light
//   4. Caffeine
//   5. Focus Mode
//   6. Do Not Disturb
//   7. Recording (wf-recorder toggle)
//   8. Filter (GLSL screen shaders picker popup)
//   9. Picker HEX (hyprpicker -a)
//   10. Cheat Sheet (keybinds modal launcher)
//   11. Screen Capture (grim screenshot)
//   12. Battery Care (80% Asus Vivobook limit)
//   13. Wi-Fi
//   14. Bluetooth
// ============================================================

Rectangle {
    id: root

    radius: Theme.cornerRadius
    color: Theme.cardBackground
    border.color: Theme.cardBorder
    border.width: 1
    clip: true

    property bool active: false

    // ─────────────────────────────────────────────────────────
    //  Wi-Fi
    // ─────────────────────────────────────────────────────────
    property bool   wifiOn:   false
    property string wifiSSID: ""

    Process {
        id: wifiRadioRead
        command: ["bash", "-c", "nmcli radio wifi 2>/dev/null"]
        running: false
        stdout: SplitParser {
            onRead: function(l) {
                root.wifiOn = l.trim() === "enabled"
                ShellState.wifiOn = root.wifiOn && !root.hotspotOn
            }
        }
    }

    Process {
        id: wifiSSIDRead
        command: ["bash", "-c", "nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | grep '^yes:' | head -1 | cut -d: -f2"]
        running: false
        stdout: SplitParser {
            onRead: function(l) { root.wifiSSID = l.trim() }
        }
    }

    Process {
        id: wifiToggleProc
        command: []
        running: false
        onRunningChanged: if (!running) root._wifiPoll()
    }

    function _wifiPoll() {
        wifiRadioRead.running = false; wifiRadioRead.running = true
        wifiSSIDRead.running  = false; wifiSSIDRead.running  = true
    }

    function _wifiToggle() {
        if (root.hotspotOn || root.hotspotBusy) return
        root.wifiOn = !root.wifiOn
        ShellState.wifiOn = root.wifiOn
        wifiToggleProc.command = ["bash", "-c", "nmcli radio wifi " + (root.wifiOn ? "on" : "off")]
        wifiToggleProc.running = false
        wifiToggleProc.running = true
    }

    // ─────────────────────────────────────────────────────────
    //  Bluetooth
    // ─────────────────────────────────────────────────────────
    property bool   btOn:     false
    property string btDevice: ""

    Process {
        id: btPowerRead
        command: ["bash", "-c", "bluetoothctl show 2>/dev/null | grep '^\\s*Powered:' | awk '{print $2}'"]
        running: false
        stdout: SplitParser {
            onRead: function(l) { root.btOn = l.trim() === "yes" }
        }
    }

    Process {
        id: btDeviceRead
        command: ["bash", "-c", "bluetoothctl devices Connected 2>/dev/null | head -1 | cut -d' ' -f3-"]
        running: false
        stdout: SplitParser {
            onRead: function(l) { root.btDevice = l.trim() }
        }
    }

    Process {
        id: btToggleProc
        command: []
        running: false
        onRunningChanged: if (!running) {
            root._btPoll()
            ShellState.btPowered = root.btOn
            if (!root.btOn) ShellState.btConnected = false
        }
    }

    function _btPoll() {
        btPowerRead.running  = false; btPowerRead.running  = true
        btDeviceRead.running = false; btDeviceRead.running = true
    }

    function _btToggle() {
        var turningOn = !root.btOn
        root.btOn = turningOn
        ShellState.btPowered = turningOn
        if (!turningOn) ShellState.btConnected = false
        btToggleProc.command = ["bash", "-c", "bluetoothctl power " + (turningOn ? "on" : "off")]
        btToggleProc.running = false
        btToggleProc.running = true
    }

    // ─────────────────────────────────────────────────────────
    //  Night Light (hyprsunset)
    // ─────────────────────────────────────────────────────────
    property bool nightLightOn: false

    Process {
        id: nlCheck
        command: ["bash", "-c", "pgrep -x hyprsunset"]
        running: false
        stdout: SplitParser {
            onRead: function(l) { if (l.trim() !== "") root.nightLightOn = true }
        }
    }

    Process {
        id: nlProc
        command: ["hyprsunset", "-t", "5600"]
        running: false
    }

    Process {
        id: nlKill
        command: ["bash", "-c", "pkill hyprsunset"]
        running: false
    }

    function _nightLightToggle() {
        if (root.nightLightOn) {
            nlProc.running = false
            nlKill.running = false
            nlKill.running = true
            root.nightLightOn = false
        } else {
            nlProc.running = true
            root.nightLightOn = true
        }
    }

    // ─────────────────────────────────────────────────────────
    //  Caffeine (systemd-inhibit)
    // ─────────────────────────────────────────────────────────
    property bool caffeineOn: false

    Process {
        id: caffeineCheck
        command: ["bash", "-c", "pgrep -f 'systemd-inhibit.*Caffeine'"]
        running: false
        stdout: SplitParser {
            onRead: function(l) { if (l.trim() !== "") root.caffeineOn = true }
        }
    }

    Process {
        id: caffeineProc
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=Twili", "--why=Caffeine mode", "sleep", "infinity"]
        running: false
    }

    Process {
        id: caffeineKill
        command: ["bash", "-c", "pkill -f 'systemd-inhibit.*Caffeine'"]
        running: false
        onRunningChanged: if (!running) root.caffeineOn = false
    }

    function _caffeineToggle() {
        if (root.caffeineOn) {
            caffeineProc.running = false
            caffeineKill.running = false
            caffeineKill.running = true
        } else {
            caffeineProc.running = true
            root.caffeineOn = true
        }
    }

    // ─────────────────────────────────────────────────────────
    //  Hotspot
    // ─────────────────────────────────────────────────────────
    property bool   hotspotOn:   false
    property bool   hotspotBusy: false
    property string hotspotLabel: ""

    Process {
        id: hsActiveCheckProc
        command: ["bash", "-c", "nmcli -t -f NAME,STATE,DEVICE con show --active 2>/dev/null | awk -F: '$1~/[Hh]otspot/{found=1} END{print found+0}'"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.hotspotOn = parseInt(text.trim()) > 0
                ShellState.hotspot = root.hotspotOn
                root.hotspotLabel = root.hotspotOn ? "Active" : ""
                if (root.hotspotOn) ShellState.wifiOn = false
            }
        }
    }

    function _hotspotToggle() {
        if (root.hotspotBusy) return
        root.hotspotBusy = true
        if (root.hotspotOn) {
            Quickshell.execDetached(["bash", "-c", "nmcli con down Hotspot 2>/dev/null || nmcli con down BrainShellHotspot 2>/dev/null"])
            root.hotspotOn = false
            root.hotspotBusy = false
            root.hotspotLabel = ""
            ShellState.hotspot = false
            _wifiPoll()
        } else {
            Quickshell.execDetached(["bash", "-c", "nmcli device wifi hotspot 2>/dev/null"])
            root.hotspotOn = true
            root.hotspotBusy = false
            root.hotspotLabel = "Active"
            ShellState.hotspot = true
        }
    }

    // ─────────────────────────────────────────────────────────
    //  Airplane Mode (rfkill)
    // ─────────────────────────────────────────────────────────
    property bool airplaneOn: false

    Process {
        id: airplaneCheck
        command: ["bash", "-c", "notBlocked=$(rfkill list all 2>/dev/null | grep -c 'Soft blocked: no'); total=$(rfkill list all 2>/dev/null | grep -c 'Soft blocked:'); [ \"$total\" -gt 0 ] && [ \"$notBlocked\" -eq 0 ] && echo yes || echo no"]
        running: false
        stdout: SplitParser {
            onRead: function(l) { root.airplaneOn = l.trim() === "yes" }
        }
    }

    function _airplaneToggle() {
        if (root.airplaneOn) {
            Quickshell.execDetached(["bash", "-c", "rfkill unblock all"])
            root.airplaneOn = false
        } else {
            Quickshell.execDetached(["bash", "-c", "rfkill block all"])
            root.airplaneOn = true
        }
    }

    // ─────────────────────────────────────────────────────────
    //  Focus Mode & Do Not Disturb
    // ─────────────────────────────────────────────────────────
    function _focusToggle() {
        ConfigService.toggleFocusMode()
    }

    function _dndToggle() {
        ShellState.dnd = !ShellState.dnd
    }

    // ─────────────────────────────────────────────────────────
    //  Screen Recording (delegated to CaptureService)
    // ─────────────────────────────────────────────────────────
    readonly property bool isRecording: CaptureService.isRecording

    function _toggleRecording() {
        if (CaptureService.isRecording) {
            CaptureService.stopRecording();
        } else {
            root._screenshot();
        }
    }

    // ─────────────────────────────────────────────────────────
    //  Screen Shaders Filter (Hyprland GLSL)
    // ─────────────────────────────────────────────────────────
    property string currentFilter: ""
    property var    filterList:    ["Chroma", "Grayscale", "HDR", "HighContrast", "invert-colors", "Sepia"]
    property bool   filterPickerOpen: false

    Process {
        id: filterCheckProc
        command: ["bash", "-c", "hyprctl getoption decoration:screen_shader -j 2>/dev/null | python3 -c \"import sys,json,os; d=json.load(sys.stdin); s=d.get('str','').strip(); print('' if s in ('','[[EMPTY]]') else os.path.splitext(os.path.basename(s))[0])\" 2>/dev/null"]
        running: false
        stdout: SplitParser {
            onRead: function(l) {
                root.currentFilter = l.trim();
            }
        }
    }

    Process {
        id: filterApplyProc
        command: []
        running: false
        onRunningChanged: if (!running) {
            filterCheckProc.running = false;
            filterCheckProc.running = true;
        }
    }

    function _filterApply(name) {
        var turningOff = (name === "" || name === root.currentFilter);
        var nextName = turningOff ? "" : name;
        root.currentFilter = nextName;
        ConfigService.applyScreenShader(nextName, ConfigService.shaderIntensity);
        root.filterPickerOpen = false;
    }

    function _filterOpen() {
        root.filterPickerOpen = !root.filterPickerOpen;
        if (root.filterPickerOpen) {
            filterCheckProc.running = false;
            filterCheckProc.running = true;
        }
    }

    IpcHandler {
        target: "home_filters"
        function toggleFilter(): void {
            root._filterOpen();
        }
    }

    // ─────────────────────────────────────────────────────────
    //  Color Picker & Cheat Sheet
    // ─────────────────────────────────────────────────────────
    function _colorPick() {
        Quickshell.execDetached(["bash", "-c", "if command -v hyprpicker >/dev/null 2>&1; then hyprpicker -a -n; else notify-send -a 'Twili' 'Color Picker' 'hyprpicker no encontrado'; fi"]);
    }

    function _openCheatSheet() {
        Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "openKeybinds"]);
    }

    function _screenshot() {
        Popups.dashboardOpen = false;
        Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "close"]);
        Popups.captureOpen = true;
    }

    function _pollAll() {
        root._wifiPoll();
        root._btPoll();
        nlCheck.running = false; nlCheck.running = true;
        caffeineCheck.running = false; caffeineCheck.running = true;
        airplaneCheck.running = false; airplaneCheck.running = true;
        hsActiveCheckProc.running = false; hsActiveCheckProc.running = true;
        filterCheckProc.running = false; filterCheckProc.running = true;
    }

    onActiveChanged: {
        if (root.active) {
            root._pollAll();
        }
    }

    // Periodic state polling (hibernates when Dashboard/Home is inactive)
    Timer {
        interval: 3000
        running: root.active
        repeat: true
        onTriggered: root._pollAll()
    }

    // ─────────────────────────────────────────────────────────
    //  UI Layout
    // ─────────────────────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        // ── 1. Brightness Slider ──────────────────────────────
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 46

            RowLayout {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right

                Text {
                    text: "BRIGHTNESS"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.textMuted
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: BrightnessService.brightnessPercent + "%"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.accent
                }
            }

            RowLayout {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 8

                Text {
                    text: "󰃞"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 13
                    color: Theme.textMuted
                }

                Rectangle {
                    id: btrack
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 2.5
                    color: Qt.rgba(1, 1, 1, 0.12)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(parent.radius * 2, parent.width * (BrightnessService.brightnessPercent / 100.0))
                        radius: parent.radius
                        color: Theme.accent
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        color: "#ffffff"
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(btrack.width - width, (BrightnessService.brightnessPercent / 100.0) * (btrack.width - width)))
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function updateBright(mx) {
                            var pct = Math.max(5, Math.min(100, Math.round((mx / btrack.width) * 100)))
                            BrightnessService.setBrightness(pct)
                        }
                        onPressed: mouse => updateBright(mouse.x)
                        onPositionChanged: mouse => { if (pressed) updateBright(mouse.x) }
                    }
                }

                Text {
                    text: "󰃠"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 13
                    color: Theme.accent
                }
            }
        }

        // ── 2. Subtle Divider ─────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Qt.rgba(Theme.cardBorder.r, Theme.cardBorder.g, Theme.cardBorder.b, 0.35)
        }

        // ── 3. Quick Settings Header ──────────────────────────
        Text {
            text: "QUICK SETTINGS"
            font.family: Theme.fontDisplay
            font.pixelSize: 9
            font.bold: true
            color: Theme.textMuted
        }

        // ── 4. 2-Column Bento Grid of Quick Tiles ─────────────
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: flick
                anchors.fill: parent
                contentWidth: width
                contentHeight: tileGrid.implicitHeight + 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                component TglBtn: Rectangle {
                    id: btn
                    required property bool   on
                    required property string icon
                    required property string label
                    property string sublabel: ""
                    signal toggled()

                    radius: 10
                    color: on
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : (bH.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                    border.color: on
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                        : Qt.rgba(1, 1, 1, 0.10)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    // Indicator dot at top-right
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 7
                        width: 6
                        height: 6
                        radius: 3
                        color: btn.on ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 8
                        spacing: 2

                        Text {
                            text: btn.icon
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 16
                            color: btn.on ? Theme.accent : Theme.textMuted
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        Text {
                            text: btn.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.bold: true
                            color: btn.on ? Theme.textPrimary : Theme.textSecondary
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        Text {
                            visible: btn.sublabel !== ""
                            text: btn.sublabel
                            font.pixelSize: 8
                            font.family: Theme.fontMono
                            color: Theme.accent
                            width: btn.width - 16
                            elide: Text.ElideRight
                        }
                    }

                    HoverHandler { id: bH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: btn.toggled()
                    }
                }

                Grid {
                    id: tileGrid
                    width: flick.width
                    columns: 2
                    spacing: 6

                    readonly property real btnW: (width - spacing) / 2
                    readonly property real btnH: btnW * 0.80

                    // 1. Wi-Fi
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.wifiOn && !root.hotspotOn
                        icon: (root.wifiOn && !root.hotspotOn) ? "󰤨" : "󰤭"
                        label: "Wi-Fi"
                        sublabel: (root.wifiOn && !root.hotspotOn) && root.wifiSSID !== "" ? root.wifiSSID : (root.hotspotOn ? "Hotspot" : "")
                        onToggled: root._wifiToggle()
                    }

                    // 2. Bluetooth
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.btOn
                        icon: root.btOn ? "󰂱" : "󰂲"
                        label: "Bluetooth"
                        sublabel: root.btOn && root.btDevice !== "" ? root.btDevice : ""
                        onToggled: root._btToggle()
                    }

                    // 3. Airplane Mode
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.airplaneOn
                        icon: "󰀝"
                        label: "Airplane Mode"
                        onToggled: root._airplaneToggle()
                    }

                    // 4. Hotspot
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.hotspotOn || root.hotspotBusy
                        icon: "󰀃"
                        label: "Hotspot"
                        sublabel: root.hotspotLabel
                        onToggled: root._hotspotToggle()
                    }

                    // 3. Night Light
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.nightLightOn
                        icon: "󰖐"
                        label: "Night Light"
                        onToggled: root._nightLightToggle()
                    }

                    // 4. Caffeine
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.caffeineOn
                        icon: "󰅶"
                        label: "Caffeine"
                        onToggled: root._caffeineToggle()
                    }

                    // 5. Focus Mode
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: ConfigService.focusModeActive
                        icon: ConfigService.focusModeActive ? "󱃕" : "󰍻"
                        label: "Focus Mode"
                        onToggled: root._focusToggle()
                    }

                    // 6. Do Not Disturb
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: ShellState.dnd
                        icon: ShellState.dnd ? "󰂛" : "󰂚"
                        label: "Do Not Disturb"
                        onToggled: root._dndToggle()
                    }

                    // 7. Screen Recording (wf-recorder)
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.isRecording
                        icon: root.isRecording ? "󰙧" : "󰻂"
                        label: root.isRecording ? "Recording" : "Screen Rec"
                        sublabel: root.isRecording ? "Active" : ""
                        onToggled: root._toggleRecording()
                    }

                    // 8. GLSL Screen Filter
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: root.currentFilter !== ""
                        icon: "󱡓"
                        label: "Filter"
                        sublabel: root.currentFilter !== "" ? root.currentFilter : ""
                        onToggled: root._filterOpen()
                    }

                    // 9. Color Picker HEX (hyprpicker)
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: false
                        icon: "󰈊"
                        label: "Picker HEX"
                        sublabel: "hyprpicker"
                        onToggled: root._colorPick()
                    }

                    // 10. Theme Mode (Dark / Light toggle)
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: Theme.isDark
                        icon: Theme.isDark ? "󰔎" : "󰖨"
                        label: "Theme Mode"
                        sublabel: Theme.isDark ? "Dark Scheme" : "Light Scheme"
                        onToggled: {
                            var nextMode = Theme.isDark ? "light" : "dark";
                            Quickshell.execDetached(["twili", "theme", "mode", nextMode]);
                        }
                    }

                    // 11. Keybinds Cheat Sheet launcher
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: false
                        icon: "󰌌"
                        label: "Cheat Sheet"
                        sublabel: "Keybinds"
                        onToggled: root._openCheatSheet()
                    }

                    // 12. Screen Capture (CaptureModal)
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: Popups.captureOpen
                        icon: "󰹑"
                        label: I18n.lang === "es" ? "Captura" : "Capture"
                        sublabel: "OCR · Rec"
                        onToggled: root._screenshot()
                    }

                    // 13. Multi-Monitor Projection (DisplayModal)
                    TglBtn {
                        width: tileGrid.btnW
                        height: tileGrid.btnH
                        on: ConfigService.displayTopology !== "internal"
                        icon: "󰍹"
                        label: I18n.lang === "es" ? "Pantallas" : "Display"
                        sublabel: {
                            var m = ConfigService.displayTopology;
                            if (m === "mirror") return I18n.lang === "es" ? "Espejo" : "Mirror";
                            if (m === "extend") return I18n.lang === "es" ? "Extender" : "Extend";
                            if (m === "external") return I18n.lang === "es" ? "Externa" : "External";
                            return I18n.lang === "es" ? "Solo PC" : "PC only";
                        }
                        onToggled: {
                            Popups.dashboardOpen = false;
                            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "close"]);
                            Popups.displayOpen = true;
                        }
                    }


                }
            }
        }
    }

    // ── 5. Filter Picker Popup (Floating overlay over tileGrid) ──────
    Rectangle {
        id: filterPicker
        visible: root.filterPickerOpen
        z: 30

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 10
        width: 170
        height: Math.min(270, filterCol.implicitHeight + 16)
        radius: Theme.cornerRadius
        color: Qt.rgba(Theme.cardBackground.r, Theme.cardBackground.g, Theme.cardBackground.b, 0.98)
        border.color: Theme.cardBorder
        border.width: 1
        clip: true

        opacity: root.filterPickerOpen ? 1.0 : 0.0
        scale: root.filterPickerOpen ? 1.0 : 0.95
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        transformOrigin: Item.BottomRight

        Keys.onEscapePressed: function(event) {
            root.filterPickerOpen = false
            event.accepted = true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {} // Swallow clicks inside
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 8
            contentWidth: width
            contentHeight: filterCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: filterCol
                width: parent.width
                spacing: 3

                // Header
                RowLayout {
                    width: parent.width
                    Text {
                        text: "SCREEN SHADER"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.accent
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "✕"
                        font.pixelSize: 10
                        color: Theme.textMuted
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.filterPickerOpen = false
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.08)
                }

                // "Off" row
                Rectangle {
                    width: parent.width
                    height: 26
                    radius: 5
                    property bool isActive: root.currentFilter === ""
                    color: isActive
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : (offHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: parent.parent.isActive ? "●" : "○"
                            font.pixelSize: 9
                            color: parent.parent.isActive ? Theme.accent : Theme.textMuted
                        }

                        Text {
                            text: "Off"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: parent.parent.isActive
                            color: parent.parent.isActive ? Theme.accent : Theme.textPrimary
                            Layout.fillWidth: true
                        }
                    }

                    HoverHandler { id: offHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root._filterApply("")
                    }
                }

                // Shader options
                Repeater {
                    model: root.filterList

                    delegate: Rectangle {
                        required property string modelData
                        property bool isActive: root.currentFilter === modelData

                        width: filterCol.width
                        height: 26
                        radius: 5
                        color: isActive
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            : (itemHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: parent.parent.isActive ? "●" : "○"
                                font.pixelSize: 9
                                color: parent.parent.isActive ? Theme.accent : Theme.textMuted
                            }

                            Text {
                                text: parent.parent.modelData
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: parent.parent.isActive
                                color: parent.parent.isActive ? Theme.accent : Theme.textPrimary
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root._filterApply(parent.modelData)
                        }
                    }
                }

                // Intensity Slider (when a shader is active)
                ColumnLayout {
                    visible: root.currentFilter !== ""
                    width: filterCol.width
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Intensidad"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 10
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: Math.round(ConfigService.shaderIntensity * 100) + "%"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.accent
                        }
                    }

                    Rectangle {
                        id: qsShaderTrack
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6
                        radius: 3
                        color: Theme.surfaceLow

                        Rectangle {
                            width: Math.max(6, parent.width * ((ConfigService.shaderIntensity - 0.1) / 0.9))
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            function updateVal(mx) {
                                var pct = Math.max(0.0, Math.min(1.0, mx / qsShaderTrack.width));
                                ConfigService.applyScreenShader(root.currentFilter, 0.1 + pct * 0.9);
                            }
                            onPressed: function(e) { updateVal(e.x); }
                            onPositionChanged: function(e) { if (pressed) updateVal(e.x); }
                        }
                    }
                }
            }
        }
    }
}
