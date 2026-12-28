import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../components"

// ============================================================
// Twili Shell - HotspotTab
// Complete Hotspot (AP) Management:
// - Direct Start / Stop switch (no ambiguous power buttons)
// - Real-time status, active clients, and network flow
// - In-place configuration: SSID, WPA2 password, 2.4/5GHz band
// - Client discovery via ip neigh
// ============================================================

Item {
    id: root

    property string _ssid:      "Twili-Hotspot"
    property string _password:  ""
    property string _band:      "bg"        // "bg" (2.4GHz) or "a" (5GHz)
    property bool   _showPass:  false
    property bool   _dirty:     false
    property bool   _hotspotActive: false
    property var    _clients:   []
    property bool   _busy:      false

    readonly property string _cfgPath:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/hotspot.json"

    // ── Load & Save Config ────────────────────────────────────
    Process {
        id: loadProc
        command: [
            "bash", "-c",
            "CFG=\"$1\"; mkdir -p \"$(dirname \"$CFG\")\"; " +
            "PASS=\"\"; [ -f \"$CFG\" ] && PASS=$(jq -r '.password // empty' \"$CFG\" 2>/dev/null || true); " +
            "if [ ! -f \"$CFG\" ] || [ -z \"$PASS\" ] || [ \"$PASS\" = \"twili1234\" ]; then " +
            "  NEWPASS=$(head -c 9 /dev/urandom | base64 | tr '+/' 'xy'); " +
            "  SSID=\"Twili-Hotspot\"; BAND=\"bg\"; " +
            "  if [ -f \"$CFG\" ] && command -v jq >/dev/null 2>&1; then " +
            "    SSID=$(jq -r '.ssid // \"Twili-Hotspot\"' \"$CFG\" 2>/dev/null || echo Twili-Hotspot); " +
            "    BAND=$(jq -r '.band // \"bg\"' \"$CFG\" 2>/dev/null || echo bg); " +
            "  fi; " +
            "  (umask 077; jq -n --arg s \"$SSID\" --arg p \"$NEWPASS\" --arg b \"$BAND\" '{ssid:$s,password:$p,band:$b}' > \"$CFG\"); " +
            "  chmod 600 \"$CFG\"; " +
            "fi; cat \"$CFG\"",
            "--", root._cfgPath
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") return;
                try {
                    var o = JSON.parse(text);
                    if (o.ssid)     root._ssid     = o.ssid;
                    if (o.password) root._password = o.password;
                    if (o.band)     root._band     = o.band;
                } catch(e) {}
            }
        }
    }

    Process {
        id: saveProc
        command: []
        running: false
        onRunningChanged: if (!running) root._dirty = false
    }

    function _saveConfig() {
        var j = JSON.stringify({ ssid: root._ssid, password: root._password, band: root._band });
        saveProc.command = [
            "bash", "-c",
            "printf '%s' '" + j.replace(/'/g, "'\\''") + "' > '" + root._cfgPath + "'"
        ];
        saveProc.running = false;
        saveProc.running = true;
    }

    // ── Hotspot Status Watcher ────────────────────────────────
    Process {
        id: statusProc
        command: ["bash", Quickshell.shellPath("scripts/hotspot.sh"), "status"]
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                var clean = line.trim();
                if (!clean) return;
                if (clean === "active") {
                    root._hotspotActive = true;
                    ShellState.hotspot = true;
                    root._clients = [];
                } else if (clean === "inactive") {
                    root._hotspotActive = false;
                    ShellState.hotspot = false;
                    root._clients = [];
                } else if (root._hotspotActive) {
                    // Parse client line (e.g. "192.168.1.50 dev wlp1s0 lladdr 12:34:56:78:90:ab REACHABLE")
                    var parts = clean.split(/\s+/);
                    if (parts.length >= 5) {
                        var ip = parts[0];
                        var mac = parts[4];
                        var cls = root._clients.slice();
                        cls.push({ ip: ip, mac: mac });
                        root._clients = cls;
                    }
                }
            }
        }
    }

    // ── Start / Stop Action Process ───────────────────────────
    Process {
        id: actionProc
        command: []
        running: false
        onExited: function(code, status) {
            root._busy = false;
            statusProc.running = true;
        }
    }

    function _toggleHotspot(enable) {
        if (root._busy) return;
        root._busy = true;

        if (enable) {
            _saveConfig();
            actionProc.command = [
                "bash", Quickshell.shellPath("scripts/hotspot.sh"),
                "start", root._ssid, root._password, root._band
            ];
            actionProc.running = false;
            actionProc.running = true;
            root._hotspotActive = true;
        } else {
            actionProc.command = ["bash", Quickshell.shellPath("scripts/hotspot.sh"), "stop"];
            actionProc.running = false;
            actionProc.running = true;
            root._hotspotActive = false;
        }
    }

    onVisibleChanged: {
        if (root.visible) {
            loadProc.running = true;
            statusProc.running = true;
        }
    }

    Component.onCompleted: {
        loadProc.running = true;
        statusProc.running = true;
    }

    // ── Main Layout ───────────────────────────────────────────
    Column {
        anchors.fill: parent
        spacing: 14

        // ── Header (Title + Switch) ───────────────────────────
        Item {
            width: parent.width
            height: 40

            Column {
                anchors {
                    left: parent.left
                    leftMargin: 2
                    verticalCenter: parent.verticalCenter
                }
                spacing: 2

                Text {
                    text: I18n.lang === "es" ? "Punto de acceso (Hotspot)" : "Hotspot"
                    font.pixelSize: Theme.fsTitle
                    font.weight: Font.Bold
                    color: Theme.text
                }

                Text {
                    text: root._hotspotActive
                        ? ((I18n.lang === "es" ? "Activo • " : "Active • ") + root._ssid)
                        : (I18n.lang === "es" ? "Compartir conexión Wi-Fi" : "Share Wi-Fi connection")
                    font.pixelSize: Theme.fsCaption
                    color: root._hotspotActive ? Theme.active : Theme.textSecondary
                }
            }

            // Modern Switch Toggle
            Switch {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                checked: root._hotspotActive
                enabled: !root._busy
                onToggled: function(next) { root._toggleHotspot(next) }
            }
        }

        // ── Scrollable Body ───────────────────────────────────
        Flickable {
            width: parent.width
            height: parent.height - 54
            contentWidth: width
            contentHeight: bodyCol.implicitHeight + 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: bodyCol
                width: parent.width
                spacing: 14

                // ── 1. Live Status Card ───────────────────────
                Rectangle {
                    width: parent.width
                    height: statusCardCol.implicitHeight + 24
                    radius: Theme.cornerRadius
                    color: root._hotspotActive
                           ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.10)
                           : Theme.itemHover
                    border.color: root._hotspotActive
                                  ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.35)
                                  : Theme.itemHover
                    border.width: 0

                    Column {
                        id: statusCardCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 14
                        }
                        spacing: 12

                        Item {
                            width: parent.width
                            height: 24

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰀃"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 18
                                    color: root._hotspotActive ? Theme.active : Theme.textMuted
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root._hotspotActive
                                        ? (I18n.lang === "es" ? "Zona Wi-Fi en emisión" : "Hotspot broadcasting")
                                        : (I18n.lang === "es" ? "Zona Wi-Fi apagada" : "Hotspot off")
                                    font.pixelSize: Theme.fsBody
                                    font.weight: Font.Bold
                                    color: Theme.text
                                }
                            }

                            Item { width: 1; height: 1 }

                            Rectangle {
                                anchors {
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                }
                                height: 20
                                width: badgeText.implicitWidth + 14
                                radius: height / 2
                                color: root._hotspotActive
                                       ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20)
                                       : Theme.itemHover

                                Text {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: root._hotspotActive
                                        ? (I18n.lang === "es" ? "EMITIENDO" : "LIVE")
                                        : (I18n.lang === "es" ? "INACTIVO" : "OFF")
                                    font.pixelSize: Theme.fsCaption
                                    font.weight: Font.Bold
                                    color: root._hotspotActive ? Theme.active : Theme.textMuted
                                }
                            }
                        }

                        // Info row when active
                        Row {
                            width: parent.width
                            spacing: 16

                            Column {
                                spacing: 2
                                Text { text: I18n.lang === "es" ? "Nombre de red:" : "Network name:"; font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; color: Theme.textMuted }
                                Text { text: root._ssid; font.pixelSize: Theme.fsLabel; font.weight: Font.Medium; color: Theme.text }
                            }

                            Column {
                                spacing: 2
                                Text { text: I18n.lang === "es" ? "Dispositivos conectados:" : "Connected devices:"; font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; color: Theme.textMuted }
                                Text { text: root._clients.length + (I18n.lang === "es" ? " dispositivos" : " devices"); font.pixelSize: Theme.fsLabel; font.weight: Font.Medium; color: root._hotspotActive ? Theme.active : Theme.text }
                            }
                        }
                    }
                }

                // ── 2. Configuration Card ─────────────────────
                Rectangle {
                    width: parent.width
                    height: cfgCol.implicitHeight + 28
                    radius: Theme.cornerRadius
                    color: Theme.itemHover
                    border.color: Theme.cardBorder
                    border.width: 0

                    Column {
                        id: cfgCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 14
                        }
                        spacing: 12

                        Text {
                            text: I18n.lang === "es" ? "CONFIGURACIÓN DEL PUNTO DE ACCESO" : "HOTSPOT SETTINGS"
                            font.pixelSize: Theme.fsCaption
                            font.weight: Font.Bold
                            font.letterSpacing: 1.0
                            color: Theme.textMuted
                        }

                        // SSID Input
                        Column {
                            width: parent.width
                            spacing: 4

                            Text {
                                text: I18n.lang === "es" ? "Nombre de red (SSID)" : "Network name (SSID)"
                                font.pixelSize: Theme.fsCaption
                                font.weight: Font.Medium
                                color: Theme.textSecondary
                            }

                            Rectangle {
                                width: parent.width
                                height: 34
                                radius: Theme.radiusM
                                color: ssidInput.activeFocus ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.10) : Theme.itemHover
                                border.color: ssidInput.activeFocus ? Theme.active : Theme.cardBorder
                                border.width: 1

                                TextInput {
                                    id: ssidInput
                                    anchors {
                                        fill: parent
                                        leftMargin: 10
                                        rightMargin: 10
                                    }
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.pixelSize: Theme.fsLabel
                                    color: Theme.text
                                    text: root._ssid
                                    onTextChanged: {
                                        root._ssid = text;
                                        root._dirty = true;
                                    }
                                }
                            }
                        }

                        // Password Input
                        Column {
                            width: parent.width
                            spacing: 4

                            Text {
                                text: I18n.lang === "es" ? "Contraseña (mínimo 8 caracteres WPA2)" : "Password (minimum 8 WPA2 characters)"
                                font.pixelSize: Theme.fsCaption
                                font.weight: Font.Medium
                                color: Theme.textSecondary
                            }

                            Rectangle {
                                width: parent.width
                                height: 34
                                radius: Theme.radiusM
                                color: passInput.activeFocus ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.10) : Theme.itemHover
                                border.color: passInput.activeFocus ? Theme.active : Theme.cardBorder
                                border.width: 1

                                TextInput {
                                    id: passInput
                                    anchors {
                                        fill: parent
                                        leftMargin: 10
                                        rightMargin: 36
                                    }
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.pixelSize: Theme.fsLabel
                                    color: Theme.text
                                    echoMode: root._showPass ? TextInput.Normal : TextInput.Password
                                    text: root._password
                                    onTextChanged: {
                                        root._password = text;
                                        root._dirty = true;
                                    }
                                }

                                // Eye Button
                                Text {
                                    anchors {
                                        right: parent.right
                                        rightMargin: 10
                                        verticalCenter: parent.verticalCenter
                                    }
                                    text: root._showPass ? "󰈈" : "󰈉"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 14
                                    color: root._showPass ? Theme.active : Theme.textMuted

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root._showPass = !root._showPass
                                    }
                                }
                            }
                        }

                        // Band Selector (2.4 GHz vs 5 GHz)
                        Row {
                            width: parent.width
                            height: 32
                            spacing: 8

                            Rectangle {
                                width: (parent.width - 8) / 2
                                height: 32
                                radius: Theme.radiusM
                                color: root._band === "bg" ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20) : Theme.itemHover
                                border.color: root._band === "bg" ? Theme.active : Theme.cardBorder
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: I18n.lang === "es" ? "2.4 GHz (Mayor alcance)" : "2.4 GHz (Longer range)"
                                    font.pixelSize: Theme.fsCaption
                                    font.weight: root._band === "bg" ? Font.Bold : Font.Normal
                                    color: Theme.textPrimary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root._band = "bg";
                                        root._dirty = true;
                                    }
                                }
                            }

                            Rectangle {
                                width: (parent.width - 8) / 2
                                height: 32
                                radius: Theme.radiusM
                                color: root._band === "a" ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20) : Theme.itemHover
                                border.color: root._band === "a" ? Theme.active : Theme.cardBorder
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: I18n.lang === "es" ? "5 GHz (Mayor velocidad)" : "5 GHz (Faster speed)"
                                    font.pixelSize: Theme.fsCaption
                                    font.weight: root._band === "a" ? Font.Bold : Font.Normal
                                    color: root._band === "a" ? Theme.active : Theme.text
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root._band = "a";
                                        root._dirty = true;
                                    }
                                }
                            }
                        }

                        // Save Button
                        Rectangle {
                            visible: root._dirty
                            width: parent.width
                            height: 34
                            radius: Theme.radiusM
                            color: Theme.active

                            Text {
                                anchors.centerIn: parent
                                text: root._hotspotActive
                                    ? (I18n.lang === "es" ? "Guardar y reiniciar emisión" : "Save and restart hotspot")
                                    : (I18n.lang === "es" ? "Guardar configuración" : "Save settings")
                                font.pixelSize: Theme.fsCaption
                                font.weight: Font.Bold
                                color: Theme.background
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    _saveConfig();
                                    if (root._hotspotActive) {
                                        _toggleHotspot(false);
                                        _toggleHotspot(true);
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 3. Connected Clients List ─────────────────
                Column {
                    width: parent.width
                    visible: root._hotspotActive && root._clients.length > 0
                    spacing: 8

                    Text {
                        text: (I18n.lang === "es" ? "DISPOSITIVOS CONECTADOS (" : "CONNECTED DEVICES (") + root._clients.length + ")"
                        font.pixelSize: Theme.fsCaption
                        font.weight: Font.Bold
                        font.letterSpacing: 1.0
                        color: Theme.textMuted
                    }

                    Repeater {
                        model: root._clients
                        delegate: Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 42
                            radius: Theme.radiusM
                            color: Theme.itemHover
                            border.color: Theme.cardBorder
                            border.width: 0

                            Row {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    margins: 12
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 10

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰌢"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 16
                                    color: Theme.active
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Text {
                                        text: modelData.ip
                                        font.pixelSize: Theme.fsLabel
                                        font.weight: Font.Medium
                                        color: Theme.text
                                    }

                                    Text {
                                        text: modelData.mac
                                        font.pixelSize: Theme.fsCaption
                                        color: Theme.textMuted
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
