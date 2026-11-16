import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// ============================================================
// Twili Shell Quick Settings / Control Center (Dynamic Island)
// Features:
// - Overlay Layer: exclusionMode: ExclusionMode.Ignore
//   (strictly zero tiling resize on Hyprland open windows).
// - Full-Screen Backdrop: Closes on outside click, zero click blocking when closed.
// - Split-Pills: Separated hardware toggle and expandable accordion triggers.
// - Expandable Accordions with Mutual Exclusion (Wi-Fi, Bluetooth, Audio Sinks).
// - Smooth Morphing Height: Behavior on implicitHeight (Easing.OutCubic).
// - Audio Section: Master volume slider (0-150% boost) + Sink selector.
// - Session Actions: Lock (hyprlock), Suspend, Reboot, Poweroff.
// - Zero Polling: Network and Bluetooth scans occur on demand only.
// ============================================================

PanelWindow {
    id: root

    property var notificationsRef: null
    property var dynamicIslandRef: null
    property var launcherRef: null
    property var workspaceOverviewRef: null
    property var settingsRef: null
    property var sessionMenuRef: null
    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:quicksettings"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.isExpanded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.isExpanded

    mask: Region {
        item: root.isExpanded ? backdropArea : null
    }

    // ── Panel State & Accordions ──────────────────────────────
    property bool isExpanded: false
    readonly property bool quickSettingsVisible: isExpanded
    // ── System Toggles & State ────────────────────────────────
    readonly property bool dnd: Theme.dndEnabled

    // ── Battery & Power Tracking (UPower) ─────────────────────
    readonly property bool isCharging: !UPower.onBattery
    readonly property int batteryPercent: Math.round((UPower.displayDevice?.percentage ?? 1.0) * 100)

    function getBatteryIcon(pct, charging) {
        if (charging) return "󰂄";
        if (pct >= 90) return "󰁹";
        if (pct >= 70) return "󰂀";
        if (pct >= 50) return "󰁾";
        if (pct >= 30) return "󰁼";
        if (pct >= 15) return "󰁺";
        return "󰂃";
    }

    Timer {
        id: closeTimer
        interval: 220
        repeat: false
        onTriggered: {
            root.quickSettingsVisible = false;
            root.activeAccordion = "none";
            root.wifiPasswordTargetSsid = "";
            root.wifiPasswordText = "";
        }
    }

    // "none" | "wifi" | "bluetooth" | "audio" | "mixer"
    property string activeAccordion: "none"

    function toggleAccordion(name): void {
        if (root.activeAccordion === name) {
            root.activeAccordion = "none";
        } else {
            root.activeAccordion = name;
            if (name === "wifi") {
                root.rescanWifi();
            } else if (name === "bluetooth") {
                root.scanBluetooth();
            }
        }
    }

    function open(): void {
        if (root.workspaceOverviewRef && root.workspaceOverviewRef.overviewVisible) {
            root.workspaceOverviewRef.close();
        }
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState === "expanded") {
            root.dynamicIslandRef.collapseToIdle();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        if (root.settingsRef && root.settingsRef.settingsVisible) {
            root.settingsRef.close();
        }
        if (root.sessionMenuRef && root.sessionMenuRef.sessionVisible) {
            root.sessionMenuRef.close();
        }
        root.isExpanded = true;
        root.activeAccordion = "none";
        root.refreshWifi();
        panelCard.forceActiveFocus();
    }

    function close(): void {
        root.isExpanded = false;
        root.activeAccordion = "none";
        root.wifiPasswordTargetSsid = "";
        root.wifiPasswordText = "";
    }

    function toggle(): void {
        if (root.isExpanded) {
            root.close();
        } else {
            root.open();
        }
    }

    function toggleDnd(): void {
        Theme.dndEnabled = !Theme.dndEnabled;
    }

    function toggleVisualizer(): void {
        Theme.visualizerEnabled = !Theme.visualizerEnabled;
    }

    // ── Wi-Fi Management (On-Demand & Accordion) ──────────────
    property bool wifiEnabled: true
    property bool wifiConnected: true
    property int wifiSignal: 75
    property string wifiSsid: ""
    property var wifiNetworksList: []
    property bool wifiScanning: false
    property string wifiPasswordTargetSsid: ""
    property string wifiPasswordText: ""
    property string wifiConnectingStatus: ""

    // ── Hotspot Management ─────────────────────────────────────
    property bool hotspotActive: false
    property string hotspotSsid: "Twili-Hotspot"
    property string hotspotPassword: ""
    property bool hotspotShowPassword: false

    function getWifiIcon(connected, signal) {
        if (!connected) return "󰤮";
        if (signal >= 75) return "󰤨";
        if (signal >= 50) return "󰤥";
        if (signal >= 25) return "󰤢";
        if (signal > 0) return "󰤟";
        return "󰤨";
    }

    Process {
        id: wifiCheckProc
        command: [
            "sh", "-c",
            "rad=$(nmcli radio wifi 2>/dev/null || echo 'enabled'); if nmcli -t -f TYPE,STATE dev 2>/dev/null | grep -q '^wifi:connected'; then ssid=$(nmcli -t -f in-use,ssid dev wifi list --rescan no 2>/dev/null | grep '^\\*' | cut -d: -f2 | head -n1); sig=$(nmcli -t -f in-use,signal dev wifi list --rescan no 2>/dev/null | grep '^\\*' | cut -d: -f2 | head -n1); echo \"$rad:connected:$ssid:$sig\"; else echo \"$rad:disconnected::0\"; fi"
        ]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var clean = data.trim();
                if (!clean) return;
                var parts = clean.split(":");
                if (parts.length > 0) {
                    root.wifiEnabled = (parts[0] === "enabled");
                }
                if (parts.length > 1) {
                    root.wifiConnected = (parts[1] === "connected");
                }
                if (parts.length > 2 && parts[2].length > 0) {
                    root.wifiSsid = parts[2];
                } else {
                    root.wifiSsid = "";
                }
                if (parts.length > 3 && parts[3].length > 0) {
                    var parsed = parseInt(parts[3]);
                    if (!isNaN(parsed) && parsed > 0) root.wifiSignal = parsed;
                }
            }
        }
    }

    Process {
        id: hotspotStatusProc
        command: [
            "sh", "-c",
            "if nmcli -t -f NAME con show --active 2>/dev/null | grep -E -q '^(Hotspot|Twili-Hotspot)$'; then cname=$(nmcli -t -f NAME con show --active 2>/dev/null | grep -E '^(Hotspot|Twili-Hotspot)$' | head -n1); psk=$(nmcli -s -g 802-11-wireless-security.psk connection show \"$cname\" 2>/dev/null || true); echo \"active:$psk\"; else echo \"inactive\"; fi"
        ]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var clean = data.trim();
                if (!clean) return;
                if (clean.startsWith("active")) {
                    root.hotspotActive = true;
                    var parts = clean.split(":");
                    root.hotspotPassword = parts.slice(1).join(":");
                } else if (clean === "inactive") {
                    root.hotspotActive = false;
                }
            }
        }
    }

    Process {
        id: hotspotActionProc
        property string actionType: ""
        command: []
        running: false
        stderr: StdioCollector {
            onTextChanged: {
                var err = text.trim();
                if (err.length > 0 && hotspotActionProc.actionType === "start") {
                    root.hotspotActive = false;
                    Quickshell.execDetached([
                        "notify-send",
                        "-a", "Twili",
                        "-i", "network-wireless-hotspot-symbolic",
                        "Error en Zona Wi-Fi",
                        err
                    ]);
                }
            }
        }
        stdout: StdioCollector {
            onTextChanged: {
                hotspotRefreshTimer.restart();
            }
        }
    }

    Timer {
        id: hotspotRefreshTimer
        interval: 1500
        repeat: false
        onTriggered: {
            hotspotStatusProc.running = false;
            hotspotStatusProc.running = true;
        }
    }

    function toggleHotspot(): void {
        if (root.hotspotActive) {
            hotspotActionProc.actionType = "stop";
            hotspotActionProc.command = [
                "sh", "-c",
                "nmcli con down \"Hotspot\" 2>/dev/null || nmcli con down \"Twili-Hotspot\" 2>/dev/null || true"
            ];
            hotspotActionProc.running = false;
            hotspotActionProc.running = true;
            root.hotspotActive = false;
        } else {
            hotspotActionProc.actionType = "start";
            hotspotActionProc.command = [
                "sh", "-c",
                "dev=$(nmcli -t -f DEVICE,TYPE dev 2>/dev/null | grep ':wifi$' | head -n1 | cut -d: -f1); " +
                "if [ -z \"$dev\" ]; then echo 'No se detectó interfaz Wi-Fi' >&2; exit 1; fi; " +
                "nmcli dev disconnect \"$dev\" 2>/dev/null || true; " +
                "nmcli dev wifi hotspot ifname \"$dev\" ssid \"Twili-Hotspot\" password \"twili1234\""
            ];
            hotspotActionProc.running = false;
            hotspotActionProc.running = true;
            root.hotspotActive = true;
        }
        hotspotRefreshTimer.restart();
    }

    Process {
        id: wifiScanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SECURITY,SIGNAL", "dev", "wifi", "list", "--rescan", "auto"]
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                root.wifiScanning = false;
                var raw = text.trim().split("\n");
                var list = [];
                var seen = {};
                for (var i = 0; i < raw.length; i++) {
                    var line = raw[i].trim();
                    if (!line) continue;
                    var parts = line.split(":");
                    if (parts.length < 4) continue;
                    var inUse = (parts[0] === "*");
                    var ssid = parts[1];
                    var sec = parts[2];
                    var sig = parseInt(parts[3]) || 0;
                    if (!ssid || seen[ssid]) continue;
                    seen[ssid] = true;
                    list.push({
                        inUse: inUse,
                        ssid: ssid,
                        secured: sec.length > 0 && sec !== "--",
                        security: sec,
                        signal: sig
                    });
                }
                // Sort by connected first, then signal strength
                list.sort((a, b) => {
                    if (a.inUse) return -1;
                    if (b.inUse) return 1;
                    return b.signal - a.signal;
                });
                root.wifiNetworksList = list;
            }
        }
    }

    function refreshWifi(): void {
        wifiCheckProc.running = false;
        wifiCheckProc.running = true;
    }

    function rescanWifi(): void {
        root.wifiScanning = true;
        wifiScanProc.running = false;
        wifiScanProc.running = true;
    }

    function toggleWifi(): void {
        var target = !root.wifiEnabled;
        root.wifiEnabled = target;
        Quickshell.execDetached(["nmcli", "radio", "wifi", target ? "on" : "off"]);
        wifiRefreshTimer.restart();
    }

    function connectWifiNetwork(net): void {
        if (!net || !net.ssid) return;
        if (net.inUse) {
            // Disconnect
            root.wifiConnectingStatus = "Desconectando...";
            Quickshell.execDetached(["nmcli", "connection", "down", net.ssid]);
            wifiRefreshTimer.restart();
            return;
        }

        if (net.secured) {
            // Check if user already inputted password or needs to show input
            if (root.wifiPasswordTargetSsid === net.ssid && root.wifiPasswordText.length > 0) {
                root.wifiConnectingStatus = "Conectando a " + net.ssid + "...";
                Quickshell.execDetached([
                    "nmcli", "dev", "wifi", "connect", net.ssid, "password", root.wifiPasswordText
                ]);
                root.wifiPasswordTargetSsid = "";
                root.wifiPasswordText = "";
                wifiRefreshTimer.restart();
            } else {
                root.wifiPasswordTargetSsid = net.ssid;
                root.wifiPasswordText = "";
            }
        } else {
            root.wifiConnectingStatus = "Conectando...";
            Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", net.ssid]);
            wifiRefreshTimer.restart();
        }
    }

    Timer {
        id: wifiRefreshTimer
        interval: 1200
        repeat: false
        running: false
        onTriggered: {
            root.refreshWifi();
            if (root.activeAccordion === "wifi") {
                root.rescanWifi();
            }
        }
    }

    // ── Bluetooth Management (On-Demand & Accordion) ──────────
    readonly property bool bluetoothAvailable: (Bluetooth.adapters ? Bluetooth.adapters.values.length > 0 : false)
    readonly property bool bluetoothEnabled: (Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false)
    readonly property int bluetoothConnectedCount: {
        if (!Bluetooth.devices) return 0;
        return Bluetooth.devices.values.filter(d => d.connected).length;
    }
    property bool bluetoothScanning: false

    Process {
        id: btScanProc
        command: ["bluetoothctl", "--timeout", "8", "scan", "on"]
        running: false
        onExited: root.bluetoothScanning = false
    }

    function scanBluetooth(): void {
        root.bluetoothScanning = true;
        btScanProc.running = false;
        btScanProc.running = true;
    }

    function toggleBluetooth(): void {
        if (Bluetooth.defaultAdapter) {
            Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
        } else {
            Quickshell.execDetached(["bluetoothctl", "power", root.bluetoothEnabled ? "off" : "on"]);
        }
    }

    function toggleDeviceConnection(device): void {
        if (!device) return;
        if (device.connected) {
            if (typeof device.disconnect === "function") {
                device.disconnect();
            } else if (device.address) {
                Quickshell.execDetached(["bluetoothctl", "disconnect", device.address]);
            }
        } else {
            if (typeof device.connect === "function") {
                device.connect();
            } else if (device.address) {
                Quickshell.execDetached(["bluetoothctl", "connect", device.address]);
            }
        }
    }

    function getDeviceBattery(dev) {
        if (!dev) return -1;
        // 1. Quickshell native BluetoothDevice battery property (BlueZ Battery1)
        if (dev.batteryAvailable !== undefined && dev.batteryAvailable && dev.battery !== undefined && dev.battery >= 0) {
            var b = dev.battery;
            return b <= 1.0 ? Math.round(b * 100) : Math.round(b);
        }
        // 2. Fallback via UPower peripheral devices (matching device name, address or model)
        if (UPower.devices && UPower.devices.values) {
            var devName = (dev.name || dev.deviceName || "").toLowerCase().trim();
            var devAddr = (dev.address || "").replace(/:/g, "_").toLowerCase().trim();
            var vals = UPower.devices.values;
            for (var i = 0; i < vals.length; i++) {
                var u = vals[i];
                if (!u) continue;
                var uModel = (u.model || "").toLowerCase().trim();
                var uSerial = (u.serial || "").replace(/:/g, "_").toLowerCase().trim();
                var uPath = (u.nativePath || "").toLowerCase().trim();
                if ((devName.length > 0 && uModel.length > 0 && (uModel.indexOf(devName) !== -1 || devName.indexOf(uModel) !== -1)) ||
                    (devAddr.length > 0 && (uSerial.indexOf(devAddr) !== -1 || uPath.indexOf(devAddr) !== -1))) {
                    var pct = u.percentage;
                    if (pct !== undefined && pct !== null && pct >= 0) {
                        return pct <= 1.0 ? Math.round(pct * 100) : Math.round(pct);
                    }
                }
            }
        }
        return -1;
    }

    function getBatteryIconForLevel(pct) {
        if (pct < 0) return "";
        if (pct >= 90) return "󰁹";
        if (pct >= 70) return "󰂀";
        if (pct >= 50) return "󰁾";
        if (pct >= 30) return "󰁼";
        if (pct >= 15) return "󰁺";
        return "󰂃";
    }

    readonly property var connectedBtDevices: {
        if (!Bluetooth.devices) return [];
        return Bluetooth.devices.values.filter(function(d) { return d.connected; });
    }
    readonly property var firstConnectedBtDevice: (connectedBtDevices.length > 0 ? connectedBtDevices[0] : null)
    readonly property int firstConnectedBtBattery: (firstConnectedBtDevice ? getDeviceBattery(firstConnectedBtDevice) : -1)

    // ── Audio State & Management (Pipewire) ───────────────────
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    readonly property real volume: Pipewire.defaultAudioSink?.audio?.volume ?? 0.0
    readonly property bool muted: Pipewire.defaultAudioSink?.audio?.muted ?? false

    function getSinkIcon(node) {
        if (!node) return "󰕾";
        var name = (node.name || "").toLowerCase();
        var desc = (node.description || "").toLowerCase();
        var combined = name + " " + desc;

        // 1. Auriculares / Headset / Jack
        if (combined.indexOf("headphone") !== -1 || combined.indexOf("headset") !== -1 ||
            combined.indexOf("auricular") !== -1 || combined.indexOf("jack") !== -1) {
            return "󰋋";
        }
        // 2. Bluetooth
        if (combined.indexOf("bluez") !== -1 || combined.indexOf("bluetooth") !== -1 ||
            combined.indexOf("airpod") !== -1 || combined.indexOf("buds") !== -1) {
            return "󰂱";
        }
        // 3. HDMI / DisplayPort
        if (combined.indexOf("hdmi") !== -1 || combined.indexOf("displayport") !== -1 ||
            combined.indexOf("dp") !== -1) {
            return "󰡁";
        }
        // 4. Altavoces integrados / Builtin / Analógico
        if (combined.indexOf("speaker") !== -1 || combined.indexOf("altavoz") !== -1 ||
            combined.indexOf("analog") !== -1 || combined.indexOf("analógico") !== -1 ||
            combined.indexOf("builtin") !== -1 || combined.indexOf("interno") !== -1 ||
            combined.indexOf("pci") !== -1) {
            return "󰓃";
        }
        return "󰕾";
    }

    function getCleanSinkName(node) {
        if (!node) return "Dispositivo de audio";
        var raw = "";
        if (node.description && node.description.trim() !== "") {
            raw = node.description;
        } else {
            raw = node.name || "Salida de audio";
            raw = raw.replace(/^alsa_output\./, "");
            raw = raw.replace(/^bluez_output\./, "");
            raw = raw.replace(/\.analog-stereo$/, "");
            raw = raw.replace(/_/g, " ");
        }
        return raw.trim();
    }

    readonly property string currentSinkName: getCleanSinkName(Pipewire.defaultAudioSink)

    readonly property var availableSinks: {
        var list = [];
        if (!Pipewire.nodes) return list;
        for (var i = 0; i < Pipewire.nodes.values.length; i++) {
            var n = Pipewire.nodes.values[i];
            if (n.isSink && !n.isStream) {
                list.push(n);
            }
        }
        return list;
    }

    function getAppStreamName(node): string {
        if (!node) return "Aplicación";
        if (node.properties && node.properties["application.name"]) {
            return node.properties["application.name"];
        }
        if (node.properties && node.properties["application.process.binary"]) {
            var b = node.properties["application.process.binary"];
            return b.charAt(0).toUpperCase() + b.slice(1);
        }
        if (node.description && node.description.trim() !== "") {
            return node.description;
        }
        if (node.name && node.name.trim() !== "") {
            var raw = node.name;
            raw = raw.replace(/^ALSA plug-in \[/, "").replace(/\]$/, "");
            return raw;
        }
        return "App " + (node.id || "");
    }

    function getAppStreamIcon(nameOrStream): string {
        var str = (typeof nameOrStream === "string") ? nameOrStream : root.getAppStreamName(nameOrStream);
        var name = (str || "").toLowerCase();
        if (name.indexOf("firefox") !== -1 || name.indexOf("chrome") !== -1 || name.indexOf("browser") !== -1 || name.indexOf("zen") !== -1) return "󰈹";
        if (name.indexOf("spotify") !== -1) return "󰓇";
        if (name.indexOf("discord") !== -1 || name.indexOf("vesktop") !== -1) return "󰙯";
        if (name.indexOf("telegram") !== -1) return "󰏲";
        if (name.indexOf("steam") !== -1 || name.indexOf("game") !== -1) return "󰊴";
        if (name.indexOf("vlc") !== -1 || name.indexOf("mpv") !== -1 || name.indexOf("player") !== -1) return "󰕼";
        return "󰓃";
    }

    readonly property var appAudioStreams: {
        if (!Pipewire.nodes) return [];
        var appMap = {};
        var appList = [];

        for (var i = 0; i < Pipewire.nodes.values.length; i++) {
            var n = Pipewire.nodes.values[i];
            if (n.isStream) {
                // Playback stream connected to sinks (in Quickshell, isSink is true for playback streams)
                if (n.isSink || (n.properties && n.properties["media.class"] === "Stream/Output/Audio")) {
                    var appName = root.getAppStreamName(n);
                    if (!appMap[appName]) {
                        var group = {
                            appName: appName,
                            icon: root.getAppStreamIcon(appName),
                            nodes: [n],
                            audio: n.audio,
                            id: n.id
                        };
                        appMap[appName] = group;
                        appList.push(group);
                    } else {
                        appMap[appName].nodes.push(n);
                    }
                }
            }
        }
        return appList;
    }

    function setAppStreamVolume(streamOrGroup, val: real): void {
        if (!streamOrGroup) return;
        var clamped = Math.max(0.0, Math.min(1.5, val));
        var nodes = streamOrGroup.nodes ? streamOrGroup.nodes : [streamOrGroup];
        for (var i = 0; i < nodes.length; i++) {
            var stream = nodes[i];
            if (stream && stream.audio) {
                stream.audio.muted = false;
                stream.audio.volume = clamped;
            }
        }
        if (streamOrGroup.audio) {
            streamOrGroup.audio.volume = clamped;
        }
    }

    function toggleAppStreamMute(streamOrGroup): void {
        if (!streamOrGroup) return;
        var nodes = streamOrGroup.nodes ? streamOrGroup.nodes : [streamOrGroup];
        var isCurrentlyMuted = false;
        if (streamOrGroup.nodes && streamOrGroup.nodes.length > 0 && streamOrGroup.nodes[0].audio) {
            isCurrentlyMuted = streamOrGroup.nodes[0].audio.muted;
        } else if (streamOrGroup.audio) {
            isCurrentlyMuted = streamOrGroup.audio.muted;
        }
        var targetMute = !isCurrentlyMuted;
        for (var i = 0; i < nodes.length; i++) {
            var stream = nodes[i];
            if (stream && stream.audio) {
                stream.audio.muted = targetMute;
            }
        }
        if (streamOrGroup.audio) {
            streamOrGroup.audio.muted = targetMute;
        }
    }

    function setVolume(val: real): void {
        var clamped = Math.max(0.0, Math.min(1.5, val));
        if (Pipewire.defaultAudioSink?.ready && Pipewire.defaultAudioSink?.audio) {
            Pipewire.defaultAudioSink.audio.muted = false;
            Pipewire.defaultAudioSink.audio.volume = clamped;
        }
    }

    function toggleMute(): void {
        if (Pipewire.defaultAudioSink?.ready && Pipewire.defaultAudioSink?.audio) {
            Pipewire.defaultAudioSink.audio.muted = !Pipewire.defaultAudioSink.audio.muted;
        }
    }

    function selectSink(node): void {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
        if (node.id) {
            Quickshell.execDetached(["wpctl", "set-default", node.id.toString()]);
        }
        root.activeAccordion = "none";
    }

    // ── Session Management (UWSM / systemctl) ─────────────────
    function lockSession(): void {
        root.close();
        Quickshell.execDetached(["sh", "-c", "quickshell ipc call lock lock || uwsm app -- hyprlock"]);
    }
    function suspendSession(): void {
        root.close();
        Quickshell.execDetached(["systemctl", "suspend"]);
    }
    function rebootSession(): void {
        root.close();
        Quickshell.execDetached(["systemctl", "reboot"]);
    }
    function poweroffSession(): void {
        root.close();
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "quicksettings"
        function toggle(): void { root.toggle(); }
        function show(): void { root.open(); }
        function hide(): void { root.close(); }
        function toggleDnd(): void { root.toggleDnd(); }
    }

    // ── Full-Screen Backdrop Area for Outside Clicks ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        enabled: root.isExpanded
        onClicked: root.close()
    }

    // ── Main Physical Dynamic Island Card ─────────────────
    Rectangle {
        id: panelCard
        anchors.top: parent.top
        anchors.topMargin: 6
        anchors.right: parent.right
        anchors.rightMargin: 52
        width: root.isExpanded ? 440 : (restingCapsuleRow.implicitWidth + 24)
        height: root.isExpanded ? (cardContent.implicitHeight + 32) : 32
        implicitHeight: cardContent.implicitHeight + 32
        radius: root.isExpanded ? 18 : 16
        clip: true

        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        transformOrigin: Item.TopRight

        Behavior on width {
            NumberAnimation {
                duration: root.isExpanded ? Theme.animDurationSpatial : Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isExpanded ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: root.isExpanded ? Theme.animDurationSpatial : Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isExpanded ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }
        Behavior on implicitHeight {
            NumberAnimation {
                duration: root.isExpanded ? Theme.animDurationSpatial : Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isExpanded ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }
        Behavior on radius {
            NumberAnimation {
                duration: Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        focus: true
        Keys.onEscapePressed: root.close()

        // Absorbs inner clicks so clicking inside panelCard does not close it
        MouseArea {
            anchors.fill: parent
        }

            // Resting hardware capsule content when collapsed / expanding (purged in favor of modular pills)
            RowLayout {
                id: restingCapsuleRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 12
                visible: false
                spacing: 10

                // 0. Micro-indicador No Molestar (DND)
                Text {
                    visible: Theme.dndEnabled
                    font.family: root.iconFont
                    font.pixelSize: 13
                    color: Theme.accent
                    text: "󰂛"
                }

                // 1. Bluetooth & Connected Accessory Capsule
                RowLayout {
                    visible: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                    spacing: 3

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: root.bluetoothConnectedCount > 0 ? Theme.accent : Theme.textMuted
                        text: {
                            if (root.firstConnectedBtDevice) {
                                var n = (root.firstConnectedBtDevice.name || "").toLowerCase();
                                if (n.indexOf("mouse") !== -1) return "󰍽";
                                if (n.indexOf("headphone") !== -1 || n.indexOf("airpod") !== -1 || n.indexOf("buds") !== -1 || n.indexOf("audio") !== -1) return "󰋋";
                                if (n.indexOf("keyboard") !== -1) return "󰌌";
                                return "󰂱";
                            }
                            return "󰂯";
                        }
                    }

                    // Connected accessory battery % if reported
                    RowLayout {
                        visible: root.firstConnectedBtBattery >= 0
                        spacing: 2
                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 11
                            color: root.firstConnectedBtBattery <= 20 ? Theme.error : Theme.accent
                            text: root.getBatteryIconForLevel(root.firstConnectedBtBattery)
                        }
                        Text {
                            text: root.firstConnectedBtBattery + "%"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.firstConnectedBtBattery <= 20 ? Theme.error : Theme.textPrimary
                        }
                    }
                }

                // 2. Wi-Fi / Red (Icon only)
                Text {
                    font.family: root.iconFont
                    font.pixelSize: 13
                    color: root.wifiConnected ? Theme.accent : Theme.textMuted
                    text: root.getWifiIcon(root.wifiConnected, root.wifiSignal)
                }

                // 3. Audio & Volume (Icon + %)
                RowLayout {
                    spacing: 4
                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: root.muted ? Theme.error : Theme.accent
                        text: root.muted ? "󰝟" : (root.volume > 1.0 ? "󰕾" : (root.volume > 0.5 ? "󰕾" : (root.volume > 0 ? "󰖀" : "󰕿")))
                    }
                    Text {
                        text: Math.round(root.volume * 100) + "%"
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                // 4. Battery (Icon + % + Care Mode dot)
                RowLayout {
                    spacing: 4
                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: BatteryService.isCharging ? Theme.accent : (BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary)
                        text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                    }
                    Text {
                        text: BatteryService.batteryPercent + "%"
                        font.pixelSize: 11
                        font.bold: true
                        color: BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary
                    }
                    Rectangle {
                        visible: BatteryService.isCareMode
                        implicitWidth: 5
                        implicitHeight: 5
                        radius: 2.5
                        color: Theme.accent
                    }
                }
            }

            // Click & Volume wheel for hardware capsule in resting state
            MouseArea {
                id: restingCapsuleArea
                anchors.fill: parent
                enabled: !root.isExpanded
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.open()
                onWheel: wheel => {
                    var step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                    root.setVolume(root.volume + step);
                }
            }

            ColumnLayout {
                id: cardContent
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 16
                spacing: 14
                visible: root.isExpanded

                // ══════════════════════════════════════════════════════
                // 1. Header Row
                // ══════════════════════════════════════════════════════
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Settings button
                    Rectangle {
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 14
                        color: settingsBtnArea.containsMouse ? Theme.itemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: 18
                            color: Theme.accent
                            text: "󰒓"
                        }

                        MouseArea {
                            id: settingsBtnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.settingsRef) {
                                    root.settingsRef.open();
                                    root.close();
                                } else {
                                    Quickshell.execDetached(["quickshell", "ipc", "call", "settings", "toggle"]);
                                    root.close();
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Panel de control"
                        color: Theme.textPrimary
                        font.pixelSize: 15
                        font.bold: true
                    }

                    // Close Button
                    Rectangle {
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 14
                        color: closeArea.containsMouse ? Theme.itemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: 14
                            color: Theme.textSecondary
                            text: "󰅖"
                        }

                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.close()
                        }
                    }
                }

                // ══════════════════════════════════════════════════════
                // 2. Hardware Split-Pills Bento Grid
                // ══════════════════════════════════════════════════════
                // Row 1: Wi-Fi Split-Pill & Bluetooth Split-Pill
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // ── A. Wi-Fi Split-Pill ───────────────────────────
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 64
                        radius: 10
                        color: root.wifiEnabled ? Theme.itemSelected : Theme.itemHover
                        border.color: root.wifiEnabled ? Theme.accent : Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            // Left Half: Power Toggle Button
                            Item {
                                implicitWidth: 50
                                Layout.fillHeight: true

                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 22
                                    color: root.wifiConnected ? Theme.accent : (root.wifiEnabled ? Theme.textPrimary : Theme.textMuted)
                                    text: root.wifiConnected ? root.getWifiIcon(true, root.wifiSignal) : (root.wifiEnabled ? "󰤨" : "󰤮")
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleWifi()
                                }
                            }

                            // Vertical divider
                            Rectangle {
                                implicitWidth: 1
                                Layout.fillHeight: true
                                Layout.topMargin: 8
                                Layout.bottomMargin: 8
                                color: Theme.islandSurfaceBorder
                            }

                            // Right Half: Label & Accordion Toggle
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 4

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            text: "Wi-Fi"
                                            color: Theme.textPrimary
                                            font.pixelSize: 13
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.wifiConnected ? (root.wifiSsid.length > 0 ? root.wifiSsid : "Conectado") : (root.wifiEnabled ? "Desconectado" : "Desactivado")
                                            color: Theme.textSecondary
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 13
                                        color: Theme.textSecondary
                                        text: (root.activeAccordion === "wifi") ? "󰅃" : "󰅀"
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleAccordion("wifi")
                                }
                            }
                        }
                    }

                    // ── B. Bluetooth Split-Pill ───────────────────────
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 64
                        radius: 10
                        color: root.bluetoothEnabled ? Theme.itemSelected : Theme.itemHover
                        border.color: root.bluetoothEnabled ? Theme.accent : Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            // Left Half: Power Toggle Button
                            Item {
                                implicitWidth: 50
                                Layout.fillHeight: true

                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 22
                                    color: root.bluetoothEnabled ? Theme.accent : Theme.textMuted
                                    text: root.bluetoothEnabled ? "󰂯" : "󰂲"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleBluetooth()
                                }
                            }

                            // Vertical divider
                            Rectangle {
                                implicitWidth: 1
                                Layout.fillHeight: true
                                Layout.topMargin: 8
                                Layout.bottomMargin: 8
                                color: Theme.islandSurfaceBorder
                            }

                            // Right Half: Label & Accordion Toggle
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 4

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            text: "Bluetooth"
                                            color: Theme.textPrimary
                                            font.pixelSize: 13
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                if (!root.bluetoothEnabled) return "Desactivado";
                                                if (root.bluetoothConnectedCount === 0) return "Activo";
                                                if (root.firstConnectedBtDevice && root.firstConnectedBtBattery >= 0) {
                                                    var devTitle = root.firstConnectedBtDevice.name || "Accesorio";
                                                    return devTitle + " • " + root.firstConnectedBtBattery + "%";
                                                }
                                                return root.bluetoothConnectedCount + " conectado" + (root.bluetoothConnectedCount > 1 ? "s" : "");
                                            }
                                            color: Theme.textSecondary
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 13
                                        color: Theme.textSecondary
                                        text: (root.activeAccordion === "bluetooth") ? "󰅃" : "󰅀"
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleAccordion("bluetooth")
                                }
                            }
                        }
                    }
                }

                // Row 2: No Molestar / Avisos Bento Pill
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: 10
                    color: root.dnd ? Theme.itemSelected : Theme.itemHover
                    border.color: root.dnd ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 18
                            color: root.dnd ? Theme.accent : Theme.textMuted
                            text: root.dnd ? "󰂛" : "󰂚"
                        }

                        Text {
                            text: "No Molestar"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: root.dnd ? "Silenciado" : "Avisos activos"
                            color: root.dnd ? Theme.accent : Theme.textSecondary
                            font.pixelSize: 11
                            font.bold: root.dnd
                        }

                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 18
                            radius: 9
                            color: root.dnd ? Theme.accent : Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            Rectangle {
                                width: 12
                                height: 12
                                radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                x: root.dnd ? 18 : 3
                                color: root.dnd ? Theme.textOnPrimary : Theme.textSecondary

                                Behavior on x {
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleDnd()
                    }
                }

                // 2b. Visualizador de Audio (CAVA en Wallpaper)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 8
                    color: Theme.visualizerEnabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent"
                    border.color: Theme.visualizerEnabled ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 14
                            color: Theme.visualizerEnabled ? Theme.accent : Theme.textSecondary
                            text: "󰎈"
                        }

                        Text {
                            text: "Visualizador de Audio"
                            Layout.fillWidth: true
                            color: Theme.visualizerEnabled ? Theme.accent : Theme.textSecondary
                            font.pixelSize: 11
                            font.bold: Theme.visualizerEnabled
                        }

                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 18
                            radius: 9
                            color: Theme.visualizerEnabled ? Theme.accent : Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            Rectangle {
                                width: 12
                                height: 12
                                radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                x: Theme.visualizerEnabled ? 18 : 3
                                color: Theme.visualizerEnabled ? Theme.textOnPrimary : Theme.textSecondary

                                Behavior on x {
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleVisualizer()
                    }
                }

                // 2c. Modo Cuidado de Batería (Umbral 80% Asus/Linux)
                Rectangle {
                    visible: BatteryService.hasBattery
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 8
                    color: BatteryService.isCareMode ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent"
                    border.color: BatteryService.isCareMode ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 14
                            color: BatteryService.isCareMode ? Theme.accent : Theme.textSecondary
                            text: "󰂄"
                        }

                        Text {
                            text: "Modo Cuidado Batería (80%)"
                            Layout.fillWidth: true
                            color: BatteryService.isCareMode ? Theme.accent : Theme.textSecondary
                            font.pixelSize: 11
                            font.bold: BatteryService.isCareMode
                        }

                        Text {
                            text: BatteryService.isBusy ? "Aplicando..." : (BatteryService.isCareMode ? "Límite 80%" : "Completo 100%")
                            color: Theme.textSecondary
                            font.pixelSize: 10
                        }

                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 18
                            radius: 9
                            color: BatteryService.isCareMode ? Theme.accent : Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            Rectangle {
                                width: 12
                                height: 12
                                radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                x: BatteryService.isCareMode ? 18 : 3
                                color: BatteryService.isCareMode ? Theme.textOnPrimary : Theme.textSecondary

                                Behavior on x {
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !BatteryService.isBusy
                        onClicked: BatteryService.toggleThreshold()
                    }
                }

                // ══════════════════════════════════════════════════════
                // 3. Wi-Fi Accordion Sub-Panel
                // ══════════════════════════════════════════════════════
                Rectangle {
                    visible: root.activeAccordion === "wifi"
                    Layout.fillWidth: true
                    implicitHeight: root.hotspotActive ? 320 : 290
                    radius: 14
                    color: Theme.surfaceContainer
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        // Zona Wi-Fi / Hotspot Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: root.hotspotActive ? 68 : 38
                            radius: 10
                            color: root.hotspotActive ? Theme.itemSelected : Theme.surface
                            border.color: root.hotspotActive ? Theme.accent : Theme.islandSurfaceBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 15
                                        color: root.hotspotActive ? Theme.accent : Theme.textSecondary
                                        text: "󰠅"
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: "Zona Wi-Fi (Hotspot)"
                                            color: Theme.textPrimary
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        Text {
                                            text: root.hotspotActive ? ("SSID: " + root.hotspotSsid) : "Compartir conexión a internet"
                                            color: Theme.textSecondary
                                            font.pixelSize: 9
                                        }
                                    }

                                    // Switch Pill
                                    Rectangle {
                                        implicitWidth: 32
                                        implicitHeight: 18
                                        radius: 9
                                        color: root.hotspotActive ? Theme.accent : Theme.surfaceContainer
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1

                                        Rectangle {
                                            width: 12
                                            height: 12
                                            radius: 6
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: root.hotspotActive ? 17 : 3
                                            color: root.hotspotActive ? Theme.textOnPrimary : Theme.textSecondary

                                            Behavior on x {
                                                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleHotspot()
                                        }
                                    }
                                }

                                // Password row when active
                                RowLayout {
                                    visible: root.hotspotActive
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: "Contraseña:"
                                        color: Theme.textSecondary
                                        font.pixelSize: 10
                                    }

                                    Text {
                                        text: root.hotspotShowPassword ? (root.hotspotPassword || "Sin clave") : "••••••••"
                                        color: Theme.accent
                                        font.pixelSize: 10
                                        font.bold: true
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 12
                                        color: Theme.textMuted
                                        text: root.hotspotShowPassword ? "󰈈" : "󰈉"

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.hotspotShowPassword = !root.hotspotShowPassword
                                        }
                                    }
                                }
                            }
                        }

                        // Header
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "Redes Wi-Fi disponibles"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: 13
                                color: rescanArea.containsMouse ? Theme.itemHover : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: root.wifiScanning ? Theme.accent : Theme.textSecondary
                                    text: "󰑐"
                                }

                                MouseArea {
                                    id: rescanArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.rescanWifi()
                                }
                            }
                        }

                        // Networks ListView
                        ListView {
                            id: wifiList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: root.wifiNetworksList

                            delegate: ColumnLayout {
                                required property var modelData
                                width: wifiList.width
                                spacing: 3

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 38
                                    radius: 8
                                    color: modelData.inUse ? Theme.itemSelected : (netItemArea.containsMouse ? Theme.itemHover : "transparent")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        Text {
                                            font.family: root.iconFont
                                            font.pixelSize: 15
                                            color: modelData.inUse ? Theme.accent : Theme.textPrimary
                                            text: {
                                                if (modelData.signal >= 70) return "󰤨";
                                                if (modelData.signal >= 50) return "󰤥";
                                                if (modelData.signal >= 25) return "󰤢";
                                                return "󰤟";
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.ssid || "Red oculta"
                                            color: Theme.textPrimary
                                            font.pixelSize: 12
                                            font.bold: modelData.inUse
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: modelData.secured
                                            font.family: root.iconFont
                                            font.pixelSize: 12
                                            color: Theme.textMuted
                                            text: "󰌾"
                                        }

                                        Text {
                                            visible: modelData.inUse
                                            text: "Conectado"
                                            color: Theme.accent
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: netItemArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.connectWifiNetwork(modelData)
                                    }
                                }

                                // Inline Password Input if selected
                                Rectangle {
                                    visible: (root.wifiPasswordTargetSsid === modelData.ssid)
                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    radius: 8
                                    color: Theme.surface
                                    border.color: Theme.accent
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        spacing: 8

                                        TextInput {
                                            id: passInput
                                            Layout.fillWidth: true
                                            echoMode: TextInput.Password
                                            color: Theme.textPrimary
                                            font.pixelSize: 12
                                            clip: true
                                            onTextChanged: root.wifiPasswordText = text
                                            onAccepted: root.connectWifiNetwork(modelData)

                                            Text {
                                                visible: passInput.text.length === 0
                                                text: "Ingresa contraseña..."
                                                color: Theme.textMuted
                                                font.pixelSize: 11
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 70
                                            implicitHeight: 26
                                            radius: 6
                                            color: Theme.accent

                                            Text {
                                                anchors.centerIn: parent
                                                text: "Conectar"
                                                color: Theme.textOnPrimary
                                                font.pixelSize: 11
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.connectWifiNetwork(modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.wifiNetworksList.length === 0
                                anchors.centerIn: parent
                                text: root.wifiScanning ? "Buscando redes..." : "No se encontraron redes"
                                color: Theme.textMuted
                                font.pixelSize: 12
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════
                // 4. Bluetooth Accordion Sub-Panel
                // ══════════════════════════════════════════════════════
                Rectangle {
                    visible: root.activeAccordion === "bluetooth"
                    Layout.fillWidth: true
                    implicitHeight: 250
                    radius: 14
                    color: Theme.surfaceContainer
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        // Header
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "Dispositivos Bluetooth"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: 13
                                color: btScanArea.containsMouse ? Theme.itemHover : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: root.bluetoothScanning ? Theme.accent : Theme.textSecondary
                                    text: "󰍉"
                                }

                                MouseArea {
                                    id: btScanArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.scanBluetooth()
                                }
                            }
                        }

                        // Devices ListView
                        ListView {
                            id: btList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: Bluetooth.devices ? Bluetooth.devices.values : []

                            delegate: Rectangle {
                                id: devDelegate
                                required property var modelData
                                readonly property int devBattery: root.getDeviceBattery(modelData)
                                width: btList.width
                                implicitHeight: 38
                                radius: 8
                                color: modelData.connected ? Theme.itemSelected : (devArea.containsMouse ? Theme.itemHover : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 15
                                        color: modelData.connected ? Theme.accent : Theme.textSecondary
                                        text: {
                                            var n = (modelData.name || "").toLowerCase();
                                            if (n.indexOf("mouse") !== -1) return "󰍽";
                                            if (n.indexOf("headphone") !== -1 || n.indexOf("airpod") !== -1 || n.indexOf("buds") !== -1 || n.indexOf("audio") !== -1) return "󰋋";
                                            if (n.indexOf("keyboard") !== -1) return "󰌌";
                                            return "󰂯";
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name || modelData.address || "Dispositivo"
                                        color: Theme.textPrimary
                                        font.pixelSize: 12
                                        font.bold: modelData.connected
                                        elide: Text.ElideRight
                                    }

                                    // Accessory Battery Badge
                                    Rectangle {
                                        visible: devDelegate.devBattery >= 0
                                        implicitHeight: 20
                                        implicitWidth: battBadgeRow.implicitWidth + 10
                                        radius: 10
                                        color: Theme.islandSurfaceBorder

                                        RowLayout {
                                            id: battBadgeRow
                                            anchors.centerIn: parent
                                            spacing: 3

                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 11
                                                color: devDelegate.devBattery <= 20 ? Theme.error : Theme.accent
                                                text: root.getBatteryIconForLevel(devDelegate.devBattery)
                                            }
                                            Text {
                                                text: devDelegate.devBattery + "%"
                                                color: devDelegate.devBattery <= 20 ? Theme.error : Theme.textPrimary
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }
                                    }

                                    Text {
                                        text: modelData.connected ? "Conectado" : (modelData.paired ? "Emparejado" : "Disponible")
                                        color: modelData.connected ? Theme.accent : Theme.textMuted
                                        font.pixelSize: 11
                                    }
                                }

                                MouseArea {
                                    id: devArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleDeviceConnection(modelData)
                                }
                            }

                            Text {
                                visible: !Bluetooth.devices || Bluetooth.devices.values.length === 0
                                anchors.centerIn: parent
                                text: root.bluetoothScanning ? "Buscando dispositivos..." : "Sin dispositivos vinculados"
                                color: Theme.textMuted
                                font.pixelSize: 12
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════
                // 5. Audio & Volume Bento Section
                // ══════════════════════════════════════════════════════
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: audioCol.implicitHeight + 24
                    radius: 14
                    color: Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.04) : Qt.rgba(0.0, 0.0, 0.0, 0.03)
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    ColumnLayout {
                        id: audioCol
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 12
                        spacing: 10

                        // Volume Header & Percentage
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "Volumen principal"
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: root.muted ? "Silenciado" : Math.round(root.volume * 100) + "%"
                                color: root.muted ? Theme.textMuted : (root.volume > 1.0 ? Theme.error : Theme.accent)
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }

                        // Volume Slider Row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            // Mute Icon Button
                            Rectangle {
                                implicitWidth: 36
                                implicitHeight: 36
                                radius: 10
                                color: muteArea.containsMouse ? Theme.itemHover : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 18
                                    color: root.muted ? Theme.textMuted : (root.volume > 1.0 ? Theme.error : Theme.accent)
                                    text: {
                                        if (root.muted || root.volume === 0) return "󰝟";
                                        if (root.volume < 0.33) return "󰕿";
                                        if (root.volume < 0.66) return "󰖀";
                                        return "󰕾";
                                    }
                                }

                                MouseArea {
                                    id: muteArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleMute()
                                }
                            }

                            // Interactive Slider Track (0 - 150%)
                            Rectangle {
                                id: sliderTrack
                                Layout.fillWidth: true
                                implicitHeight: (sliderMouseArea.containsMouse || sliderMouseArea.pressed) ? 14 : 10
                                radius: implicitHeight / 2
                                color: Theme.surfaceContainer

                                Behavior on implicitHeight {
                                    NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic }
                                }

                                // Base fill (0% - 100%)
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    width: Math.max(0, Math.min(sliderTrack.width * (1.0 / 1.5), sliderTrack.width * (root.muted ? 0 : (root.volume / 1.5))))
                                    radius: parent.radius
                                    color: root.muted ? Theme.error : Theme.accent
                                }

                                // Over-amplification boost fill (100% - 150%)
                                Rectangle {
                                    visible: !root.muted && root.volume > 1.0
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.leftMargin: sliderTrack.width * (1.0 / 1.5)
                                    width: Math.max(0, Math.min(sliderTrack.width * (0.5 / 1.5), sliderTrack.width * ((root.volume - 1.0) / 1.5)))
                                    radius: parent.radius
                                    color: Theme.error
                                }

                                // 100% Marker tick line
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    x: Math.round(sliderTrack.width * (1.0 / 1.5)) - 1
                                    width: 2
                                    color: Theme.islandSurfaceBorder
                                }

                                // Slider thumb
                                Rectangle {
                                    id: sliderThumb
                                    x: Math.max(0, Math.min(sliderTrack.width - width, sliderTrack.width * (root.muted ? 0 : (root.volume / 1.5)) - (width / 2)))
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: (sliderMouseArea.containsMouse || sliderMouseArea.pressed) ? 18 : 14
                                    height: width
                                    radius: width / 2
                                    color: Theme.textPrimary
                                    border.color: root.volume > 1.0 ? Theme.error : Theme.accent
                                    border.width: (sliderMouseArea.pressed) ? 2 : 1

                                    scale: sliderMouseArea.pressed ? 1.15 : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on width {
                                        NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic }
                                    }
                                }

                                MouseArea {
                                    id: sliderMouseArea
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    function updatePos(mouseX) {
                                        var ratio = Math.max(0.0, Math.min(1.5, ((mouseX - 6) / sliderTrack.width) * 1.5));
                                        root.setVolume(ratio);
                                    }

                                    onPressed: mouse => updatePos(mouse.x)
                                    onPositionChanged: mouse => {
                                        if (pressed) updatePos(mouse.x);
                                    }
                                }
                            }
                        }

                        // Sink Selector Pill (Toggles Audio Accordion)
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 10
                            color: sinkPillArea.containsMouse ? Theme.itemHover : Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 15
                                    color: Theme.accent
                                    text: root.getSinkIcon(Pipewire.defaultAudioSink)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.currentSinkName
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.textSecondary
                                    text: (root.activeAccordion === "audio") ? "󰅃" : "󰅀"
                                }
                            }

                            MouseArea {
                                id: sinkPillArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleAccordion("audio")
                            }
                        }

                        // Expanded Sinks Accordion List
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: root.activeAccordion === "audio"
                            spacing: 4

                            Repeater {
                                model: root.availableSinks

                                delegate: Rectangle {
                                    id: sinkDelegate
                                    required property var modelData
                                    readonly property bool isActive: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.id === modelData.id)
                                    Layout.fillWidth: true
                                    implicitHeight: 38
                                    radius: 8
                                    color: isActive ? Theme.itemSelected : (sinkItemArea.containsMouse ? Theme.itemHover : "transparent")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        Text {
                                            font.family: root.iconFont
                                            font.pixelSize: 15
                                            color: sinkDelegate.isActive ? Theme.accent : Theme.textSecondary
                                            text: root.getSinkIcon(modelData)
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.getCleanSinkName(modelData)
                                            color: sinkDelegate.isActive ? Theme.textPrimary : Theme.textSecondary
                                            font.pixelSize: 12
                                            font.bold: sinkDelegate.isActive
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            font.family: root.iconFont
                                            font.pixelSize: 14
                                            color: sinkDelegate.isActive ? Theme.accent : Theme.textMuted
                                            text: sinkDelegate.isActive ? "󰄲" : "󰄱"
                                        }
                                    }

                                    MouseArea {
                                        id: sinkItemArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectSink(modelData)
                                    }
                                }
                            }
                        }

                        // App Mixer Selector Pill
                        Rectangle {
                            id: appMixerPill
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 10
                            color: mixerPillArea.containsMouse ? Theme.itemHover : Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 15
                                    color: Theme.accent
                                    text: "󰓃"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "Mezclador de aplicaciones (" + root.appAudioStreams.length + ")"
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.textSecondary
                                    text: (root.activeAccordion === "mixer") ? "󰅃" : "󰅀"
                                }
                            }

                            MouseArea {
                                id: mixerPillArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleAccordion("mixer")
                            }
                        }

                        // Expanded App Mixer Accordion List
                        ColumnLayout {
                            id: appMixerLayout
                            Layout.fillWidth: true
                            visible: root.activeAccordion === "mixer"
                            spacing: 6

                            // Empty state if no app streams active
                            Text {
                                visible: root.appAudioStreams.length === 0
                                text: "Sin aplicaciones emitiendo audio"
                                color: Theme.textMuted
                                font.pixelSize: 11
                                Layout.alignment: Qt.AlignHCenter
                                Layout.topMargin: 4
                                Layout.bottomMargin: 4
                            }

                            Repeater {
                                model: root.appAudioStreams

                                delegate: Rectangle {
                                    id: appMixerDelegate
                                    required property var modelData

                                    PwObjectTracker {
                                        objects: modelData.nodes || [modelData]
                                    }

                                    readonly property real streamVol: (modelData.nodes && modelData.nodes.length > 0 && modelData.nodes[0].audio && !isNaN(modelData.nodes[0].audio.volume)) ? modelData.nodes[0].audio.volume : (modelData.audio ? modelData.audio.volume : 1.0)
                                    readonly property bool streamMuted: (modelData.nodes && modelData.nodes.length > 0 && modelData.nodes[0].audio) ? modelData.nodes[0].audio.muted : (modelData.audio ? modelData.audio.muted : false)

                                    Layout.fillWidth: true
                                    implicitHeight: 48
                                    radius: 10
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 4

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 13
                                                color: appMixerDelegate.streamMuted ? Theme.textMuted : Theme.accent
                                                text: modelData.icon || root.getAppStreamIcon(modelData)
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (modelData.appName || root.getAppStreamName(modelData)) + (modelData.nodes && modelData.nodes.length > 1 ? (" (" + modelData.nodes.length + ")") : "")
                                                color: appMixerDelegate.streamMuted ? Theme.textMuted : Theme.textPrimary
                                                font.pixelSize: 11
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: appMixerDelegate.streamMuted ? "Mute" : Math.round(appMixerDelegate.streamVol * 100) + "%"
                                                color: appMixerDelegate.streamMuted ? Theme.textMuted : Theme.textSecondary
                                                font.pixelSize: 10
                                            }

                                            // Mute button
                                            Rectangle {
                                                implicitWidth: 20
                                                implicitHeight: 20
                                                radius: 4
                                                color: appMuteArea.containsMouse ? Theme.itemHover : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    font.family: root.iconFont
                                                    font.pixelSize: 12
                                                    color: appMixerDelegate.streamMuted ? Theme.error : Theme.textSecondary
                                                    text: appMixerDelegate.streamMuted ? "󰝟" : "󰕾"
                                                }

                                                MouseArea {
                                                    id: appMuteArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.toggleAppStreamMute(modelData)
                                                }
                                            }
                                        }

                                        // Slider track for app
                                        Rectangle {
                                            id: appSliderTrack
                                            Layout.fillWidth: true
                                            implicitHeight: 6
                                            radius: 3
                                            color: Theme.sliderTrackBackground
                                            clip: true

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: Math.max(0, Math.min(parent.width, parent.width * (appMixerDelegate.streamMuted ? 0 : (appMixerDelegate.streamVol / 1.5))))
                                                radius: 3
                                                color: appMixerDelegate.streamMuted ? Theme.textMuted : (appMixerDelegate.streamVol > 1.0 ? Theme.error : Theme.accent)
                                            }

                                            MouseArea {
                                                id: appSliderMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor

                                                function updatePos(mx) {
                                                    var ratio = Math.max(0.0, Math.min(1.0, mx / appSliderTrack.width));
                                                    root.setAppStreamVolume(modelData, ratio * 1.5);
                                                }

                                                onPositionChanged: mouse => {
                                                    if (pressed) updatePos(mouse.x);
                                                }
                                                onPressed: mouse => {
                                                    updatePos(mouse.x);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════
                // 6. Session Action Buttons (Bento Footer)
                // ══════════════════════════════════════════════════════
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Lock button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: 10
                        scale: lockArea.pressed ? 0.96 : (lockArea.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                        color: lockArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: Theme.textPrimary
                                text: "󰌾"
                            }
                            Text {
                                text: "Bloquear"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: lockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.lockSession()
                        }
                    }

                    // Suspend button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: 10
                        scale: suspArea.pressed ? 0.96 : (suspArea.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                        color: suspArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: Theme.textPrimary
                                text: "󰤄"
                            }
                            Text {
                                text: "Suspender"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: suspArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.suspendSession()
                        }
                    }

                    // Reboot button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: 10
                        scale: rebootArea.pressed ? 0.96 : (rebootArea.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                        color: rebootArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: Theme.textPrimary
                                text: "󰑐"
                            }
                            Text {
                                text: "Reiniciar"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: rebootArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.rebootSession()
                        }
                    }

                    // Poweroff button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: 10
                        scale: pwrArea.pressed ? 0.96 : (pwrArea.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                        color: pwrArea.containsMouse ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22) : Theme.itemHover
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: pwrArea.containsMouse ? Theme.error : Theme.textPrimary
                                text: "󰐥"
                            }
                            Text {
                                text: "Apagar"
                                color: pwrArea.containsMouse ? Theme.error : Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: pwrArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.poweroffSession()
                        }
                    }
                }
            }
        }
    }
