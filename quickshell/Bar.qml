import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import Quickshell.Io

// ============================================================
// Twili Shell Bar Window (Tríptico de Píldoras Flotantes)
// - 100% transparent top layer (height 44px, exclusiveZone 44px).
// - Input mask restricted strictly to visible interactive islands.
// - Isla Izquierda: App Launcher (󰀻) + Workspaces (estilo end4-pC).
// - Isla Central: Espacio libre para la Dynamic Island Overlay.
// - Isla Derecha: Cajón SystemTray plegable + Cápsula de Hardware
//   (Bluetooth, Wi-Fi, Audio con rueda de ratón, Batería + %).
// ============================================================

PanelWindow {
    id: root

    required property ShellScreen screen
    property var workspaceOverviewRef: null
    property var quickSettingsRef: null
    property var sessionMenuRef: null
    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:bar"
    WlrLayershell.layer: WlrLayer.Top

    anchors {
        top: true
        left: true
        right: true
    }

    readonly property bool isSurfaceExpanded: morphOverlay && morphOverlay.isOpen

    // Standard base bar dimension: implicitHeight: 44
    implicitHeight: isSurfaceExpanded ? 540 : 44
    exclusiveZone: 44
    color: "transparent"

    mask: Region {
        item: isSurfaceExpanded ? barContent : leftIsland
        Region {
            item: isSurfaceExpanded ? null : rightIsland
        }
    }

    // ── Audio & Volume Tracking (Pipewire) ────────────────────
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }
    property var defaultSink: Pipewire.defaultAudioSink
    property real currentVolume: (defaultSink && defaultSink.audio) ? defaultSink.audio.volume : 0.0
    property bool isAudioMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false

    // ── Wi-Fi Real-time Tracking ──────────────────────────────
    property bool wifiConnected: true
    property int wifiSignal: 75

    function getWifiIcon(connected, signal) {
        if (!connected) return "󰤮";
        if (signal >= 75) return "󰤨";
        if (signal >= 50) return "󰤥";
        if (signal >= 25) return "󰤢";
        if (signal > 0) return "󰤟";
        return "󰤨";
    }

    Process {
        id: netStatusProc
        command: [
            "sh", "-c",
            "if nmcli -t -f TYPE,STATE dev 2>/dev/null | grep -q '^wifi:connected'; then sig=$(nmcli -t -f in-use,signal dev wifi list --rescan no 2>/dev/null | grep '^\\*' | cut -d: -f2 | head -n1); echo \"connected:$sig\"; else echo \"disconnected\"; fi"
        ]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var clean = data.trim();
                if (!clean) return;
                if (clean.startsWith("connected")) {
                    root.wifiConnected = true;
                    var parts = clean.split(":");
                    if (parts.length > 1 && parts[1].length > 0) {
                        var parsed = parseInt(parts[1]);
                        if (!isNaN(parsed) && parsed > 0) root.wifiSignal = parsed;
                    }
                } else if (clean === "disconnected") {
                    root.wifiConnected = false;
                }
            }
        }
    }

    Process {
        id: netMonitor
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: {
                netStatusProc.running = false;
                netStatusProc.running = true;
            }
        }
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: {
            netStatusProc.running = false;
            netStatusProc.running = true;
        }
    }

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

    // ── Scratchpad (special:scratchpad) Tracking ──────────────
    readonly property int scratchpadWindows: {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
        var count = 0;
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var top = Hyprland.toplevels.values[i];
            if (top && top.workspace && top.workspace.name === "special") {
                count++;
            }
        }
        return count;
    }
    readonly property bool hasScratchpadWindows: scratchpadWindows > 0
    readonly property bool isScratchpadActive: {
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.name === "special") return true;
        if (Hyprland.activeToplevel && Hyprland.activeToplevel.workspace && Hyprland.activeToplevel.workspace.name === "special") return true;
        return false;
    }

    // ── Bar Content Area ──────────────────────────────────────
    Item {
        id: barContent
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: 6
        anchors.bottomMargin: 6

        // ══════════════════════════════════════════════════════════
        // ISLA IZQUIERDA: Launcher + Workspaces (estilo end4-pC)
        // ══════════════════════════════════════════════════════════
        Rectangle {
            id: leftIsland
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 32
            implicitWidth: leftRow.implicitWidth + 20
            radius: 16
            color: Theme.islandSurface
            border.color: Theme.islandSurfaceBorder
            border.width: 1
            visible: false // Managed continuously by WorkspaceOverview.qml Dynamic Island

            RowLayout {
                id: leftRow
                anchors.centerIn: parent
                spacing: 10

                // 1. App Launcher Button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 10
                    color: launcherBtnArea.containsMouse ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 15
                        color: Theme.accent
                        text: "󰀻"
                    }

                    MouseArea {
                        id: launcherBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "launcher", "toggle"])
                    }
                }

                // Separator
                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 16
                    color: Theme.islandSurfaceBorder
                }

                // 2. Active Workspace & Window Info Pill ("Workspace 1 | {app}")
                Rectangle {
                    id: wsPill
                    implicitHeight: 26
                    implicitWidth: wsContent.implicitWidth + 16
                    radius: 10
                    color: wsMouse.containsMouse ? Theme.itemHover : "transparent"

                    readonly property var mon: Hyprland.monitorFor(root.screen)
                    readonly property int activeWsId: mon?.activeWorkspace?.id ?? 1
                    readonly property int activeWsWindowCount: {
                        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
                        var cnt = 0;
                        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
                            var top = Hyprland.toplevels.values[i];
                            if (top && top.workspace && top.workspace.id === wsPill.activeWsId) {
                                cnt++;
                            }
                        }
                        return cnt;
                    }
                    readonly property string activeAppName: {
                        if (activeWsWindowCount === 0) return "desktop";

                        var hyprTop = Hyprland.activeToplevel;
                        if (hyprTop) {
                            if (hyprTop.workspace && hyprTop.workspace.id !== wsPill.activeWsId) {
                                return "desktop";
                            }
                            var cls = hyprTop.lastIpcObject ? hyprTop.lastIpcObject.class : "";
                            return Theme.cleanAppName(cls, hyprTop.title, "");
                        }

                        var waylandTop = ToplevelManager.activeToplevel;
                        if (waylandTop && waylandTop.activated) {
                            return Theme.cleanAppName("", waylandTop.title, waylandTop.appId);
                        }

                        return "desktop";
                    }

                    Behavior on implicitWidth {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        id: wsContent
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "Workspace " + wsPill.activeWsId
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.accent
                        }

                        Text {
                            text: "|"
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }

                        Text {
                            text: wsPill.activeAppName
                            font.pixelSize: 11
                            font.bold: false
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.maximumWidth: 160
                        }
                    }

                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["quickshell", "ipc", "call", "workspaceoverview", "toggle"]);
                        }
                        onWheel: event => {
                            if (event.angleDelta.y < 0) {
                                if (Hyprland.usingLua) {
                                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r+1" })');
                                } else {
                                    Hyprland.dispatch("workspace +1");
                                }
                            } else if (event.angleDelta.y > 0) {
                                if (Hyprland.usingLua) {
                                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r-1" })');
                                } else {
                                    Hyprland.dispatch("workspace -1");
                                }
                            }
                        }
                    }
                }

                // 3. Scratchpad Indicator Pill (special:scratchpad)
                Rectangle {
                    id: scratchpadPill
                    visible: root.hasScratchpadWindows
                    implicitHeight: 24
                    implicitWidth: root.hasScratchpadWindows ? (scratchpadRow.implicitWidth + (root.isScratchpadActive ? 14 : 10)) : 0
                    radius: 8
                    scale: scratchpadMouse.pressed ? 0.96 : 1.0

                    color: root.isScratchpadActive ? Theme.accent : (scratchpadMouse.containsMouse ? Theme.itemHover : Theme.islandSurface)
                    border.color: root.isScratchpadActive ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    Behavior on implicitWidth {
                        NumberAnimation {
                            duration: Theme.animDurationNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.curveFastSpatial
                        }
                    }
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.animDurationNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.curveFastSpatial
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 100
                            easing.type: Easing.OutCubic
                        }
                    }

                    RowLayout {
                        id: scratchpadRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 13
                            text: "󰖯"
                            color: root.isScratchpadActive ? Theme.buttonActiveText : Theme.accent
                        }

                        Text {
                            visible: root.isScratchpadActive
                            text: "Scratchpad"
                            font.pixelSize: 11
                            font.bold: true
                            color: root.isScratchpadActive ? Theme.buttonActiveText : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: scratchpadMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Hyprland.usingLua) {
                                Hyprland.dispatch('hl.dsp.workspace.toggle_special()');
                            } else {
                                Hyprland.dispatch("togglespecialworkspace");
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════════════════
        // ISLA DERECHA: Píldoras Modulares (Tray, Conn, Audio, Batería)
        // ══════════════════════════════════════════════════════════
        RowLayout {
            id: rightIsland
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Píldora 1: Cajón de System Tray (Condicional)
            Rectangle {
                id: trayPill
                visible: SystemTray.items.values.length > 0
                implicitHeight: Theme.pillHeight
                implicitWidth: (SystemTray.items.values.length > 0) ? (trayRow.implicitWidth + 14) : 0
                radius: Theme.pillRadius
                color: Theme.glassBackground
                border.color: Theme.glassBorderColor
                border.width: Theme.glassBorderWidth

                property bool trayExpanded: true

                Behavior on implicitWidth {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                RowLayout {
                    id: trayRow
                    anchors.centerIn: parent
                    spacing: 4

                    // Expand / Collapse Arrow Button
                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 10
                        color: trayToggleArea.containsMouse ? Theme.itemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: 11
                            color: Theme.textSecondary
                            text: trayPill.trayExpanded ? "󰅂" : "󰅁"
                        }

                        MouseArea {
                            id: trayToggleArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: trayPill.trayExpanded = !trayPill.trayExpanded
                        }
                    }

                    // Tray Items Row (when expanded)
                    RowLayout {
                        visible: trayPill.trayExpanded
                        spacing: 4

                        Repeater {
                            model: SystemTray.items.values

                            delegate: Rectangle {
                                id: trayItemDelegate
                                required property var modelData
                                implicitWidth: 22
                                implicitHeight: 22
                                radius: 6
                                color: trayItemArea.containsMouse ? Theme.itemHover : "transparent"

                                IconImage {
                                    anchors.centerIn: parent
                                    source: modelData.icon || ""
                                    implicitWidth: 16
                                    implicitHeight: 16
                                }

                                QsMenuAnchor {
                                    id: trayMenuAnchor
                                    menu: modelData.menu
                                    anchor.window: root
                                    anchor.item: trayItemDelegate
                                }

                                MouseArea {
                                    id: trayItemArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            if (modelData.hasMenu && modelData.menu) {
                                                trayMenuAnchor.open();
                                            } else {
                                                modelData.secondaryActivate();
                                            }
                                        } else if (mouse.button === Qt.LeftButton) {
                                            if (modelData.onlyMenu) {
                                                if (modelData.hasMenu && modelData.menu) {
                                                    trayMenuAnchor.open();
                                                } else {
                                                    modelData.secondaryActivate();
                                                }
                                            } else {
                                                modelData.activate();
                                                // Respaldo para clientes como Steam que en Linux no implementan Activate() en D-Bus
                                                if (modelData.id === "steam") {
                                                    var steamWin = Hyprland.toplevels ? Hyprland.toplevels.values.find(w => w && (w.lastIpcObject?.class === "steam" || w.title === "Steam")) : null;
                                                    if (steamWin) {
                                                        if (steamWin.workspace) {
                                                            if (Hyprland.usingLua) {
                                                                Hyprland.dispatch('hl.dsp.focus({ workspace = "' + steamWin.workspace.id + '" })');
                                                            } else {
                                                                Hyprland.dispatch("workspace " + steamWin.workspace.id);
                                                            }
                                                        }
                                                        if (typeof steamWin.activate === "function") {
                                                            steamWin.activate();
                                                        } else if (steamWin.address) {
                                                            var addr = "0x" + steamWin.address.toString().replace(/^0x/, '');
                                                            if (Hyprland.usingLua) {
                                                                Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })');
                                                            } else {
                                                                Hyprland.dispatch("focuswindow address:" + addr);
                                                            }
                                                        }
                                                    } else if (modelData.hasMenu && modelData.menu) {
                                                        trayMenuAnchor.open();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Píldora 2: Conectividad (Wi-Fi + Bluetooth)
            Rectangle {
                id: connPill
                implicitHeight: Theme.pillHeight
                implicitWidth: connRow.implicitWidth + 18
                radius: Theme.pillRadius
                color: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "connectivity") ? Theme.itemHover : Theme.glassBackground
                border.color: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "connectivity") ? Theme.primary : Theme.glassBorderColor
                border.width: Theme.glassBorderWidth

                opacity: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "connectivity") ? 0.0 : 1.0
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                RowLayout {
                    id: connRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: root.wifiConnected ? Theme.accent : Theme.textMuted
                        text: root.getWifiIcon(root.wifiConnected, root.wifiSignal)
                    }

                    Text {
                        visible: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: Theme.accent
                        text: "󰂯"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (morphOverlay) {
                            morphOverlay.open("connectivity", connPill, 260, 230);
                        }
                    }
                }
            }

            // Píldora 3: Audio (Pipewire / AudioService)
            Rectangle {
                id: audioPill
                implicitHeight: Theme.pillHeight
                implicitWidth: audioRow.implicitWidth + 18
                radius: Theme.pillRadius
                color: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "audio") ? Theme.itemHover : Theme.glassBackground
                border.color: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "audio") ? Theme.primary : Theme.glassBorderColor
                border.width: Theme.glassBorderWidth

                opacity: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "audio") ? 0.0 : 1.0
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                RowLayout {
                    id: audioRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        id: audioIcon
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: AudioService.muted ? Theme.error : Theme.accent
                        text: {
                            if (AudioService.muted || AudioService.volume === 0) return "󰝟";
                            if (AudioService.volume < 0.33) return "󰕿";
                            if (AudioService.volume < 0.66) return "󰖀";
                            return "󰕾";
                        }
                    }

                    Text {
                        text: AudioService.muted ? "Mute" : (Math.round(AudioService.volume * 100) + "%")
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: AudioService.muted ? Theme.error : Theme.textPrimary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (morphOverlay) {
                            morphOverlay.open("audio", audioPill, 340, 310);
                        }
                    }
                    onWheel: wheel => {
                        var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                        AudioService.setVolume(AudioService.volume + delta);
                    }
                }
            }

            // Píldora 4: Batería & Cuidado (BatteryService)
            Rectangle {
                id: batteryPill
                implicitHeight: Theme.pillHeight
                implicitWidth: batteryRow.implicitWidth + 18
                radius: Theme.pillRadius
                color: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "battery") ? Theme.itemHover : Theme.glassBackground
                border.color: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "battery") ? Theme.primary : Theme.glassBorderColor
                border.width: Theme.glassBorderWidth

                opacity: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "battery") ? 0.0 : 1.0
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                RowLayout {
                    id: batteryRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 14
                        color: BatteryService.isCharging ? Theme.accent : (BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary)
                        text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                    }

                    Text {
                        text: BatteryService.batteryPercent + "%"
                        color: Theme.textPrimary
                        font.pixelSize: 11
                        font.bold: true
                    }

                    Rectangle {
                        visible: BatteryService.isCareMode
                        implicitWidth: 5
                        implicitHeight: 5
                        radius: 2.5
                        color: Theme.accent
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: BatteryService.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.LeftButton) {
                            BatteryService.toggleThreshold();
                        } else {
                            if (morphOverlay) {
                                morphOverlay.open("battery", batteryPill, 280, 250);
                            }
                        }
                    }
                }
            }
        }
    }

    // ── UNIFIED MORPH OVERLAY (Container Transform, z: 30) ───
    MorphOverlay {
        id: morphOverlay
        z: 30
        anchors.fill: parent
    }
}
