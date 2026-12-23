import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io
import Quickshell.Bluetooth
import "../../../"
import "../../../services"

// ============================================================
// Twili Shell - Bento QuickSettingsCard (Reused in HomeView & Bar Notch)
// Event-driven quick controls: zero polling timers.
// - Volume (in notch) & Brightness sliders (suppress OSD on drag)
// - Grouped tiles: Conexión, Pantalla, Concentración + "Más" drawer
// - Split zones on Wi-Fi, Bluetooth, Hotspot (icon toggles, body opens tab)
// ============================================================

Rectangle {
    id: root

    property bool active: false
    property bool embeddedInNotch: false
    property bool showMore: false

    radius: embeddedInNotch ? 0 : Theme.cornerRadius
    color: embeddedInNotch ? "transparent" : Theme.cardBackground
    border.color: embeddedInNotch ? "transparent" : Theme.cardBorder
    border.width: embeddedInNotch ? 0 : 1
    clip: true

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
                ShellState.wifiOn = root.wifiOn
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
    //  Bluetooth (Reactive via Quickshell.Bluetooth, zero forks)
    // ─────────────────────────────────────────────────────────
    readonly property var _btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: _btAdapter ? _btAdapter.enabled : false
    readonly property string btDevice: {
        if (!btOn || !Bluetooth.devices) return "";
        var vals = Bluetooth.devices.values;
        for (var i = 0; i < vals.length; i++) {
            var d = vals[i];
            if (d && d.connected) return d.name || d.deviceName || "";
        }
        return "";
    }

    onBtOnChanged: {
        ShellState.btPowered = root.btOn;
        if (!root.btOn) ShellState.btConnected = false;
    }

    onBtDeviceChanged: {
        ShellState.btConnected = root.btDevice !== "";
    }

    function _btToggle() {
        if (!root._btAdapter) return;
        var next = !root._btAdapter.enabled;
        root._btAdapter.enabled = next;
        ShellState.btPowered = next;
        if (!next) ShellState.btConnected = false;
    }

    // ─────────────────────────────────────────────────────────
    //  Night Light (delegated to ConfigService)
    // ─────────────────────────────────────────────────────────
    function _nightLightToggle() {
        ConfigService.nightLightEnabled = !ConfigService.nightLightEnabled;
        ConfigService.applyNightLight();
    }

    // ─────────────────────────────────────────────────────────
    //  Caffeine (systemd-inhibit, detached so it survives Loader unload)
    // ─────────────────────────────────────────────────────────
    property bool caffeineOn: false

    Process {
        id: caffeineCheck
        command: ["pgrep", "-f", "systemd-inhibit.*Caffeine"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.caffeineOn = text.trim() !== ""
        }
    }

    Process {
        id: caffeineKill
        command: ["pkill", "-f", "systemd-inhibit.*Caffeine"]
        running: false
        onRunningChanged: if (!running) root.caffeineOn = false
    }

    function _caffeineToggle() {
        if (root.caffeineOn) {
            caffeineKill.running = false;
            caffeineKill.running = true;
        } else {
            Quickshell.execDetached([
                "systemd-inhibit", "--what=idle:sleep",
                "--who=Twili", "--why=Caffeine mode", "sleep", "infinity"
            ]);
            root.caffeineOn = true;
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
        command: ["bash", Quickshell.shellPath("scripts/hotspot.sh"), "status"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.hotspotOn = text.trim().startsWith("active")
                ShellState.hotspot = root.hotspotOn
                root.hotspotLabel = root.hotspotOn ? I18n.t("active") : ""
            }
        }
    }

    function _hotspotToggle() {
        if (root.hotspotBusy) return
        root.hotspotBusy = true
        if (root.hotspotOn) {
            Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/hotspot.sh"), "stop"])
            root.hotspotOn = false
            root.hotspotBusy = false
            root.hotspotLabel = ""
            ShellState.hotspot = false
        } else {
            Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/hotspot.sh"), "start"])
            root.hotspotOn = true
            root.hotspotBusy = false
            root.hotspotLabel = I18n.t("active")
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

    Loader {
        active: !root.embeddedInNotch
        sourceComponent: Component {
            IpcHandler {
                target: "home_filters"
                function toggleFilter(): void {
                    root._filterOpen();
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────
    //  Color Picker & Cheat Sheet
    // ─────────────────────────────────────────────────────────
    function _colorPick() {
        Quickshell.execDetached(["bash", "-c", "if command -v hyprpicker >/dev/null 2>&1; then hyprpicker -a -n; else notify-send -a 'Twili' 'Color Picker' 'hyprpicker no encontrado'; fi"]);
    }

    function _openCheatSheet() {
        Popups.openDashboard("keybinds", true);
    }

    function _screenshot() {
        Popups.open("capture");
    }

    function _openDetailTab(tabName) {
        Popups.openControlCenter(tabName, Popups.activeScreen);
    }

    // Event-driven NetworkManager watcher (zero polling)
    Process {
        id: nmMonitorProc
        running: root.active
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: function() { nmDebounce.restart(); }
        }
    }

    Timer {
        id: nmDebounce
        interval: 400
        repeat: false
        onTriggered: {
            root._wifiPoll();
            hsActiveCheckProc.running = false;
            hsActiveCheckProc.running = true;
        }
    }

    // One-shot refresh on panel open for states without a native system event
    // (systemd-inhibit caffeine, rfkill, hotspot, screen_shader)
    function _refreshOnOpen() {
        root._wifiPoll();
        caffeineCheck.running = false; caffeineCheck.running = true;
        airplaneCheck.running = false; airplaneCheck.running = true;
        hsActiveCheckProc.running = false; hsActiveCheckProc.running = true;
        filterCheckProc.running = false; filterCheckProc.running = true;
    }

    onActiveChanged: {
        if (root.active) {
            root._refreshOnOpen();
        }
    }

    // ─────────────────────────────────────────────────────────
    //  UI Layout
    // ─────────────────────────────────────────────────────────
    implicitHeight: mainCol.implicitHeight + (root.embeddedInNotch ? 4 : 20)

    ColumnLayout {
        id: mainCol
        anchors.fill: parent
        anchors.margins: root.embeddedInNotch ? 2 : 10
        spacing: root.embeddedInNotch ? 10 : 6

        // ── 0. Header (matches WifiTab.qml when embedded in notch) ──
        Item {
            visible: root.embeddedInNotch
            Layout.fillWidth: true
            Layout.preferredHeight: 40

            Column {
                anchors {
                    left: parent.left
                    leftMargin: 2
                    verticalCenter: parent.verticalCenter
                }
                spacing: 2

                Text {
                    text: I18n.t("quick_tab")
                    font.pixelSize: 16
                    font.weight: Font.Bold
                    color: Theme.text
                }

                Text {
                    text: {
                        var net = (root.wifiOn && root.wifiSSID !== "")
                            ? root.wifiSSID
                            : (I18n.lang === "es" ? "Sin conexión" : "Disconnected");
                        return BatteryService.hasBattery
                            ? (net + " · " + BatteryService.batteryPercent + " %")
                            : net;
                    }
                    font.pixelSize: 11
                    color: (root.wifiOn && root.wifiSSID !== "") ? Theme.active : Qt.rgba(1, 1, 1, 0.45)
                }
            }

            Rectangle {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                width: 32
                height: 32
                radius: 8
                color: cfgH.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.15) : Qt.rgba(1, 1, 1, 0.05)
                border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30)
                border.width: 1
                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text: "󰒓"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.active
                }

                HoverHandler { id: cfgH; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Popups.toggle("settings")
                }
            }
        }

        // ── 1. Sliders Card (Volume + Brightness in notch, Brightness in Dashboard) ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.embeddedInNotch ? 76 : 44
            radius: Theme.cornerRadius
            color: root.embeddedInNotch ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
            border.color: root.embeddedInNotch ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
            border.width: root.embeddedInNotch ? 1 : 0

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: root.embeddedInNotch ? 14 : 0
                anchors.rightMargin: root.embeddedInNotch ? 14 : 0
                anchors.topMargin: root.embeddedInNotch ? 10 : 0
                anchors.bottomMargin: root.embeddedInNotch ? 10 : 0
                spacing: 8

                // Volume row (notch only)
                RowLayout {
                    visible: root.embeddedInNotch
                    Layout.fillWidth: true
                    spacing: 10
                    Accessible.role: Accessible.Slider
                    Accessible.name: I18n.t("master_volume")

                    Text {
                        text: AudioService.muted || AudioService.volume === 0 ? "󰝟" : (AudioService.volume < 0.5 ? "󰖀" : "󰕾")
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 15
                        color: AudioService.muted ? Theme.textSecondary : (AudioService.volume > 1.0 ? Theme.error : Theme.accent)

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AudioService.toggleMute()
                        }
                    }

                    Rectangle {
                        id: vtrack
                        Layout.fillWidth: true
                        implicitHeight: 6
                        radius: 3
                        color: Qt.rgba(1, 1, 1, 0.12)

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.max(parent.radius * 2, parent.width * Math.min(1.0, AudioService.volume))
                            radius: parent.radius
                            color: AudioService.muted ? Theme.textSecondary : (AudioService.volume > 1.0 ? Theme.error : Theme.accent)
                        }

                        Rectangle {
                            width: 14
                            height: 14
                            radius: 7
                            color: "#ffffff"
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(vtrack.width - width, Math.min(1.0, AudioService.volume) * (vtrack.width - width)))
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            function updateVol(mx) {
                                var ratio = Math.max(0.0, Math.min(1.0, mx / vtrack.width));
                                AudioService.setVolume(ratio);
                            }
                            onPressed: mouse => updateVol(mouse.x)
                            onPositionChanged: mouse => { if (pressed) updateVol(mouse.x) }
                        }
                    }

                    Text {
                        readonly property int volPct: Math.round(AudioService.volume * 100)
                        text: AudioService.muted ? I18n.t("osd_muted") : (volPct + " %")
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        Layout.minimumWidth: 44
                        horizontalAlignment: Text.AlignRight
                        color: AudioService.muted ? Theme.textSecondary : (volPct > 100 ? Theme.error : Theme.textPrimary)
                    }
                }

                // Brightness row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.embeddedInNotch ? 10 : 8
                    Accessible.role: Accessible.Slider
                    Accessible.name: I18n.t("brightness")

                    Text {
                        text: root.embeddedInNotch ? "󰃠" : "󰃞"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: root.embeddedInNotch ? 15 : 13
                        color: root.embeddedInNotch ? Theme.accent : Theme.textMuted
                    }

                    Rectangle {
                        id: btrack
                        Layout.fillWidth: true
                        implicitHeight: root.embeddedInNotch ? 6 : 5
                        radius: implicitHeight / 2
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
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            function updateBright(mx) {
                                var pct = Math.max(5, Math.min(100, Math.round((mx / btrack.width) * 100)));
                                BrightnessService.setBrightness(pct);
                            }
                            onPressed: mouse => updateBright(mouse.x)
                            onPositionChanged: mouse => { if (pressed) updateBright(mouse.x) }
                        }
                    }

                    Text {
                        visible: !root.embeddedInNotch
                        text: "󰃠"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 13
                        color: Theme.accent
                    }

                    Text {
                        visible: root.embeddedInNotch
                        text: BrightnessService.brightnessPercent + " %"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        Layout.minimumWidth: 44
                        horizontalAlignment: Text.AlignRight
                        color: Theme.textPrimary
                    }
                }
            }
        }

        // ── 2. Controls Header + Borderless "Más" Toggle ──────
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 28

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.lang === "es" ? "CONTROLES" : "CONTROLS"
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1.0
                color: Qt.rgba(1, 1, 1, 0.40)
            }

            Item {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: moreRow.implicitWidth + 8
                height: Math.max(28, moreRow.implicitHeight)

                Row {
                    id: moreRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: root.showMore
                            ? (I18n.lang === "es" ? "Menos" : "Less")
                            : (I18n.lang === "es" ? "Más" : "More")
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: moreHover.hovered ? Theme.active : Theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: root.showMore ? "▴" : "▾"
                        font.pixelSize: 11
                        color: moreHover.hovered ? Theme.active : Theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                HoverHandler { id: moreHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showMore = !root.showMore
                }
            }
        }

        // ── 3. Vertical Tiles Grid (4 cols in notch, 2 cols in Dashboard) ──
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: !root.embeddedInNotch || root.showMore
            Layout.preferredHeight: root.embeddedInNotch
                ? (root.showMore ? 196 : 150)
                : -1

            Flickable {
                id: flick
                anchors.fill: parent
                contentWidth: width
                contentHeight: tileGrid.implicitHeight + 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                component TglBtn: Rectangle {
                    id: btn
                    required property bool   on
                    required property string icon
                    required property string label
                    property string sublabel: ""
                    property bool isAction: false
                    property bool splitMode: false
                    signal toggled()
                    signal detailRequested()

                    radius: 10
                    clip: true
                    color: (!isAction && on)
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : Qt.rgba(1, 1, 1, 0.04)
                    border.color: (!isAction && on)
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                        : Qt.rgba(1, 1, 1, 0.10)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    // Upper hover highlight (full tile when not splitMode, upper zone when splitMode)
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: btn.splitMode ? detailZone.top : parent.bottom
                        color: topHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        Behavior on color { ColorAnimation { duration: 100 } }

                        HoverHandler { id: topHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: btn.toggled()
                        }
                    }

                    // Indicator dot at top-right (hidden for pure actions)
                    Rectangle {
                        visible: !btn.isAction
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 7
                        width: 6
                        height: 6
                        radius: 3
                        color: btn.on ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    // Icon above the bottom strip
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.bottom: detailZone.top
                        anchors.bottomMargin: 2
                        text: btn.icon
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 16
                        color: (!btn.isAction && btn.on) ? Theme.accent : Theme.textMuted
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    // Bottom strip: in splitMode (>= 28px), clicking opens detail tab & highlights only this strip
                    Rectangle {
                        id: detailZone
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: btn.splitMode ? Math.max(28, labelCol.implicitHeight + 10) : (labelCol.implicitHeight + 10)
                        color: (btn.splitMode && bottomHover.hovered) ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Column {
                            id: labelCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 1

                            Text {
                                text: btn.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: (!btn.isAction && btn.on) ? Theme.textPrimary : Theme.textSecondary
                                width: parent.width
                                elide: Text.ElideRight
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }

                            Text {
                                visible: btn.sublabel !== ""
                                text: btn.sublabel
                                font.pixelSize: 8
                                font.family: Theme.fontMono
                                color: (!btn.isAction && btn.on) ? Theme.accent : Theme.textMuted
                                width: parent.width
                                elide: Text.ElideRight
                            }
                        }

                        HoverHandler {
                            id: bottomHover
                            enabled: btn.splitMode
                            cursorShape: Qt.PointingHandCursor
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: btn.splitMode
                            cursorShape: Qt.PointingHandCursor
                            onClicked: btn.detailRequested()
                        }
                    }
                }

                Grid {
                    id: tileGrid
                    width: flick.width
                    columns: root.embeddedInNotch ? 4 : 2
                    spacing: 6

                    readonly property real btnW: (width - spacing * (columns - 1)) / columns
                    readonly property real btnH: root.embeddedInNotch ? 72 : (btnW * 0.80)

                    // Row 1: Wi-Fi, Bluetooth, Hotspot, No molestar
                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        splitMode: true
                        on: root.wifiOn
                        icon: root.wifiOn ? "󰤨" : "󰤭"
                        label: "Wi-Fi"
                        sublabel: !root.embeddedInNotch && root.wifiOn && root.wifiSSID !== "" ? root.wifiSSID : ""
                        onToggled: root._wifiToggle()
                        onDetailRequested: root._openDetailTab("wifi")
                    }

                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        splitMode: true
                        on: root.btOn
                        icon: root.btOn ? "󰂱" : "󰂲"
                        label: "Bluetooth"
                        sublabel: !root.embeddedInNotch && root.btOn && root.btDevice !== "" ? root.btDevice : ""
                        onToggled: root._btToggle()
                        onDetailRequested: root._openDetailTab("bluetooth")
                    }

                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        splitMode: true
                        on: root.hotspotOn || root.hotspotBusy
                        icon: "󰀃"
                        label: "Hotspot"
                        sublabel: !root.embeddedInNotch ? root.hotspotLabel : ""
                        onToggled: root._hotspotToggle()
                        onDetailRequested: root._openDetailTab("hotspot")
                    }

                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: ShellState.dnd
                        icon: ShellState.dnd ? "󰂛" : "󰂚"
                        label: I18n.lang === "es" ? "No molest." : "DND"
                        onToggled: root._dndToggle()
                    }

                    // Row 2: Luz noct., Oscuro/Claro, Pantallas, Enfoque
                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: ConfigService.nightLightEnabled
                        icon: "󰖐"
                        label: I18n.lang === "es" ? "Luz noct." : "Night Light"
                        onToggled: root._nightLightToggle()
                    }

                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: Theme.isDark
                        icon: Theme.isDark ? "󰔎" : "󰖨"
                        label: Theme.isDark
                            ? (I18n.lang === "es" ? "Oscuro" : "Dark")
                            : (I18n.lang === "es" ? "Claro" : "Light")
                        onToggled: ConfigService.setColorScheme(Theme.isDark ? "light" : "dark")
                    }

                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: ConfigService.displayTopology !== "internal"
                        icon: "󰍹"
                        label: I18n.lang === "es" ? "Pantallas" : "Display"
                        onToggled: Popups.open("display")
                    }

                    TglBtn {
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: ConfigService.focusModeActive
                        icon: ConfigService.focusModeActive ? "󱃕" : "󰍻"
                        label: I18n.lang === "es" ? "Enfoque" : "Focus"
                        onToggled: root._focusToggle()
                    }

                    // Extra tiles (revealed under "Más")
                    TglBtn {
                        visible: root.showMore
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: root.airplaneOn
                        icon: "󰀝"
                        label: I18n.lang === "es" ? "Avión" : "Airplane"
                        onToggled: root._airplaneToggle()
                    }

                    TglBtn {
                        visible: root.showMore
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: root.caffeineOn
                        icon: "󰅶"
                        label: I18n.lang === "es" ? "Cafeína" : "Caffeine"
                        onToggled: root._caffeineToggle()
                    }

                    TglBtn {
                        visible: root.showMore
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: root.isRecording
                        icon: root.isRecording ? "󰙧" : "󰻂"
                        label: root.isRecording
                            ? (I18n.lang === "es" ? "Grabando" : "Recording")
                            : (I18n.lang === "es" ? "Grabar" : "Record")
                        onToggled: root._toggleRecording()
                    }

                    TglBtn {
                        visible: root.showMore
                        width: tileGrid.btnW; height: tileGrid.btnH
                        on: root.currentFilter !== ""
                        icon: "󱡓"
                        label: I18n.lang === "es" ? "Filtro" : "Filter"
                        sublabel: root.currentFilter
                        onToggled: root._filterOpen()
                    }

                    TglBtn {
                        visible: root.showMore
                        width: tileGrid.btnW; height: tileGrid.btnH
                        isAction: true
                        on: false
                        icon: "󰹑"
                        label: I18n.lang === "es" ? "Captura" : "Capture"
                        onToggled: root._screenshot()
                    }

                    TglBtn {
                        visible: root.showMore
                        width: tileGrid.btnW; height: tileGrid.btnH
                        isAction: true
                        on: false
                        icon: "󰈊"
                        label: I18n.lang === "es" ? "Color" : "Color"
                        onToggled: root._colorPick()
                    }

                    TglBtn {
                        visible: root.showMore
                        width: tileGrid.btnW; height: tileGrid.btnH
                        isAction: true
                        on: false
                        icon: "󰌌"
                        label: I18n.lang === "es" ? "Atajos" : "Shortcuts"
                        onToggled: root._openCheatSheet()
                    }
                }
            }
        }

        // ── 4. Session Footer Bar (3 buttons with icon + text, WifiTab Disconnect style) ─
        RowLayout {
            visible: root.embeddedInNotch
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { icon: "󰌾", label: I18n.lang === "es" ? "Bloquear" : "Lock",     act: "lock"    },
                    { icon: "󰤄", label: I18n.lang === "es" ? "Suspender" : "Suspend", act: "suspend" },
                    { icon: "󰐥", label: I18n.lang === "es" ? "Sesión" : "Session",    act: "session" }
                ]

                delegate: Rectangle {
                    id: sessBtn
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 8
                    color: sH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                    border.color: Qt.rgba(1, 1, 1, 0.15)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            text: sessBtn.modelData.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 12
                            color: Theme.text
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: sessBtn.modelData.label
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.text
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    HoverHandler { id: sH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var a = sessBtn.modelData.act;
                            if (a === "lock") {
                                Popups.closeAll();
                                Quickshell.execDetached(["sh", "-c", "quickshell ipc call lock lock || hyprlock"]);
                            } else if (a === "suspend") {
                                Popups.closeAll();
                                Quickshell.execDetached(["systemctl", "suspend"]);
                            } else if (a === "session") {
                                Popups.open("session");
                            }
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
                        text: I18n.t("screen_shader")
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
                            text: I18n.t("off")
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
                            text: I18n.t("intensity")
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
