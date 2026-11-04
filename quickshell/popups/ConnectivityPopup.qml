import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import ".."

// ============================================================
// Twili Shell - Modular Connectivity Popup
// Connected directly to NetworkManager (nmcli) and BlueZ (Quickshell.Bluetooth).
// Width: 260px (strictly centered under the connectivity pill).
// No 'X' button: Dismissed via outside click, pill re-click, or Esc.
// ============================================================

Rectangle {
    id: root

    property bool isOpen: false
    signal closeRequested()

    // ── Wi-Fi State & Tracking ────────────────────────────────
    property bool wifiConnected: false
    property string wifiSsid: ""
    property int wifiSignal: 0
    property bool wifiEnabled: true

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
        running: root.isOpen
        stdout: SplitParser {
            onRead: data => {
                var clean = data.trim();
                if (!clean) return;
                if (clean.startsWith("connected")) {
                    root.wifiConnected = true;
                    root.wifiEnabled = true;
                    var parts = clean.split(":");
                    if (parts.length > 1 && parts[1].length > 0) {
                        var parsed = parseInt(parts[1]);
                        if (!isNaN(parsed) && parsed > 0) root.wifiSignal = parsed;
                    }
                    if (parts.length > 2 && parts[2].length > 0) {
                        root.wifiSsid = parts[2];
                    }
                } else if (clean === "disabled") {
                    root.wifiConnected = false;
                    root.wifiEnabled = false;
                    root.wifiSsid = "";
                } else if (clean === "disconnected") {
                    root.wifiConnected = false;
                    root.wifiEnabled = true;
                    root.wifiSsid = "";
                }
            }
        }
    }

    function toggleWifi(): void {
        var target = !root.wifiEnabled;
        root.wifiEnabled = target;
        if (!target) root.wifiConnected = false;
        Quickshell.execDetached(["nmcli", "radio", "wifi", target ? "on" : "off"]);
        netStatusProc.running = false;
        netStatusProc.running = true;
    }

    // ── Bluetooth State & Tracking ────────────────────────────
    readonly property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false

    function toggleBluetooth(): void {
        var target = !root.btEnabled;
        if (Bluetooth.defaultAdapter) {
            Bluetooth.defaultAdapter.enabled = target;
        }
        Quickshell.execDetached(["bluetoothctl", "power", target ? "on" : "off"]);
    }

    readonly property var connectedBtDevice: {
        if (!Bluetooth.devices) return null;
        for (var i = 0; i < Bluetooth.devices.values.length; i++) {
            var d = Bluetooth.devices.values[i];
            if (d.connected) return d;
        }
        return null;
    }

    width: 260
    implicitHeight: col.implicitHeight + 24
    color: "transparent"
    border.width: 0

    visible: isOpen

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // Header (Click to collapse island)
        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    text: "󰤨"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.accent
                }

                Text {
                    text: "Conectividad"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeRequested()
            }
        }

        // Wi-Fi Section
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 64
            radius: 10
            color: root.wifiConnected ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12) : Theme.itemHover
            border.color: root.wifiConnected ? Theme.primary : Theme.outline
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Text {
                    text: !root.wifiEnabled ? "󰤮" : (root.wifiConnected ? "󰤨" : "󰤥")
                    font.family: Theme.fontIcons
                    font.pixelSize: 20
                    color: root.wifiConnected ? Theme.primary : Theme.textMuted
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Wi-Fi"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: !root.wifiEnabled ? "Desactivado" : (root.wifiConnected ? (root.wifiSsid ? (root.wifiSsid + " (" + root.wifiSignal + "%)") : ("Conectado (" + root.wifiSignal + "%)")) : "Desconectado")
                        font.pixelSize: 10
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 18
                    radius: 9
                    color: root.wifiEnabled ? Theme.primary : Theme.outline

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: root.wifiEnabled ? 16 : 2
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.background
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleWifi()
                    }
                }
            }
        }

        // Bluetooth Section
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 64
            radius: 10
            color: root.btEnabled ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12) : Theme.itemHover
            border.color: root.btEnabled ? Theme.primary : Theme.outline
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Text {
                    text: "󰂯"
                    font.family: Theme.fontIcons
                    font.pixelSize: 20
                    color: root.btEnabled ? Theme.primary : Theme.textMuted
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Bluetooth"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: !root.btEnabled ? "Apagado" : (root.connectedBtDevice ? ((root.connectedBtDevice.name || "Dispositivo") + ((root.connectedBtDevice.batteryPercentage > 0) ? (" • " + root.connectedBtDevice.batteryPercentage + "%") : "")) : "Activado (sin conex.)")
                        font.pixelSize: 10
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 18
                    radius: 9
                    color: root.btEnabled ? Theme.primary : Theme.outline

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: root.btEnabled ? 16 : 2
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.background
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleBluetooth()
                    }
                }
            }
        }
    }
}
