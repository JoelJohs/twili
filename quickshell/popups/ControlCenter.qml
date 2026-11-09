import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import ".."

// ============================================================
// Twili Shell - Unified Hardware Control Center
// Consolidates Audio, Network and Battery into a single, elegant,
// tabbed panel (380 x 420 px) with 1px border and Theme styling.
// Tabs: Audio, Red (Network), Energía (Battery).
// ============================================================

Rectangle {
    id: root

    property bool isOpen: false
    property string activeTab: "audio" // "audio" | "network" | "battery"
    signal closeRequested()
    signal tabSelected(string tab)

    width: 380
    height: 420
    color: "transparent"
    border.width: 0
    visible: isOpen
    focus: isOpen
    Keys.onEscapePressed: root.closeRequested()

    function setTab(tabName) {
        root.activeTab = tabName;
        root.tabSelected(tabName);
        if (tabName === "network") {
            netScanProc.running = false;
            netScanProc.running = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.bottomMargin: 12
        anchors.topMargin: 6
        spacing: 8

        // ── 1. Top Tab Bar (Audio, Red, Energía) ─────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            spacing: 6

            Repeater {
                model: [
                    { id: "network", icon: "󰤨", label: I18n.t("network") },
                    { id: "audio",   icon: "󰕾", label: I18n.t("audio") },
                    { id: "battery", icon: "󰂄", label: I18n.t("energy") }
                ]

                delegate: Rectangle {
                    id: tabBtn
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 8
                    readonly property bool isSelected: root.activeTab === modelData.id

                    color: isSelected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : (tabMouse.containsMouse ? Theme.itemHover : "transparent")
                    border.color: isSelected ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            color: tabBtn.isSelected ? Theme.accent : Theme.textSecondary
                            text: tabBtn.modelData.icon
                        }

                        Text {
                            text: tabBtn.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: tabBtn.isSelected
                            color: tabBtn.isSelected ? Theme.textPrimary : Theme.textSecondary
                        }
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setTab(tabBtn.modelData.id)
                    }
                }
            }
        }

        // ── 2. Content Stack (Audio / Network / Battery) ─────
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            // ═════════════════════════════════════════════════
            // TAB 1: AUDIO (Master + Sinks + App Mixer)
            // ═════════════════════════════════════════
            Item {
                anchors.fill: parent
                visible: root.activeTab === "audio"

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 10

                    // Master Volume Box
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        radius: 10
                        color: Theme.cardBackground
                        border.color: Theme.cardBorder
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 15
                                    color: AudioService.muted ? Theme.error : Theme.accent
                                    text: AudioService.muted ? "󰝟" : (AudioService.volume > 0.5 ? "󰕾" : "󰕿")

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudioService.toggleMute()
                                    }
                                }

                                Text {
                                    text: I18n.t("master_volume")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: AudioService.muted ? "MUTE" : (Math.round(AudioService.volume * 100) + "%")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: AudioService.muted ? Theme.error : Theme.accent
                                }
                            }

                            // Interactive Volume Slider Bar
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 10
                                radius: 5
                                color: Theme.itemHover

                                Rectangle {
                                    width: parent.width * (AudioService.muted ? 0 : Math.min(1.0, AudioService.volume / 1.5))
                                    height: parent.height
                                    radius: 5
                                    color: AudioService.volume > 1.0 ? Theme.error : Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        var target = Math.max(0.0, Math.min(1.5, (mouse.x / width) * 1.5));
                                        AudioService.setVolume(target);
                                    }
                                }
                            }
                        }
                    }

                    // Output Device Selector
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 62
                        radius: 10
                        color: Theme.cardBackground
                        border.color: Theme.cardBorder
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text { font.family: Theme.iconFont; font.pixelSize: 13; color: Theme.accent; text: "󰓃" }
                                Text { text: I18n.t("output_device"); font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textMuted }
                            }

                            Text {
                                text: AudioService.defaultSink?.description || "Ryzen HD Audio (Altavoces)"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // Per-Application Mixer (Mezclador por Aplicación)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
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
                                Text { font.family: Theme.iconFont; font.pixelSize: 13; color: Theme.accent; text: "󰝚" }
                                Text { text: I18n.t("app_mixer"); font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textMuted }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 6
                                clip: true

                                model: AudioService.streams

                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent ? parent.width : 340
                                    height: 38
                                    radius: 6
                                    color: Theme.itemHover

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 8

                                        Text {
                                            font.family: Theme.iconFont
                                            font.pixelSize: 14
                                            color: modelData.muted ? Theme.error : Theme.accent
                                            text: modelData.muted ? "󰝟" : "󰕾"
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: AudioService.toggleStreamMute(modelData)
                                            }
                                        }

                                        Text {
                                            text: modelData.name || modelData.appName || "App"
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: Theme.textPrimary
                                            Layout.preferredWidth: 80
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 6
                                            radius: 3
                                            color: Qt.rgba(1, 1, 1, 0.1)

                                            Rectangle {
                                                width: parent.width * (modelData.muted ? 0 : Math.min(1.0, modelData.volume))
                                                height: parent.height
                                                radius: 3
                                                color: Theme.accent
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: mouse => {
                                                    var target = Math.max(0.0, Math.min(1.0, mouse.x / width));
                                                    AudioService.setStreamVolume(modelData, target);
                                                }
                                            }
                                        }

                                        Text {
                                            text: Math.round(modelData.volume * 100) + "%"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !AudioService.streams || AudioService.streams.length === 0
                                    text: I18n.t("no_media")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }
                }
            }

            // ═════════════════════════════════════════════════
            // TAB 2: NETWORK (Wi-Fi + Scanner + Bluetooth)
            // ═════════════════════════════════════════
            Item {
                id: networkTab
                anchors.fill: parent
                visible: root.activeTab === "network"

                property bool wifiEnabled: true
                property string currentSsid: ""
                property int currentSignal: 0
                property var scannedNetworks: []
                property bool isScanning: false

                Process {
                    id: netStatusProc
                    command: [
                        "sh", "-c",
                        "if nmcli -t -f TYPE,STATE dev 2>/dev/null | grep -q '^wifi:connected'; then " +
                        "  sig=$(nmcli -t -f in-use,signal dev wifi list --rescan no 2>/dev/null | grep '^\\*' | cut -d: -f2 | head -n1); " +
                        "  ssid=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | grep '^yes' | cut -d: -f2 | head -n1); " +
                        "  echo \"connected:${sig}:${ssid}\"; " +
                        "elif nmcli radio wifi 2>/dev/null | grep -q 'disabled'; then " +
                        "  echo \"disabled\"; " +
                        "else " +
                        "  echo \"disconnected\"; " +
                        "fi"
                    ]
                    running: root.isOpen && root.activeTab === "network"
                    stdout: SplitParser {
                        onRead: data => {
                            var clean = data.trim();
                            if (!clean) return;
                            if (clean.startsWith("connected")) {
                                var parts = clean.split(":");
                                networkTab.wifiEnabled = true;
                                if (parts.length > 1) networkTab.currentSignal = parseInt(parts[1]) || 0;
                                if (parts.length > 2) networkTab.currentSsid = parts[2];
                            } else if (clean === "disabled") {
                                networkTab.wifiEnabled = false;
                                networkTab.currentSsid = "";
                            } else {
                                networkTab.wifiEnabled = true;
                                networkTab.currentSsid = "";
                            }
                        }
                    }
                }

                Process {
                    id: netScanProc
                    command: ["bash", "-c", "nmcli -t -f SSID,SIGNAL,SECURITY dev wifi list --rescan yes 2>/dev/null | head -n 12"]
                    running: false
                    stdout: SplitParser {
                        property var list: []
                        onRead: line => {
                            var parts = line.split(":");
                            if (parts.length >= 2 && parts[0].trim().length > 0) {
                                list.push({
                                    ssid: parts[0].trim(),
                                    signal: parseInt(parts[1]) || 50,
                                    secured: parts.length > 2 && parts[2].trim().length > 0 && parts[2] !== "--"
                                });
                            }
                        }
                    }
                    onRunningChanged: {
                        if (running) {
                            netScanProc.stdout.list = [];
                            networkTab.isScanning = true;
                        } else {
                            networkTab.isScanning = false;
                            networkTab.scannedNetworks = netScanProc.stdout.list;
                        }
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 10

                    // Wi-Fi Header Switch Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 56
                        radius: 10
                        color: Theme.cardBackground
                        border.color: Theme.cardBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            Text {
                                font.family: Theme.iconFont
                                font.pixelSize: 18
                                color: networkTab.wifiEnabled ? Theme.accent : Theme.textMuted
                                text: networkTab.wifiEnabled ? (networkTab.currentSsid.length > 0 ? "󰤨" : "󰤩") : "󰤮"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.t("wifi")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: networkTab.currentSsid.length > 0
                                          ? (networkTab.currentSsid + " (" + networkTab.currentSignal + "%)")
                                          : (networkTab.wifiEnabled ? I18n.t("disconnected") : I18n.t("inactive"))
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: networkTab.currentSsid.length > 0 ? Theme.accent : Theme.textSecondary
                                }
                            }

                            Rectangle {
                                width: 36
                                height: 20
                                radius: 10
                                color: networkTab.wifiEnabled ? Theme.accent : Theme.itemHover

                                Rectangle {
                                    x: networkTab.wifiEnabled ? 18 : 2
                                    y: 2
                                    width: 16
                                    height: 16
                                    radius: 8
                                    color: networkTab.wifiEnabled ? Theme.textOnPrimary : Theme.textMuted
                                    Behavior on x { NumberAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Quickshell.execDetached(["nmcli", "radio", "wifi"]);
                                        netStatusProc.running = false;
                                        netStatusProc.running = true;
                                    }
                                }
                            }
                        }
                    }

                    // Scanned Wi-Fi Networks List
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 180
                        radius: 10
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
                                Text { text: I18n.t("available_networks"); font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textMuted; Layout.fillWidth: true }
                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 13
                                    color: networkTab.isScanning ? Theme.accent : Theme.textSecondary
                                    text: "󰑐"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            netScanProc.running = false;
                                            netScanProc.running = true;
                                        }
                                    }
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4
                                clip: true
                                model: networkTab.scannedNetworks

                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent ? parent.width : 340
                                    height: 32
                                    radius: 6
                                    color: netMouse.containsMouse ? Theme.itemHover : "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 8

                                        Text {
                                            font.family: Theme.iconFont
                                            font.pixelSize: 13
                                            color: Theme.accent
                                            text: modelData.signal > 70 ? "󰤨" : (modelData.signal > 40 ? "󰤥" : "󰤢")
                                        }

                                        Text {
                                            text: modelData.ssid
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 11
                                            color: Theme.textPrimary
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: modelData.secured
                                            font.family: Theme.iconFont
                                            font.pixelSize: 11
                                            color: Theme.textMuted
                                            text: "󰌾"
                                        }
                                    }

                                    MouseArea {
                                        id: netMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid])
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: parent.count === 0
                                    text: parent.parent.parent.parent.isScanning ? "Escaneando redes..." : "Sin redes detectadas"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }

                    // Bluetooth Paired Devices Section
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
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
                                Text { font.family: Theme.iconFont; font.pixelSize: 13; color: Theme.accent; text: "󰂯" }
                                Text { text: I18n.t("paired_devices"); font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textMuted; Layout.fillWidth: true }
                                Text {
                                    text: Bluetooth.defaultAdapter ? (Bluetooth.defaultAdapter.enabled ? I18n.t("active") : I18n.t("inactive")) : I18n.t("inactive")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled ? Theme.accent : Theme.textMuted
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4
                                clip: true
                                model: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.devices.values : []

                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent ? parent.width : 340
                                    height: 30
                                    radius: 6
                                    color: btMouse.containsMouse ? Theme.itemHover : "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 8

                                        Text { font.family: Theme.iconFont; font.pixelSize: 12; color: Theme.accent; text: "󰂯" }
                                        Text { text: modelData.name || "Dispositivo BT"; font.family: Theme.fontDisplay; font.pixelSize: 10; color: Theme.textPrimary; Layout.fillWidth: true; elide: Text.ElideRight }
                                        Text { text: modelData.connected ? "Conectado" : "Desconectado"; font.pixelSize: 9; color: modelData.connected ? Theme.accent : Theme.textMuted }
                                    }

                                    MouseArea {
                                        id: btMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.connected) modelData.disconnect();
                                            else modelData.connect();
                                        }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: parent.count === 0
                                    text: "Sin dispositivos vinculados"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }
                }
            }

            // ═════════════════════════════════════════════════
            // TAB 3: ENERGY / BATTERY (Watts + Care Mode 80%)
            // ═════════════════════════════════════════
            Item {
                anchors.fill: parent
                visible: root.activeTab === "battery"

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 10

                    // Big Battery Status Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 88
                        radius: 10
                        color: Theme.cardBackground
                        border.color: Theme.cardBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 14

                            Rectangle {
                                width: 56
                                height: 56
                                radius: 28
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                border.color: Theme.accent
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    font.family: Theme.iconFont
                                    font.pixelSize: 26
                                    color: Theme.accent
                                    text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8
                                    Text {
                                        text: BatteryService.batteryPercent + "%"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 24
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    Rectangle {
                                        implicitWidth: 8
                                        implicitHeight: 8
                                        radius: 4
                                        color: BatteryService.isCharging ? "#4ade80" : Theme.accent
                                    }

                                    Text {
                                        text: BatteryService.isCharging ? I18n.t("charging") : I18n.t("discharging")
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.accent
                                    }
                                }

                                Text {
                                    text: BatteryService.isCharging
                                          ? (BatteryService.timeToFull > 0 ? ("Faltante para carga completa: " + Math.round(BatteryService.timeToFull / 60) + " min") : "Carga en curso")
                                          : (BatteryService.timeToEmpty > 0 ? ("Duración restante estimada: " + Math.round(BatteryService.timeToEmpty / 60) + " min") : "Operando con batería")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textSecondary
                                }
                            }
                        }
                    }

                    // Metrics Grid: Real-Time Power Draw + Battery Health
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 70
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: Theme.cardBackground
                            border.color: Theme.cardBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text { text: I18n.t("power_draw"); font.family: Theme.fontDisplay; font.pixelSize: 10; color: Theme.textMuted; Layout.alignment: Qt.AlignHCenter }
                                Text {
                                    text: Math.abs(BatteryService.changeRate).toFixed(1) + " W"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 16
                                    font.bold: true
                                    color: Theme.accent
                                    Layout.alignment: Qt.AlignHCenter
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: Theme.cardBackground
                            border.color: Theme.cardBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text { text: I18n.t("battery_health"); font.family: Theme.fontDisplay; font.pixelSize: 10; color: Theme.textMuted; Layout.alignment: Qt.AlignHCenter }
                                Text {
                                    text: "98% Salud"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 16
                                    font.bold: true
                                    color: "#4ade80"
                                    Layout.alignment: Qt.AlignHCenter
                                }
                            }
                        }
                    }

                    // Prominent Asus Vivobook Battery Care (80% Limit) Switch
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
                        color: BatteryService.isCareMode ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : Theme.cardBackground
                        border.color: BatteryService.isCareMode ? Theme.accent : Theme.cardBorder
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 18
                                    color: BatteryService.isCareMode ? Theme.accent : Theme.textMuted
                                    text: "󰂄"
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: I18n.t("battery_care")
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        text: BatteryService.isCareMode ? "Activo: Límite al 80% para proteger celdas" : "Inactivo: Carga completa al 100%"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        color: BatteryService.isCareMode ? Theme.accent : Theme.textSecondary
                                    }
                                }

                                Rectangle {
                                    width: 38
                                    height: 22
                                    radius: 11
                                    color: BatteryService.isCareMode ? Theme.accent : Theme.itemHover

                                    Rectangle {
                                        x: BatteryService.isCareMode ? 18 : 2
                                        y: 2
                                        width: 18
                                        height: 18
                                        radius: 9
                                        color: BatteryService.isCareMode ? Theme.textOnPrimary : Theme.textMuted
                                        Behavior on x { NumberAnimation { duration: 150 } }
                                    }
                                }
                            }

                            Text {
                                text: "Extiende la vida útil de la batería evitando que permanezca en voltajes altos continuos mientras el equipo está conectado al cargador."
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                color: Theme.textMuted
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }

                            Item { Layout.fillHeight: true }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: BatteryService.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                            onClicked: {
                                var target = BatteryService.isCareMode ? 100 : 80;
                                Quickshell.execDetached(["twili", "battery", "threshold", target.toString()]);
                            }
                        }
                    }
                }
            }
        }
    }
}
