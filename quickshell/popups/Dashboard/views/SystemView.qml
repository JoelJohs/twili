import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import "../../../"
import "../../../services"

// ============================================================
// Twili Shell - SystemView (Live Telemetry & Power Controls)
// - Top hero card with shared wallpaper & 3 sparkline columns (CPU, Memory, GPU)
// - Bottom 3 borderless cards: Network & disk, Temperature, Battery
// - Event-driven Canvas repaints (once per sample, zero animations)
// ============================================================

Item {
    id: root

    property bool active: visible
    onActiveChanged: TelemetryService.dashboardActive = root.active
    Component.onCompleted: TelemetryService.dashboardActive = root.active
    Component.onDestruction: TelemetryService.dashboardActive = false

    // ── Telemetry Bindings ────────────────────────────────────
    readonly property real cpuUsage: TelemetryService.cpuUsage
    readonly property string cpuFreq: TelemetryService.cpuFreq
    readonly property real ramUsage: TelemetryService.ramUsage
    readonly property string ramUsedStr: TelemetryService.ramUsedStr
    readonly property string ramTotalStr: TelemetryService.ramTotalStr
    readonly property real igpuUsage: TelemetryService.igpuUsage
    readonly property string igpuFreq: TelemetryService.igpuFreq

    readonly property int tempCpu: TelemetryService.tempCpu
    readonly property int tempIgpu: TelemetryService.tempIgpu
    readonly property int tempNvme: TelemetryService.tempNvme
    readonly property bool splitCpuGpuTemp: root.tempCpu > 0 && root.tempIgpu > 0 && Math.abs(root.tempCpu - root.tempIgpu) > 3

    readonly property int fan1Rpm: TelemetryService.fan1Rpm
    readonly property int fan2Rpm: TelemetryService.fan2Rpm
    readonly property real rxSpeedKbs: TelemetryService.rxSpeedKbs
    readonly property real txSpeedKbs: TelemetryService.txSpeedKbs
    readonly property var diskList: TelemetryService.diskList
    readonly property string activeProfile: TelemetryService.activeProfile

    readonly property string ramDetailStr: {
        var u = (root.ramUsedStr || "—").replace(/G$/, "");
        var t = (root.ramTotalStr || "—").replace(/G$/, "");
        if (u === "—" || t === "—") return "—";
        return u + " " + I18n.t("sys_of") + " " + t + " GB";
    }

    readonly property string batteryStatusLabel: {
        var st = BatteryService.sysfsStatus;
        if (st === "Charging") return I18n.t("sys_bat_charging");
        if (st === "Discharging") return I18n.t("sys_bat_discharging");
        if (st === "Not charging") return I18n.t("sys_bat_not_charging");
        if (st === "Full") return I18n.t("sys_bat_full");
        return BatteryService.isCharging ? I18n.t("sys_bat_charging") : I18n.t("sys_bat_discharging");
    }

    readonly property string batteryWattsText: {
        var st = BatteryService.sysfsStatus;
        var w = BatteryService.powerWatts.toFixed(1);
        if (st === "Charging") return I18n.t("sys_watts_charge").replace("%1", w);
        if (st === "Discharging") return I18n.t("sys_watts_discharge").replace("%1", w);
        return "";
    }

    function _repaintGraphs(): void {
        if (!root.active || !root.visible) return;
        cpuGraph.requestPaint();
        ramGraph.requestPaint();
        gpuGraph.requestPaint();
    }

    Connections {
        target: TelemetryService
        function onSampleRecorded() {
            root._repaintGraphs();
        }
    }

    onVisibleChanged: {
        if (root.visible && root.active) {
            Qt.callLater(root._repaintGraphs);
        }
    }

    // ── Reusable Event-Driven 60s Sparkline (No Animation) ────
    component Sparkline: Canvas {
        id: graph
        property var samples: []
        property color lineColor: Theme.accent
        readonly property int maxSamples: 60

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            var data = graph.samples;
            if (!data || data.length === 0 || width <= 0 || height <= 0) return;

            var n = data.length;
            var stepX = width / (graph.maxSamples - 1);
            var padTop = 3;
            var usableH = Math.max(1, height - padTop - 1);

            ctx.beginPath();
            for (var i = 0; i < n; i++) {
                var x = width - (n - 1 - i) * stepX;
                var val = Math.max(0, Math.min(100, Number(data[i]) || 0));
                var y = height - (val / 100.0) * usableH - 1;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }

            // Stroke top line
            ctx.strokeStyle = graph.lineColor;
            ctx.lineWidth = 2;
            ctx.lineJoin = "round";
            ctx.stroke();

            // Fill under curve
            var firstX = width - (n - 1) * stepX;
            ctx.lineTo(width, height);
            ctx.lineTo(firstX, height);
            ctx.closePath();
            ctx.fillStyle = Qt.rgba(graph.lineColor.r, graph.lineColor.g, graph.lineColor.b, 0.20);
            ctx.fill();
        }
    }

    // ── Reusable Temperature Bar Row ──────────────────────────
    component TempBarRow: ColumnLayout {
        id: trow
        required property string label
        required property int tempC
        readonly property bool isHigh: tempC >= 85
        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: trow.label
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsLabel
                color: Theme.textSecondary
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Text {
                text: trow.tempC > 0
                    ? (trow.tempC + " °C" + (trow.isHigh ? (" · " + I18n.t("sys_temp_high")) : ""))
                    : "—"
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsLabel
                font.bold: true
                color: trow.isHigh ? Theme.error : Theme.textPrimary
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 5
            radius: 2.5
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: trow.tempC > 0
                    ? Math.max(parent.radius * 2, parent.width * Math.min(1.0, trow.tempC / 100.0))
                    : 0
                radius: parent.radius
                color: trow.isHigh ? Theme.error : Theme.accent
            }
        }
    }

    // ── Main Layout ───────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // ═════════════════════════════════════════════════════
        // TOP HERO CARD: Wallpaper + 3 Sparkline Columns
        // ═════════════════════════════════════════════════════
        ClippingRectangle {
            id: heroCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.cornerRadius
            color: Theme.cardBackground
            border.width: 0

            Image {
                anchors.fill: parent
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                source: Theme.sharpWallpaperSource
                sourceSize: Qt.size(Math.max(1, Math.round(heroCard.width)), Math.max(1, Math.round(heroCard.height)))
                visible: status === Image.Ready
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.50) }
                    GradientStop { position: 0.55; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.68) }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.90) }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                anchors.topMargin: 18
                anchors.bottomMargin: 0
                spacing: 20

                // 1. CPU
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2

                    Text {
                        text: I18n.t("sys_cpu")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsBody
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }

                    RowLayout {
                        spacing: 3
                        Text {
                            text: Math.round(root.cpuUsage)
                            font.family: Theme.fontDisplay
                            font.pixelSize: 52
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.alignment: Qt.AlignBaseline
                        }
                        Text {
                            text: "%"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsHeading
                            font.bold: true
                            color: Theme.textSecondary
                            Layout.alignment: Qt.AlignBaseline
                        }
                    }

                    Text {
                        text: root.cpuFreq + (root.tempCpu > 0 ? (" · " + root.tempCpu + " °C") : "")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        color: root.tempCpu >= 85 ? Theme.error : Theme.textSecondary
                    }

                    Sparkline {
                        id: cpuGraph
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 8
                        samples: TelemetryService.cpuHistory
                    }
                }

                // 2. Memory
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2

                    Text {
                        text: I18n.t("sys_memory")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsBody
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }

                    RowLayout {
                        spacing: 3
                        Text {
                            text: Math.round(root.ramUsage)
                            font.family: Theme.fontDisplay
                            font.pixelSize: 52
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.alignment: Qt.AlignBaseline
                        }
                        Text {
                            text: "%"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsHeading
                            font.bold: true
                            color: Theme.textSecondary
                            Layout.alignment: Qt.AlignBaseline
                        }
                    }

                    Text {
                        text: root.ramDetailStr
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        color: Theme.textSecondary
                    }

                    Sparkline {
                        id: ramGraph
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 8
                        samples: TelemetryService.ramHistory
                    }
                }

                // 3. Graphics
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2

                    Text {
                        text: I18n.t("sys_gpu")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsBody
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }

                    RowLayout {
                        spacing: 3
                        Text {
                            text: Math.round(root.igpuUsage)
                            font.family: Theme.fontDisplay
                            font.pixelSize: 52
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.alignment: Qt.AlignBaseline
                        }
                        Text {
                            text: "%"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsHeading
                            font.bold: true
                            color: Theme.textSecondary
                            Layout.alignment: Qt.AlignBaseline
                        }
                    }

                    Text {
                        text: root.igpuFreq + (root.tempIgpu > 0 ? (" · " + root.tempIgpu + " °C") : "")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        color: root.tempIgpu >= 85 ? Theme.error : Theme.textSecondary
                    }

                    Sparkline {
                        id: gpuGraph
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 8
                        samples: TelemetryService.igpuHistory
                    }
                }
            }
        }

        // ═════════════════════════════════════════════════════
        // BOTTOM ROW: 3 Borderless Cards
        // ═════════════════════════════════════════════════════
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 204
            Layout.minimumHeight: 190
            spacing: 10

            // ── 1. Network & Disk ─────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                border.width: 0
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Text {
                        text: I18n.t("sys_net_disk")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsBody
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: I18n.t("sys_download")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.rxSpeedKbs + " KB/s"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: I18n.t("sys_upload")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.txSpeedKbs + " KB/s"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    Repeater {
                        model: root.diskList

                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    text: modelData.mount
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsLabel
                                    color: Theme.textSecondary
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: modelData.used + " " + I18n.t("sys_of") + " " + modelData.total
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsLabel
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 5
                                radius: 2.5
                                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)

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

            // ── 2. Temperature & Fan ──────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                border.width: 0
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Text {
                        text: I18n.t("sys_temperature")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsBody
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    TempBarRow {
                        visible: !root.splitCpuGpuTemp
                        label: I18n.t("sys_processor")
                        tempC: root.tempCpu
                    }

                    TempBarRow {
                        visible: root.splitCpuGpuTemp
                        label: I18n.t("sys_cpu")
                        tempC: root.tempCpu
                    }

                    TempBarRow {
                        visible: root.splitCpuGpuTemp
                        label: I18n.t("sys_gpu")
                        tempC: root.tempIgpu
                    }

                    TempBarRow {
                        label: I18n.t("sys_disk")
                        tempC: root.tempNvme
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: I18n.t("sys_fan")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.fan1Rpm > 0 ? (root.fan1Rpm + " RPM") : I18n.t("inactive")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    RowLayout {
                        visible: root.fan2Rpm > 0
                        Layout.fillWidth: true
                        Text {
                            text: I18n.t("sys_fan2")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.fan2Rpm + " RPM"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: I18n.t("sys_fan_control")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: I18n.t("sys_fan_auto")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // ── 3. Battery & Power Actions ────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                border.width: 0
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Text {
                        text: I18n.t("sys_battery") + " · " + BatteryService.batteryPercent + " %"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsBody
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    // Power profile buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            id: saverBtn
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: Theme.radiusM
                            readonly property bool isCur: root.activeProfile === "power-saver"
                            color: isCur
                                ? Theme.accent
                                : (psHov.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06))
                            Accessible.role: Accessible.Button
                            Accessible.name: I18n.t("profile_saver")

                            Text {
                                anchors.centerIn: parent
                                text: I18n.t("profile_saver")
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsLabel
                                font.bold: saverBtn.isCur
                                color: saverBtn.isCur ? Theme.textOnPrimary : Theme.textSecondary
                            }

                            HoverHandler { id: psHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.setPowerProfile("power-saver");
                                    TelemetryService.activeProfile = "power-saver";
                                }
                            }
                        }

                        Rectangle {
                            id: balancedBtn
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: Theme.radiusM
                            readonly property bool isCur: root.activeProfile === "balanced"
                            color: isCur
                                ? Theme.accent
                                : (balHov.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06))
                            Accessible.role: Accessible.Button
                            Accessible.name: I18n.t("profile_balanced")

                            Text {
                                anchors.centerIn: parent
                                text: I18n.t("profile_balanced")
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsLabel
                                font.bold: balancedBtn.isCur
                                color: balancedBtn.isCur ? Theme.textOnPrimary : Theme.textSecondary
                            }

                            HoverHandler { id: balHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.setPowerProfile("balanced");
                                    TelemetryService.activeProfile = "balanced";
                                }
                            }
                        }
                    }

                    // 80% Charge Limit Switch
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: I18n.t("sys_charge_limit")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            implicitWidth: 36
                            implicitHeight: 20
                            radius: height / 2
                            color: BatteryService.isCareMode ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                            Accessible.role: Accessible.CheckBox
                            Accessible.name: I18n.t("sys_charge_limit")
                            Accessible.checked: BatteryService.isCareMode

                            Rectangle {
                                width: 14
                                height: 14
                                radius: height / 2
                                anchors.verticalCenter: parent.verticalCenter
                                x: BatteryService.isCareMode ? parent.width - width - 3 : 3
                                color: BatteryService.isCareMode ? Theme.textOnPrimary : Theme.textPrimary
                            }

                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: BatteryService.toggleThreshold()
                            }
                        }
                    }

                    // Battery State
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: I18n.t("sys_state")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.batteryStatusLabel
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                    }

                    // Real-time Watts (only when Charging or Discharging)
                    RowLayout {
                        visible: root.batteryWattsText !== ""
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: I18n.t("sys_power")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.batteryWattsText
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    // Battery Health
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: I18n.t("battery_health_label")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Text {
                            text: BatteryService.batteryHealth + " %"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
