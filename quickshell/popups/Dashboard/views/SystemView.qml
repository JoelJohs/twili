import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../../"
import "../../../components"
import "../../../services"

// ============================================================
// Twili Shell - Bento SystemView (Real Telemetry & Asus Controls)
// 1:1 replica of Brain_Shell DashStats geometry:
// - Row 1: 4 Radial Arc Speedometers (CPU, RAM, iGPU, dGPU)
// - Row 2: Thermals (CPU, iGPU, NVMe) & Asus Fan telemetry + profile
// - Row 3: Network delta (KB/s), Disks storage bars, Power & Asus Battery Care (80%)
// ============================================================

Item {
    id: root

    property bool active: visible

    // Telemetry properties
    property real cpuUsage: 0.0
    property string cpuFreq: "0 GHz"
    property real prevCpuTotal: 0
    property real prevCpuIdle: 0

    property real ramUsage: 0.0
    property string ramUsedStr: "0G"
    property string ramTotalStr: "0G"

    property real igpuUsage: 0.0
    property string igpuFreq: "0 MHz"

    property int tempCpu: 0
    property int tempIgpu: 0
    property int tempNvme: 0

    property int fan1Rpm: 0
    property int fan2Rpm: 0
    property string fanPolicy: "auto"

    property string netIface: "wlan0"
    property real rxSpeedKbs: 0.0
    property real txSpeedKbs: 0.0
    property real prevRxBytes: 0
    property real prevTxBytes: 0
    property double prevNetTime: 0

    property var diskList: []
    property string activeProfile: "balanced"

    // ── Telemetry Collector Process ───────────────────────────
    Process {
        id: statsProc
        command: ["bash", "/home/jojo/Twili/src/quickshell/files/scripts/hw_stats.sh"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "") return;
                try {
                    var data = JSON.parse(text);

                    // CPU usage delta
                    if (root.prevCpuTotal > 0) {
                        var diffTotal = data.cpu_total - root.prevCpuTotal;
                        var diffIdle = data.cpu_idle - root.prevCpuIdle;
                        if (diffTotal > 0) {
                            root.cpuUsage = Math.max(0.0, Math.min(100.0, Math.round(((diffTotal - diffIdle) / diffTotal) * 100.0)));
                        }
                    }
                    root.prevCpuTotal = data.cpu_total;
                    root.prevCpuIdle = data.cpu_idle;
                    root.cpuFreq = data.freq || "0 GHz";

                    // RAM
                    if (data.mem_total > 0) {
                        var usedKb = data.mem_total - data.mem_avail;
                        root.ramUsage = Math.round((usedKb / data.mem_total) * 100.0);
                        root.ramUsedStr = (usedKb / 1048576.0).toFixed(1) + "G";
                        root.ramTotalStr = (data.mem_total / 1048576.0).toFixed(1) + "G";
                    }

                    // iGPU
                    root.igpuUsage = data.igpu_pct || 0;
                    root.igpuFreq = data.igpu_freq || "0 MHz";

                    // Thermals & Fans
                    root.tempCpu = data.cpu_temp || 0;
                    root.tempIgpu = data.igpu_temp || 0;
                    root.tempNvme = data.nvme_temp || 0;
                    root.fan1Rpm = data.fan1 || 0;
                    root.fan2Rpm = data.fan2 || 0;

                    // Network delta
                    var now = Date.now();
                    if (root.prevNetTime > 0 && now > root.prevNetTime) {
                        var dtSec = (now - root.prevNetTime) / 1000.0;
                        if (data.rx >= root.prevRxBytes) {
                            root.rxSpeedKbs = Math.max(0.0, Math.round(((data.rx - root.prevRxBytes) / 1024.0) / dtSec));
                        }
                        if (data.tx >= root.prevTxBytes) {
                            root.txSpeedKbs = Math.max(0.0, Math.round(((data.tx - root.prevTxBytes) / 1024.0) / dtSec));
                        }
                    }
                    root.prevRxBytes = data.rx;
                    root.prevTxBytes = data.tx;
                    root.prevNetTime = now;
                    root.netIface = data.iface || "wlan0";

                    // Disks & Power
                    root.diskList = data.disks || [];
                    root.activeProfile = data.profile || "balanced";
                } catch (e) {}
            }
        }
    }

    // ── 2.0s Telemetry Polling Timer (Paused when hidden) ─────
    Timer {
        id: pollTimer
        interval: 2000
        repeat: true
        running: root.active
        triggeredOnStart: true
        onTriggered: {
            if (root.active && !statsProc.running) {
                statsProc.running = true;
            }
        }
    }

    onActiveChanged: {
        if (root.active) {
            statsProc.running = false;
            statsProc.running = true;
        }
    }

    // ─────────────────────────────────────────────────────────
    //  UI Layout
    // ─────────────────────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // ═════════════════════════════════════════════════════
        // FILA 1: 4 SPEEDOMETERS RADIALES (CPU, RAM, iGPU, dGPU)
        // ═════════════════════════════════════════════════════
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 140
            Layout.minimumHeight: 140
            Layout.maximumHeight: 140
            Layout.fillHeight: false
            spacing: 8

            // 1. CPU
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                Speedometer {
                    anchors.centerIn: parent
                    label: "CPU"
                    percent: root.cpuUsage
                    centerText: root.cpuUsage + "%"
                    bottomText: root.cpuFreq
                    active: true
                    accentColor: Theme.accent
                }
            }

            // 2. RAM
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                Speedometer {
                    anchors.centerIn: parent
                    label: "RAM"
                    percent: root.ramUsage
                    centerText: root.ramUsage + "%"
                    bottomText: root.ramUsedStr + " / " + root.ramTotalStr
                    active: true
                    accentColor: "#cba6f7"
                }
            }

            // 3. iGPU
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                Speedometer {
                    anchors.centerIn: parent
                    label: "iGPU"
                    percent: root.igpuUsage
                    centerText: root.igpuUsage + "%"
                    bottomText: root.igpuFreq
                    active: true
                    accentColor: "#89dceb"
                }
            }

            // 4. dGPU
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                Speedometer {
                    anchors.centerIn: parent
                    label: "dGPU"
                    percent: 0
                    centerText: "Off"
                    bottomText: "N/A"
                    active: false
                    accentColor: "#a6e3a1"
                }
            }
        }

        // ═════════════════════════════════════════════════════
        // FILA 2: TÉRMICA & VENTILADORES ASUS VIVOBOOK
        // ═════════════════════════════════════════════════════
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 95
            Layout.minimumHeight: 95
            Layout.maximumHeight: 95
            Layout.fillHeight: false
            spacing: 8

            // 1. Tarjeta Térmica
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: ""
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 13
                            color: Theme.accent
                        }
                        Text {
                            text: "TEMPERATURAS"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textMuted
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.tempCpu + "°C"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                            color: root.tempCpu > 80 ? Theme.error : Theme.textPrimary
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // CPU Temp Pill
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CPU (Tctl)"; font.pixelSize: 8; color: Theme.textMuted }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tempCpu + "°C"; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                            }
                        }

                        // iGPU Temp Pill
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "iGPU (Edge)"; font.pixelSize: 8; color: Theme.textMuted }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tempIgpu + "°C"; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                            }
                        }

                        // NVMe Temp Pill
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "NVMe SSD"; font.pixelSize: 8; color: Theme.textMuted }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tempNvme + "°C"; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                            }
                        }
                    }
                }
            }

            // 2. Tarjeta Ventiladores Asus
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "󰈐"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 13
                            color: Theme.accent
                        }
                        Text {
                            text: "VENTILACIÓN ASUS VIVOBOOK"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textMuted
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.fan1Rpm > 0 ? (root.fan1Rpm + " RPM") : "Inactivo"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.accent
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Fan 1
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Text { text: "󰈐"; font.family: "Symbols Nerd Font"; font.pixelSize: 12; color: Theme.accent }
                                Column {
                                    Text { text: "Fan 1 (CPU)"; font.pixelSize: 8; color: Theme.textMuted }
                                    Text { text: root.fan1Rpm + " RPM"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.textPrimary }
                                }
                            }
                        }

                        // Fan 2 (Single fan model)
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.02)
                            border.color: Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Text { text: "󰈐"; font.family: "Symbols Nerd Font"; font.pixelSize: 12; color: Theme.textMuted }
                                Column {
                                    Text { text: "Fan 2"; font.pixelSize: 8; color: Theme.textMuted }
                                    Text { text: "N/A (Mono)"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted }
                                }
                            }
                        }

                        // Fan Profile Mode Selector
                        Rectangle {
                            Layout.preferredWidth: 100
                            implicitHeight: 36
                            radius: 6
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)
                            border.width: 1
                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "POLÍTICA"; font.pixelSize: 7; font.bold: true; color: Theme.accent }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Auto (BIOS)"; font.family: Theme.fontDisplay; font.pixelSize: 10; font.bold: true; color: Theme.textPrimary }
                            }
                        }
                    }
                }
            }
        }

        // ═════════════════════════════════════════════════════
        // FILA 3: RED (20%), DISCOS (36%), ENERGÍA Y BATERÍA (44%)
        // ═════════════════════════════════════════════════════
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // ── 1. Red (NetworkCard) ──────────────────────────
            Rectangle {
                Layout.preferredWidth: 200
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "󰖩"; font.family: "Symbols Nerd Font"; font.pixelSize: 13; color: Theme.accent }
                        Text { text: "RED"; font.family: Theme.fontDisplay; font.pixelSize: 9; font.bold: true; color: Theme.textMuted }
                        Item { Layout.fillWidth: true }
                        Text { text: root.netIface; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.accent }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.08) }

                    // Down Speed
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "↓"; font.pixelSize: 14; font.bold: true; color: "#a6e3a1" }
                        Text { text: "Bajada"; font.pixelSize: 10; color: Theme.textSecondary; Layout.fillWidth: true }
                        Text { text: root.rxSpeedKbs + " KB/s"; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                    }

                    // Up Speed
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "↑"; font.pixelSize: 14; font.bold: true; color: "#89dceb" }
                        Text { text: "Subida"; font.pixelSize: 10; color: Theme.textSecondary; Layout.fillWidth: true }
                        Text { text: root.txSpeedKbs + " KB/s"; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // ── 2. Almacenamiento (DisksCard) ─────────────────
            Rectangle {
                Layout.preferredWidth: 320
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "󰋊"; font.family: "Symbols Nerd Font"; font.pixelSize: 13; color: Theme.accent }
                        Text { text: "ALMACENAMIENTO"; font.family: Theme.fontDisplay; font.pixelSize: 9; font.bold: true; color: Theme.textMuted }
                        Item { Layout.fillWidth: true }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.08) }

                    Repeater {
                        model: root.diskList

                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: modelData.mount; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.textPrimary }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.used + " / " + modelData.total + " (" + modelData.pct + "%)"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textMuted }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 5
                                radius: 2.5
                                color: Qt.rgba(1, 1, 1, 0.1)

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Math.max(parent.radius * 2, parent.width * (Math.min(100, modelData.pct) / 100.0))
                                    radius: parent.radius
                                    color: modelData.pct > 85 ? Theme.error : Theme.accent
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // ── 3. Energía y Batería Asus (PowerBatteryCard) ──
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "󰂄"; font.family: "Symbols Nerd Font"; font.pixelSize: 13; color: Theme.accent }
                        Text { text: "ENERGÍA & BATERÍA ASUS"; font.family: Theme.fontDisplay; font.pixelSize: 9; font.bold: true; color: Theme.textMuted }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: BatteryService.batteryPercent + "% (" + (BatteryService.isCharging ? "Cargando" : "Batería") + ")"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.accent
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.08) }

                    // Power Profiles Selector
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Power-saver
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 6
                            readonly property bool isCur: root.activeProfile === "power-saver"
                            color: isCur ? Theme.accent : (psHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                            border.color: isCur ? Theme.accent : Qt.rgba(1, 1, 1, 0.1)
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text { text: "󰌪"; font.family: "Symbols Nerd Font"; font.pixelSize: 10; color: parent.parent.isCur ? Theme.textOnPrimary : Theme.textMuted }
                                Text { text: "Ahorro"; font.family: Theme.fontDisplay; font.pixelSize: 10; font.bold: parent.parent.isCur; color: parent.parent.isCur ? Theme.textOnPrimary : Theme.textSecondary }
                            }
                            HoverHandler { id: psHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["powerprofilesctl", "set", "power-saver"]);
                                    root.activeProfile = "power-saver";
                                }
                            }
                        }

                        // Balanced
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 6
                            readonly property bool isCur: root.activeProfile === "balanced"
                            color: isCur ? Theme.accent : (balHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                            border.color: isCur ? Theme.accent : Qt.rgba(1, 1, 1, 0.1)
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text { text: "󰾆"; font.family: "Symbols Nerd Font"; font.pixelSize: 10; color: parent.parent.isCur ? Theme.textOnPrimary : Theme.textMuted }
                                Text { text: "Equilibrado"; font.family: Theme.fontDisplay; font.pixelSize: 10; font.bold: parent.parent.isCur; color: parent.parent.isCur ? Theme.textOnPrimary : Theme.textSecondary }
                            }
                            HoverHandler { id: balHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["powerprofilesctl", "set", "balanced"]);
                                    root.activeProfile = "balanced";
                                }
                            }
                        }
                    }

                    // Asus Battery Care 80% Switch Row
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: 6
                        color: BatteryService.isCareMode ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : Qt.rgba(1, 1, 1, 0.04)
                        border.color: BatteryService.isCareMode ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35) : Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: "󰂄"
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 14
                                color: BatteryService.isCareMode ? Theme.accent : Theme.textMuted
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: "Modo Cuidado Asus (80%)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: BatteryService.isCareMode ? "Límite físico activo (80%)" : "Carga completa (100%)"
                                    font.pixelSize: 8
                                    color: BatteryService.isCareMode ? Theme.accent : Theme.textMuted
                                }
                            }

                            // Switch pill
                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 18
                                radius: 9
                                color: BatteryService.isCareMode ? Theme.accent : Qt.rgba(1, 1, 1, 0.15)
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: BatteryService.isCareMode ? parent.width - width - 2 : 2
                                    color: "#ffffff"
                                    Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var target = BatteryService.isCareMode ? 100 : 80;
                                        Quickshell.execDetached(["twili", "battery", "threshold", target.toString()]);
                                    }
                                }
                            }
                        }
                    }

                    // Telemetry row (Watts & Health)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Descarga: " + BatteryService.powerWatts + " W"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Salud: " + BatteryService.batteryHealth + "%"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
