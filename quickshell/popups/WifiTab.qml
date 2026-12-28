import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../components"

// ============================================================
// Twili Shell - WifiTab
// Rich Wi-Fi Management:
// - Radio On/Off switch (no ambiguous power buttons)
// - Real-time network scanning and connection
// - Detailed connection card: IP, Gateway, DNS, Freq, Bitrate, Security
// - Inline password entry with show/hide toggle
// - Disconnect and Forget network actions
// ============================================================

Item {
    id: root

    property var    _networks:      []
    property var    _needsPassword: ({})
    property bool   _scanning:      false
    property bool   _wifiEnabled:   true
    property string _connectingTo:  ""
    property string _forgetSsid:    ""
    property string _expandSsid:    ""

    // Detailed metrics for active connection
    property string _ip:       "—"
    property string _gw:       "—"
    property string _dns:      "—"
    property string _freqRate: "—"
    property string _security: "—"

    readonly property var _current: {
        for (var i = 0; i < _networks.length; i++)
            if (_networks[i].inUse) return _networks[i]
        return null
    }

    readonly property var _available: {
        var r = []
        for (var i = 0; i < _networks.length; i++)
            if (!_networks[i].inUse) r.push(_networks[i])
        return r
    }

    onVisibleChanged: {
        if (root.visible) {
            root._forgetSsid    = ""
            root._expandSsid    = ""
            root._connectingTo  = ""
            root._needsPassword = ({})
            root._checkRadio()
            root._scan(false)
            root._refreshDetails()
        }
    }

    on_CurrentChanged: {
        if (root._current) root._refreshDetails();
    }

    // ── Processes ─────────────────────────────────────────────

    function _refreshDetails() {
        detailsProc.running = false;
        detailsProc.running = true;
    }

    // Fetch IP, Gateway, DNS, Freq, and Rate for connected Wi-Fi
    Process {
        id: detailsProc
        command: [
            "bash", "-c",
            "dev=$(LC_ALL=C nmcli -t -f DEVICE,TYPE dev 2>/dev/null | grep ':wifi$' | head -n1 | cut -d: -f1); " +
            "if [ -n \"$dev\" ]; then " +
            "  ip=$(nmcli -t -f IP4.ADDRESS dev show \"$dev\" 2>/dev/null | head -n1 | cut -d: -f2); " +
            "  gw=$(nmcli -t -f IP4.GATEWAY dev show \"$dev\" 2>/dev/null | head -n1 | cut -d: -f2); " +
            "  dns=$(nmcli -t -f IP4.DNS dev show \"$dev\" 2>/dev/null | head -n1 | cut -d: -f2); " +
            "  wifi_info=$(nmcli -t -f IN-USE,FREQ,RATE,SECURITY dev wifi 2>/dev/null | grep '^\\*' | head -n1); " +
            "  echo \"${ip}|${gw}|${dns}|${wifi_info}\"; " +
            "fi"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var line = text.trim();
                var parts = line.split("|");
                if (parts.length >= 4) {
                    root._ip  = parts[0] ? parts[0].replace(/\/.*$/, "") : "—";
                    root._gw  = parts[1] || "—";
                    root._dns = parts[2] || "—";
                    var wParts = parts[3].split(":");
                    if (wParts.length >= 2) {
                        var freq = wParts[1] ? (parseInt(wParts[1]) > 4000 ? "5 GHz" : "2.4 GHz") : "";
                        var rate = (wParts.length >= 3 && wParts[2]) ? wParts[2] : "";
                        root._freqRate = (freq !== "" ? freq + (rate !== "" ? " • " + rate : "") : rate);
                        if (wParts.length >= 4 && wParts[3]) {
                            root._security = wParts[3];
                        }
                    }
                }
            }
        }
    }

    Process {
        id: scanProc
        command: []
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                var t = line.trim()
                if (t === "") return
                var lastC = t.lastIndexOf(":")
                if (lastC < 0) return
                var security  = t.substring(lastC + 1)
                var t2        = t.substring(0, lastC)
                var secC      = t2.lastIndexOf(":")
                if (secC < 0) return
                var signalStr = t2.substring(secC + 1)
                var t3        = t2.substring(0, secC)
                var firstC    = t3.indexOf(":")
                if (firstC < 0) return
                var inUseStr  = t3.substring(0, firstC)
                var ssid      = t3.substring(firstC + 1).replace(/\\:/g, ":")
                if (ssid === "" || ssid === "--") return
                var inUse   = inUseStr.trim() === "*"
                var signal  = parseInt(signalStr.trim()) || 0
                var secured = security.trim() !== "" && security.trim() !== "--"
                var nets = root._networks.slice()
                var found = false
                for (var i = 0; i < nets.length; i++) {
                    if (nets[i].ssid === ssid) {
                        if (inUse || signal > nets[i].signal)
                            nets[i] = { ssid: ssid, signal: signal, secured: secured, inUse: inUse }
                        found = true; break
                    }
                }
                if (!found) nets.push({ ssid: ssid, signal: signal, secured: secured, inUse: inUse })
                root._networks = nets
                if (inUse) detailsProc.running = true
            }
        }
        onRunningChanged: if (!running) root._scanning = false
    }

    Process {
        id: connectProc
        command: []
        running: false
        property string _ssid: ""
        stderr: StdioCollector { id: connectStderr }
        onExited: function(code, status) {
            if (code === 0) {
                var np = Object.assign({}, root._needsPassword)
                delete np[connectProc._ssid]
                root._needsPassword = np
                root._expandSsid    = ""
            } else {
                var err = connectStderr.text.toLowerCase()
                if (err.indexOf("secret") >= 0 || err.indexOf("password") >= 0
                        || err.indexOf("no network") < 0) {
                    var np2 = Object.assign({}, root._needsPassword)
                    np2[connectProc._ssid] = true
                    root._needsPassword = np2
                    root._expandSsid    = connectProc._ssid
                }
            }
            root._connectingTo = ""
            root._scan(false)
            detailsProc.running = true
        }
    }

    Process {
        id: passProc
        command: []
        running: false
        onRunningChanged: if (!running) {
            root._connectingTo = ""
            root._expandSsid   = ""
            root._scan(false)
            detailsProc.running = true
        }
    }

    Process {
        id: actionProc
        command: []
        running: false
        onRunningChanged: if (!running) {
            root._connectingTo  = ""
            root._forgetSsid    = ""
            root._expandSsid    = ""
            root._needsPassword = ({})
            root._scan(false)
            detailsProc.running = true
        }
    }

    Process {
        id: radioProc
        command: []
        running: false
        onRunningChanged: if (!running) root._checkRadio()
    }

    Process {
        id: radioCheckProc
        command: ["bash", "-c", "LC_ALL=C nmcli radio wifi"]
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                root._wifiEnabled = line.trim() === "enabled";
                ShellState.wifiOn = root._wifiEnabled;
            }
        }
    }

    function _checkRadio() { radioCheckProc.running = false; radioCheckProc.running = true }

    function _setWifiEnabled(on) {
        root._wifiEnabled = on;
        ShellState.wifiOn = on;
        radioProc.command = ["bash", "-c", "nmcli radio wifi " + (on ? "on" : "off")];
        radioProc.running = false; radioProc.running = true;
    }

    function _scan(rescan) {
        if (_scanning || !root._wifiEnabled) return
        _scanning = true; _networks = rescan && _current ? [_current] : []
        scanProc.command = ["bash", "-c",
            "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list " +
            (rescan ? "--rescan yes" : "--rescan no") + " 2>/dev/null"]
        scanProc.running = false; scanProc.running = true
    }

    function _disconnect() {
        actionProc.command = ["bash", "-c",
            "nmcli con down \"$(LC_ALL=C nmcli -t -f NAME,TYPE con show --active" +
            " | grep ':802-11-wireless' | head -1 | cut -d: -f1)\" 2>/dev/null"]
        actionProc.running = false; actionProc.running = true
    }

    function _forget(ssid) {
        actionProc.running = false;
        _forgetSsid = "";
        actionProc.command = [
            "bash", "-c",
            "for uuid in $(LC_ALL=C nmcli -g UUID,TYPE connection show | awk -F: '$2==\"802-11-wireless\"{print $1}'); do " +
            "if [ \"$(nmcli -g 802-11-wireless.ssid connection show \"$uuid\" 2>/dev/null)\" = \"$1\" ]; then " +
            "nmcli connection delete \"$uuid\"; " +
            "fi; done",
            "--", ssid
        ];
        actionProc.running = true;
    }

    function _connectFirst(ssid) {
        _connectingTo = ssid; _expandSsid = ""
        connectProc._ssid = ssid
        connectProc.command = ["bash", "-c",
            "nmcli con up id \"$1\" || nmcli dev wifi connect \"$1\"", "--", ssid]
        connectProc.running = false; connectProc.running = true
    }

    function _connectWithPassword(ssid, password) {
        _connectingTo = ssid; _expandSsid = ""
        var np = Object.assign({}, root._needsPassword)
        delete np[ssid]
        root._needsPassword = np
        passProc.command = ["nmcli", "dev", "wifi", "connect", ssid, "password", password]
        passProc.running = false; passProc.running = true
    }

    Component.onCompleted: {
        _checkRadio();
        _scan(false);
        detailsProc.running = true;
    }

    // ── Components ────────────────────────────────────────────

    component SignalBars: Item {
        id: barsRoot
        required property int signal
        width: 18
        height: 14

        Row {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            height: 14
            spacing: 2

            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    width: 3
                    height: 14

                    Rectangle {
                        width: 3
                        height: 4 + index * 3
                        radius: 1
                        anchors.bottom: parent.bottom
                        readonly property bool lit: {
                            switch(index) {
                                case 0: return barsRoot.signal > 0;
                                case 1: return barsRoot.signal > 25;
                                case 2: return barsRoot.signal > 50;
                                case 3: return barsRoot.signal > 75;
                            }
                            return false;
                        }
                        color: lit ? Theme.active : Theme.itemHover
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    }
                }
            }
        }
    }

    // ── Main Layout ───────────────────────────────────────────
    Column {
        anchors.fill: parent
        spacing: 12

        // ── Header (Service Switch + Refresh) ─────────────────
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
                    text: "Wi-Fi"
                    font.pixelSize: Theme.fsTitle
                    font.weight: Font.Bold
                    color: Theme.text
                }

                Text {
                    text: root._wifiEnabled
                          ? (root._current
                              ? ((I18n.lang === "es" ? "Conectado a " : "Connected to ") + root._current.ssid)
                              : (I18n.lang === "es" ? "Sin conexión" : "Disconnected"))
                          : (I18n.lang === "es" ? "Desactivado" : "Off")
                    font.pixelSize: Theme.fsCaption
                    color: root._current ? Theme.active : Theme.textSecondary
                }
            }

            Row {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                spacing: 10

                // Scan / Refresh Button
                Rectangle {
                    width: 32
                    height: 32
                    radius: Theme.radiusM
                    color: rfH.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.15) : Theme.itemHover
                    border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30)
                    border.width: 0
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Text {
                        id: rfIcon
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: root._scanning ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.5) : Theme.active
                        RotationAnimator {
                            target: rfIcon; from: 0; to: 360; duration: 900
                            loops: Animation.Infinite; running: root.visible && !Theme.reduceMotion && root._scanning; easing.type: Easing.Linear
                        }
                    }

                    HoverHandler { id: rfH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: if (!root._scanning && root._wifiEnabled) root._scan(true)
                    }
                }

                // Wi-Fi Radio Switch (NO power button)
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root._wifiEnabled
                    onToggled: function(next) { root._setWifiEnabled(next) }
                }
            }
        }

        // ── Scrollable Content Area ───────────────────────────
        Flickable {
            id: flick
            width: parent.width
            height: parent.height - 52
            contentWidth: width
            contentHeight: contentCol.implicitHeight + 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: contentCol
                width: parent.width
                spacing: 14

                // ── 1. Current Network Details Card ───────────
                Rectangle {
                    visible: root._current !== null
                    width: parent.width
                    height: currentCardCol.implicitHeight + 24
                    radius: Theme.cornerRadius
                    color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.10)
                    border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30)
                    border.width: 0

                    Column {
                        id: currentCardCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 14
                        }
                        spacing: 12

                        // Card Header
                        Item {
                            width: parent.width
                            height: 24

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: height / 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Theme.active
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root._current ? root._current.ssid : ""
                                    font.pixelSize: Theme.fsTitle
                                    font.weight: Font.Bold
                                    color: Theme.text
                                }
                            }

                            Item { width: 1; height: 1 }

                            Row {
                                anchors {
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 8

                                SignalBars {
                                    anchors.verticalCenter: parent.verticalCenter
                                    signal: root._current ? root._current.signal : 0
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: (root._current ? root._current.signal : 0) + "%"
                                    font.pixelSize: Theme.fsCaption
                                    font.weight: Font.Bold
                                    color: Theme.active
                                }
                            }
                        }

                        // Details Grid (IP, Gateway, DNS, Freq, Bitrate, Security)
                        Grid {
                            width: parent.width
                            columns: 2
                            rowSpacing: 6
                            columnSpacing: 10

                            // IP
                            Row {
                                spacing: 6
                                Text { text: "IP:"; font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; color: Theme.textMuted }
                                Text { text: root._ip; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.text }
                            }

                            // Gateway
                            Row {
                                spacing: 6
                                Text { text: I18n.lang === "es" ? "Puerta:" : "Gateway:"; font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; color: Theme.textMuted }
                                Text { text: root._gw; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.text }
                            }

                            // DNS
                            Row {
                                spacing: 6
                                Text { text: "DNS:"; font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; color: Theme.textMuted }
                                Text { text: root._dns; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.text }
                            }

                            // Banda / Freq
                            Row {
                                spacing: 6
                                Text { text: I18n.lang === "es" ? "Enlace:" : "Link:"; font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; color: Theme.textMuted }
                                Text { text: root._freqRate; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.text }
                            }
                        }

                        // Actions Row: Disconnect / Forget
                        Row {
                            width: parent.width
                            height: 30
                            spacing: 8

                            Rectangle {
                                width: (parent.width - 8) / 2
                                height: 30
                                radius: Theme.radiusM
                                color: disH.hovered ? Theme.itemSelected : Theme.itemHover
                                border.color: Theme.cardBorder
                                border.width: 0

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { text: "󰖪"; font.family: Theme.iconFont; font.pixelSize: 12; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: I18n.lang === "es" ? "Desconectar" : "Disconnect"; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
                                }

                                HoverHandler { id: disH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root._disconnect()
                                }
                            }

                            Rectangle {
                                width: (parent.width - 8) / 2
                                height: 30
                                radius: Theme.radiusM
                                color: fgtH.hovered ? Qt.rgba(248/255, 113/255, 113/255, 0.20) : Qt.rgba(248/255, 113/255, 113/255, 0.08)
                                border.color: Qt.rgba(248/255, 113/255, 113/255, 0.35)
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { text: "󰗼"; font.family: Theme.iconFont; font.pixelSize: 12; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: I18n.lang === "es" ? "Olvidar red" : "Forget network"; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                                }

                                HoverHandler { id: fgtH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: if (root._current) root._forget(root._current.ssid)
                                }
                            }
                        }
                    }
                }

                // ── 2. Available Networks List ────────────────
                Item {
                    width: parent.width
                    height: 20
                    visible: root._available.length > 0

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.lang === "es" ? "REDES DISPONIBLES" : "AVAILABLE NETWORKS"
                        font.pixelSize: Theme.fsCaption
                        font.weight: Font.Bold
                        font.letterSpacing: 1.0
                        color: Theme.textMuted
                    }
                }

                Repeater {
                    model: root._available
                    delegate: Rectangle {
                        id: availCard
                        required property var modelData
                        required property int index

                        readonly property bool isExpanded: root._expandSsid === modelData.ssid
                        readonly property bool isConnecting: root._connectingTo === modelData.ssid
                        property bool _showPass: false

                        width: contentCol.width
                        height: isExpanded ? 98 : 46
                        radius: Theme.radiusM
                        color: cardHov.hovered ? Theme.itemSelected : Theme.itemHover
                        border.color: isExpanded ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.40) : Theme.cardBorder
                        border.width: 1
                        clip: true

                        Behavior on height { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        // Base Row
                        Item {
                            id: topRow
                            width: parent.width
                            height: 46

                            Row {
                                anchors {
                                    left: parent.left
                                    leftMargin: 12
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 10

                                SignalBars {
                                    anchors.verticalCenter: parent.verticalCenter
                                    signal: modelData.signal
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.ssid
                                    font.pixelSize: Theme.fsBody
                                    font.weight: Font.Medium
                                    color: Theme.text
                                    width: 180
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: modelData.secured
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰌾"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.textMuted
                                }
                            }

                            // Connect Button (when not expanded)
                            Rectangle {
                                visible: !availCard.isExpanded
                                anchors {
                                    right: parent.right
                                    rightMargin: 12
                                    verticalCenter: parent.verticalCenter
                                }
                                width: conLbl.implicitWidth + 20
                                height: 28
                                radius: Theme.radiusM
                                color: conBtnHov.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.22) : Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.10)
                                border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.35)
                                border.width: 0

                                Text {
                                    id: conLbl
                                    anchors.centerIn: parent
                                    text: availCard.isConnecting
                                        ? (I18n.lang === "es" ? "Conectando…" : "Connecting…")
                                        : (I18n.lang === "es" ? "Conectar" : "Connect")
                                    font.pixelSize: Theme.fsCaption
                                    font.weight: Font.Medium
                                    color: Theme.active
                                }

                                HoverHandler { id: conBtnHov; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (modelData.secured && root._needsPassword[modelData.ssid]) {
                                            root._expandSsid = modelData.ssid;
                                        } else {
                                            root._connectFirst(modelData.ssid);
                                        }
                                    }
                                }
                            }
                        }

                        // Inline Password Expansion
                        Item {
                            visible: availCard.isExpanded
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: topRow.bottom
                                bottom: parent.bottom
                                margins: 8
                            }

                            Row {
                                anchors.fill: parent
                                spacing: 8

                                // Password input box
                                Rectangle {
                                    width: parent.width - 150
                                    height: 32
                                    radius: Theme.radiusS
                                    color: passInput.activeFocus ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.10) : Theme.itemHover
                                    border.color: passInput.activeFocus ? Theme.active : Theme.cardBorder
                                    border.width: 1

                                    TextInput {
                                        id: passInput
                                        anchors {
                                            fill: parent
                                            leftMargin: 8
                                            rightMargin: 28
                                        }
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.pixelSize: Theme.fsLabel
                                        color: Theme.text
                                        echoMode: availCard._showPass ? TextInput.Normal : TextInput.Password
                                        clip: true
                                        onAccepted: {
                                            if (text !== "") root._connectWithPassword(modelData.ssid, text);
                                        }
                                    }

                                    // Eye Toggle
                                    Text {
                                        anchors {
                                            right: parent.right
                                            rightMargin: 8
                                            verticalCenter: parent.verticalCenter
                                        }
                                        text: availCard._showPass ? "󰈈" : "󰈉"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 13
                                        color: availCard._showPass ? Theme.active : Theme.textMuted

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: availCard._showPass = !availCard._showPass
                                        }
                                    }
                                }

                                // Connect Action Button
                                Rectangle {
                                    width: Math.max(70, joinLbl.implicitWidth + 18)
                                    height: 32
                                    radius: Theme.radiusS
                                    color: Theme.active

                                    Text {
                                        id: joinLbl
                                        anchors.centerIn: parent
                                        text: I18n.lang === "es" ? "Unirse" : "Join"
                                        font.pixelSize: Theme.fsCaption
                                        font.weight: Font.Bold
                                        color: Theme.background
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (passInput.text !== "") root._connectWithPassword(modelData.ssid, passInput.text);
                                        }
                                    }
                                }

                                // Cancel Action Button
                                Rectangle {
                                    width: Math.max(60, cancelWifiLbl.implicitWidth + 16)
                                    height: 32
                                    radius: Theme.radiusS
                                    color: Theme.itemHover

                                    Text {
                                        id: cancelWifiLbl
                                        anchors.centerIn: parent
                                        text: I18n.lang === "es" ? "Cancelar" : "Cancel"
                                        font.pixelSize: Theme.fsCaption
                                        color: Theme.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root._expandSsid = ""
                                    }
                                }
                            }
                        }

                        HoverHandler { id: cardHov; enabled: !availCard.isExpanded }
                    }
                }
            }
        }
    }

    // ── Wi-Fi Off Overlay ─────────────────────────────────────
    Item {
        anchors {
            fill: parent
            topMargin: 48
        }
        visible: !root._wifiEnabled
        z: 3

        Rectangle {
            anchors.fill: parent
            color: Theme.islandSurface
            opacity: 0.98
        }

        Column {
            anchors.centerIn: parent
            spacing: 16

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󰤭"
                font.family: Theme.iconFont
                font.pixelSize: 48
                color: Theme.textMuted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: I18n.lang === "es" ? "Wi-Fi desactivado" : "Wi-Fi is off"
                font.pixelSize: Theme.fsTitle
                font.weight: Font.Medium
                color: Theme.textMuted
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: enableWifiRow.implicitWidth + 28
                height: 36
                radius: height / 2
                color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.18)
                border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.45)
                border.width: 0

                Row {
                    id: enableWifiRow
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: "󰤨"; font.family: Theme.iconFont; font.pixelSize: 14; color: Theme.active; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: I18n.lang === "es" ? "Activar Wi-Fi" : "Enable Wi-Fi"; font.pixelSize: Theme.fsLabel; font.weight: Font.Medium; color: Theme.active; anchors.verticalCenter: parent.verticalCenter }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._setWifiEnabled(true)
                }
            }
        }
    }
}
