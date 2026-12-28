import QtQuick
import Quickshell.Io
import "../"
import "../components"

// BluetoothTab — bluetooth device management.
// _btPowered tracks adapter state; overlay shows when off.
// _parseDevices writes ShellState.btPowered + btConnected on every refresh.
// Scan disabled while adapter is off.

Item {
    id: root

    property var    _allDevices:  []
    property bool   _scanning:    false
    property bool   _btPowered:   true
    property bool   _discoverable: false
    property string _actionMac:   ""
    property string _removeMac:   ""
    property string _removingMac: ""
    property string _pairingMac:  ""

    Process {
        id: discovProc
        command: []
        running: false
    }

    function _setDiscoverable(on) {
        root._discoverable = on;
        discovProc.command = ["bash", "-c", "bluetoothctl discoverable " + (on ? "on" : "off")];
        discovProc.running = false;
        discovProc.running = true;
    }

    readonly property var _paired: {
        var r = []
        for (var i = 0; i < _allDevices.length; i++)
            if (_allDevices[i].paired) r.push(_allDevices[i])
        return r
    }
    readonly property var _available: {
        var r = []
        for (var i = 0; i < _allDevices.length; i++)
            if (!_allDevices[i].paired) r.push(_allDevices[i])
        return r
    }

    function _iconFromName(name) {
        var n = name.toLowerCase()
        if (n.match(/head(phone|set)|earphone|earpad|airpod|buds|wf-|wh-|ep-|tws/)) return "headphone"
        if (n.match(/speaker|soundbar|boom|jbl|bose|harman|charge|flip|pulse/))      return "speaker"
        if (n.match(/keyboard|kbd/))                                                   return "keyboard"
        if (n.match(/mouse|trackpad|trackball|mx master|mx anywhere/))                return "mouse"
        if (n.match(/phone|iphone|android|galaxy|pixel|oneplus|xperia|redmi/))        return "phone"
        if (n.match(/macbook|laptop|thinkpad|xps|zenbook|surface/))                   return "laptop"
        if (n.match(/watch|band|garmin|fitbit|amazfit|mi band|polar/))                return "watch"
        if (n.match(/controller|gamepad|dualshock|dualsense|xbox|joycon|steam/))      return "gamepad"
        if (n.match(/tv |television|bravia|smart-tv/))                                 return "tv"
        return "default"
    }

    function _glyph(t) {
        switch(t){
            case "headphone": return "󰋋"
            case "speaker":   return "󰓃"
            case "keyboard":  return "󰌌"
            case "mouse":     return "󰍽"
            case "phone":     return "󰄜"
            case "laptop":    return "󰌢"
            case "watch":     return "󰢗"
            case "gamepad":   return "󰊖"
            case "tv":        return "󰔮"
            default:          return "󰂯"
        }
    }

    onVisibleChanged: {
        if (root.visible) {
            root._pairingMac  = ""
            root._removeMac   = ""
            root._removingMac = ""
            root._actionMac   = ""
            root._loadDevices()
        }
    }

    // List query — includes POWERED check
    Process {
        id: listProc
        command: [
            "bash", "-c",
            "echo 'POWERED:'; " +
            "bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2}'; " +
            "echo 'PAIRED:'; " +
            "bluetoothctl devices Paired    2>/dev/null | awk '{print $2}'; " +
            "echo 'CONNECTED:'; " +
            "bluetoothctl devices Connected 2>/dev/null | awk '{print $2}'; " +
            "echo 'ALL:'; " +
            "bluetoothctl devices           2>/dev/null"
        ]
        running: false
        stdout: StdioCollector { onStreamFinished: root._parseDevices(text) }
    }

    // Scan — pipe commands into interactive bluetoothctl
    Process {
        id: scanProc
        command: [
            "bash", "-c",
            "trap 'echo scan off | bluetoothctl 2>/dev/null' EXIT; " +
            "(echo 'power on'; echo 'scan on'; sleep 8) | timeout 9 bluetoothctl 2>/dev/null"
        ]
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                var m = line.match(/\[NEW\]\s+Device\s+([0-9A-Fa-f:]{17})\s+(.+)/)
                if (!m) return
                var mac = m[1]; var name = m[2].trim()
                var devs = root._allDevices.slice()
                for (var i = 0; i < devs.length; i++) if (devs[i].mac === mac) return
                devs.push({ mac: mac, name: name, paired: false, connected: false, iconType: root._iconFromName(name) })
                root._allDevices = devs
            }
        }
        onRunningChanged: if (!running) { root._scanning = false; scanPollTimer.stop(); root._loadDevices() }
    }

    Timer { id: scanPollTimer; interval: 2000; repeat: true; running: false; onTriggered: root._loadDevices() }

    Process {
        id: actionProc
        command: []
        running: false
        onRunningChanged: if (!running) { root._actionMac = ""; root._loadDevices() }
    }

    Process {
        id: removeProc
        command: []
        running: false
        onRunningChanged: if (!running) { root._removingMac = ""; root._loadDevices() }
    }

    Process {
        id: powerProc
        command: []
        running: false
        onRunningChanged: if (!running) root._loadDevices()
    }

    Process { id: bluemanProc; command: ["blueman-manager"]; running: false }

    Timer { interval: 8000; repeat: true; running: root.visible; onTriggered: if (!root._scanning) root._loadDevices() }

    function _loadDevices() {
        if (listProc.running) return
        listProc.running = false
        listProc.running = true
    }

    function _parseDevices(raw) {
        var lines = raw.split("\n")
        var mode = ""; var paired = {}; var conn = {}; var known = {}

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim()
            if (line === "POWERED:")   { mode = "powered";   continue }
            if (line === "PAIRED:")    { mode = "paired";    continue }
            if (line === "CONNECTED:") { mode = "connected"; continue }
            if (line === "ALL:")       { mode = "all";       continue }
            if (line === "")           continue

            if (mode === "powered") {
                var p = line.toLowerCase() === "yes"
                root._btPowered      = p
                ShellState.btPowered = p
                continue
            }
            if (mode === "paired")    { paired[line] = true; continue }
            if (mode === "connected") { conn[line]   = true; continue }
            if (mode === "all") {
                var parts = line.split(" ")
                if (parts.length < 3 || parts[0] !== "Device") continue
                var mac = parts[1]; var name = parts.slice(2).join(" ")
                if (mac && name) known[mac] = name
            }
        }

        ShellState.btConnected = Object.keys(conn).length > 0

        var seenMac = {}; var devs = []
        for (var mac in known) {
            if (seenMac[mac]) continue
            seenMac[mac] = true
            devs.push({ mac: mac, name: known[mac], paired: !!paired[mac], connected: !!conn[mac], iconType: root._iconFromName(known[mac]) })
        }
        var existing = root._allDevices
        for (var j = 0; j < existing.length; j++) {
            var d = existing[j]
            if (seenMac[d.mac]) continue
            seenMac[d.mac] = true
            devs.push({ mac: d.mac, name: d.name, paired: !!paired[d.mac], connected: !!conn[d.mac], iconType: d.iconType })
        }
        root._allDevices = devs
    }

    function _setPower(on) {
        root._btPowered       = on
        ShellState.btPowered  = on
        if (!on) { ShellState.btConnected = false; root._allDevices = [] }
        powerProc.command = ["bluetoothctl", "power", on ? "on" : "off"]
        powerProc.running = false
        powerProc.running = true
    }

    function _startScan() {
        if (!root._btPowered) return
        if (root._scanning) {
            root._scanning = false
            scanProc.running = false
            scanPollTimer.stop()
            root._loadDevices()
            return
        }
        root._scanning = true
        scanProc.running = false
        scanProc.running = true
        scanPollTimer.restart()
    }

    function _connect(mac) {
        root._actionMac = mac
        root._pairingMac = ""
        actionProc.command = ["bluetoothctl", "connect", mac]
        actionProc.running = false; actionProc.running = true
    }

    function _disconnect(mac) {
        root._actionMac = mac
        actionProc.command = ["bluetoothctl", "disconnect", mac]
        actionProc.running = false; actionProc.running = true
    }

    function _pair(mac, pin) {
        root._actionMac = mac; root._pairingMac = ""
        var reply = pin !== "" ? pin : "yes"
        actionProc.command = [
            "bash", "-c",
            "{ printf 'default-agent\\ntrust %s\\npair %s\\n' \"$1\" \"$1\"; sleep 1; printf '%s\\n' \"$2\"; sleep 4; } | timeout 12 bluetoothctl 2>/dev/null",
            "--", mac, reply
        ]
        actionProc.running = false; actionProc.running = true
    }

    function _remove(mac) {
        root._removeMac = ""; root._removingMac = mac
        removeProc.command = [
            "bash", "-c",
            "bluetoothctl untrust \"$1\" 2>/dev/null; bluetoothctl disconnect \"$1\" 2>/dev/null; bluetoothctl remove \"$1\" 2>/dev/null",
            "--", mac
        ]
        removeProc.running = false; removeProc.running = true
    }

    Component.onCompleted: _loadDevices()

    // ── Scan rings ────────────────────────────────────────────────────────────
    component ScanRings: Item {
        id: ringsRoot
        property string centerGlyph: "󰂯"
        property int    glyphSize:   18
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                anchors.centerIn: parent
                width: ringsRoot.width; height: ringsRoot.width; radius: ringsRoot.width / 2
                color: "transparent"
                border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.80)
                border.width: 1.5; opacity: 0; scale: 0.08
                SequentialAnimation {
                    running: root.visible && !Theme.reduceMotion && root._scanning; loops: Animation.Infinite
                    PauseAnimation { duration: index * 650 }
                    ParallelAnimation {
                        NumberAnimation { property: "scale";   from: 0.08; to: 1.0; duration: 2200; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "opacity"; from: 0.80; to: 0.0; duration: 2200; easing.type: Easing.OutQuad  }
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent; text: ringsRoot.centerGlyph; font.pixelSize: ringsRoot.glyphSize
            color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.55)
            SequentialAnimation on opacity {
                running: root.visible && !Theme.reduceMotion && root._scanning; loops: Animation.Infinite
                NumberAnimation { to: 0.20; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.80; duration: 700; easing.type: Easing.InOutSine }
            }
        }
    }

    // ── Device row ────────────────────────────────────────────────────────────
    component DeviceRow: Item {
        id: dRow
        required property var  device
        required property bool isPaired

        readonly property bool isConnected:     device.connected
        readonly property bool inAction:        root._actionMac   === device.mac
        readonly property bool inRemove:        root._removingMac === device.mac
        readonly property bool isPairingOpen:   root._pairingMac  === device.mac
        readonly property bool isRemovePending: root._removeMac   === device.mac

        width: parent?.width ?? 0
        height: baseRow.height + expandArea.height

        Rectangle {
            anchors.fill: parent; radius: Theme.cornerRadius
            color: dRow.isConnected
                ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.07)
                : rowHov.hovered && !dRow.isPaired ? Theme.itemHover : "transparent"
            border.color: dRow.isConnected
                ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.18)
                : dRow.isRemovePending ? Qt.rgba(248/255,113/255,113/255,0.22) : Theme.itemHover
            border.width: 0
            Behavior on color        { ColorAnimation { duration: Theme.animFast } }
            Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
        }

        Item {
            id: baseRow
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 50

            Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: root._glyph(dRow.device.iconType); font.family: Theme.iconFont; font.pixelSize: 18
                color: dRow.isConnected ? Theme.active
                    : (dRow.inAction || dRow.inRemove) ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.5) : Theme.textMuted
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            Column {
                anchors { left: parent.left; leftMargin: 44; verticalCenter: parent.verticalCenter }
                spacing: 3
                Text {
                    text: dRow.device.name; font.pixelSize: Theme.fsBody
                    font.weight: dRow.isConnected ? Font.Medium : Font.Normal
                    color: dRow.isConnected ? Theme.text : Theme.textSecondary
                    width: 160; elide: Text.ElideRight
                }
                Text {
                    visible: dRow.isConnected || dRow.inAction || dRow.inRemove
                    text: dRow.inRemove
                        ? (I18n.lang === "es" ? "Quitando…" : "Removing…")
                        : dRow.inAction
                            ? (I18n.lang === "es" ? "Conectando…" : "Working…")
                            : (I18n.lang === "es" ? "Conectado" : "Connected")
                    font.pixelSize: Theme.fsCaption
                    color: (dRow.inAction || dRow.inRemove) ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.55) : Theme.active
                }
            }

            Row {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                spacing: 6

                // Spinner
                Text {
                    visible: dRow.inAction || dRow.inRemove
                    text: "○"; font.pixelSize: Theme.fsTitle; color: Theme.active
                    anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity {
                        running: root.visible && !Theme.reduceMotion && (dRow.inAction || dRow.inRemove); loops: Animation.Infinite
                        NumberAnimation { to: 0.15; duration: Theme.animDurationSlow }
                        NumberAnimation { to: 1.0;  duration: Theme.animDurationSlow }
                    }
                }

                // Paired: connect/disconnect pill
                Rectangle {
                    visible: dRow.isPaired && !dRow.inAction && !dRow.inRemove
                    anchors.verticalCenter: parent.verticalCenter
                    width: togContent.implicitWidth + 20; height: 28; radius: height / 2
                    color: dRow.isConnected ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.14) : togH.hovered ? Theme.itemSelected : Theme.itemHover
                    border.color: dRow.isConnected ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.36) : Theme.cardBorder
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    Row {
                        id: togContent; anchors.centerIn: parent; spacing: 7
                        Rectangle { width: 7; height: 7; radius: height / 2; anchors.verticalCenter: parent.verticalCenter; color: dRow.isConnected ? Theme.active : Theme.textMuted; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                        Text { text: dRow.isConnected ? (I18n.lang === "es" ? "Conectado" : "Connected") : (I18n.lang === "es" ? "Conectar" : "Connect"); font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter; color: dRow.isConnected ? Theme.active : Theme.textSecondary; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                    }
                    HoverHandler { id: togH; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: dRow.isConnected ? root._disconnect(dRow.device.mac) : root._connect(dRow.device.mac) }
                }

                // Paired: send file button
                Item {
                    visible: dRow.isConnected && !dRow.inAction && !dRow.inRemove
                    width: 28; height: 28; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.fill: parent; radius: Theme.radiusS; color: sfH.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20) : "transparent"; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                    Text { anchors.centerIn: parent; text: "󰈔"; font.family: Theme.iconFont; font.pixelSize: 13; color: sfH.hovered ? Theme.active : Theme.textMuted; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                    HoverHandler { id: sfH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            var msg = I18n.lang === "es"
                                ? "Para transferir archivos a este dispositivo, selecciónalo desde tu administrador de archivos"
                                : "To send files to this device, select it from your file manager";
                            Quickshell.execDetached(["sh", "-c", "which bluetooth-sendto >/dev/null && bluetooth-sendto --device=\"$1\" || notify-send -a 'Twili' 'Bluetooth' \"$2\"", "_", dRow.device.mac, msg]);
                        }
                    }
                }

                // Paired: remove button
                Item {
                    visible: dRow.isPaired && !dRow.inAction && !dRow.inRemove
                    width: 28; height: 28; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.fill: parent; radius: Theme.radiusS; color: rmH.hovered ? Qt.rgba(248/255,113/255,113/255,0.20) : dRow.isRemovePending ? Qt.rgba(248/255,113/255,113/255,0.12) : "transparent"; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                    Text { anchors.centerIn: parent; text: "󰗼"; font.family: Theme.iconFont; font.pixelSize: 13; color: (rmH.hovered || dRow.isRemovePending) ? Theme.error : Theme.textMuted; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                    HoverHandler { id: rmH; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: { root._pairingMac = ""; root._removeMac = dRow.isRemovePending ? "" : dRow.device.mac } }
                }

                // Available: Pair + PIN icon
                Row {
                    visible: !dRow.isPaired && !dRow.inAction
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        width: pairLbl.implicitWidth + 20; height: 28; radius: Theme.radiusM
                        color: pairH.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.22) : Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.09)
                        border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.35); border.width: 1
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Text { id: pairLbl; anchors.centerIn: parent; text: I18n.lang === "es" ? "Emparejar" : "Pair"; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.active }
                        HoverHandler { id: pairH; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; onClicked: { root._removeMac = ""; root._pairingMac = ""; root._pair(dRow.device.mac, "") } }
                    }

                    Item {
                        width: 24; height: 28; anchors.verticalCenter: parent?.verticalCenter
                        Rectangle { anchors.fill: parent; radius: Theme.radiusS; color: pinH.hovered ? Theme.cardBorder : dRow.isPairingOpen ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.12) : Theme.cardBorder; border.color: dRow.isPairingOpen ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30) : Theme.cardBorder; border.width: 1; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                        Text { anchors.centerIn: parent; text: "󰌾"; font.family: Theme.iconFont; font.pixelSize: 12; color: dRow.isPairingOpen ? Theme.active : pinH.hovered ? Theme.textSecondary : Theme.textMuted; Behavior on color { ColorAnimation { duration: Theme.animFast } } }
                        HoverHandler { id: pinH; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root._removeMac  = ""
                                root._pairingMac = dRow.isPairingOpen ? "" : dRow.device.mac
                                if (!dRow.isPairingOpen) Qt.callLater(function() { pinInput.forceActiveFocus() })
                                else pinInput.text = ""
                            }
                        }
                    }
                }
            }
        }

        // Expandable
        Item {
            id: expandArea
            anchors { top: baseRow.bottom; left: parent.left; right: parent.right }
            clip: true
            height: dRow.isRemovePending ? removeRow.implicitHeight + 16 : dRow.isPairingOpen ? pinRow.implicitHeight + 16 : 0
            Behavior on height { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }

            // Remove confirmation
            Item {
                id: removeRow
                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 8 }
                implicitHeight: 32
                opacity: dRow.isRemovePending ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                Rectangle {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    radius: Theme.radiusM; color: Qt.rgba(248/255,113/255,113/255,0.06); border.color: Qt.rgba(248/255,113/255,113/255,0.22); border.width: 1
                    Row {
                        anchors.centerIn: parent; spacing: 10
                        Text { anchors.verticalCenter: parent.verticalCenter; text: I18n.lang === "es" ? "¿Quitar este dispositivo?" : "Remove this device?"; font.pixelSize: Theme.fsCaption; color: Theme.textSecondary }
                        Rectangle { width: cxLbl.implicitWidth + 16; height: 24; radius: Theme.radiusS; color: cxH.hovered ? Theme.itemSelected : Theme.itemHover; Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Text { id: cxLbl; anchors.centerIn: parent; text: I18n.lang === "es" ? "Cancelar" : "Cancel"; font.pixelSize: Theme.fsCaption; color: Theme.textMuted }
                            HoverHandler { id: cxH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._removeMac = "" }
                        }
                        Rectangle { width: rxLbl.implicitWidth + 16; height: 24; radius: Theme.radiusS; color: rxH.hovered ? Qt.rgba(248/255,113/255,113/255,0.40) : Qt.rgba(248/255,113/255,113/255,0.18); Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Text { id: rxLbl; anchors.centerIn: parent; text: I18n.lang === "es" ? "Quitar" : "Remove"; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.error }
                            HoverHandler { id: rxH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._remove(dRow.device.mac) }
                        }
                    }
                }
            }

            // PIN row
            Item {
                id: pinRow
                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 8 }
                implicitHeight: pinCol.implicitHeight
                opacity: dRow.isPairingOpen ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                Column {
                    id: pinCol
                    anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                    spacing: 6
                    Text { width: parent.width; text: I18n.lang === "es" ? "Emparejamiento por PIN — introduce el PIN que muestra tu dispositivo" : "Legacy PIN pairing — enter the PIN shown on your device"; font.pixelSize: Theme.fsCaption; color: Theme.textMuted; wrapMode: Text.WordWrap }
                    Row {
                        width: parent.width; spacing: 8
                        Rectangle {
                            width: parent.width - pairConfBtn.width - parent.spacing; height: 32; radius: Theme.radiusM
                            color: Theme.itemHover
                            border.color: pinInput.activeFocus ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.55) : Theme.cardBorder
                            border.width: 1; Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                            Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            text: I18n.lang === "es" ? "PIN (opcional)…" : "PIN (optional)…"; font.pixelSize: Theme.fsLabel; color: Theme.textMuted; visible: pinInput.text === "" }
                            TextInput {
                                id: pinInput
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                verticalAlignment: TextInput.AlignVCenter; color: Theme.text
                                font.pixelSize: Theme.fsLabel; font.family: "JetBrains Mono"
                                inputMethodHints: Qt.ImhDigitsOnly; maximumLength: 8
                                selectionColor: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.35); clip: true
                                Keys.onReturnPressed: root._pair(dRow.device.mac, text)
                            }
                        }
                        Rectangle {
                            id: pairConfBtn; width: Math.max(64, pairConfLbl.implicitWidth + 20); height: 32; radius: Theme.radiusM
                            color: pcH.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30) : Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.14)
                            border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.42); border.width: 1
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Text { id: pairConfLbl; anchors.centerIn: parent; text: I18n.lang === "es" ? "Emparejar" : "Pair"; font.pixelSize: Theme.fsCaption; font.weight: Font.Medium; color: Theme.active }
                            HoverHandler { id: pcH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._pair(dRow.device.mac, pinInput.text) }
                        }
                    }
                }
            }
        }

        onIsPairingOpenChanged: { if (!isPairingOpen) pinInput.text = "" }
        HoverHandler { id: rowHov; enabled: !dRow.isPaired }
    }

    // ── Main layout ───────────────────────────────────────────────────────────
    Column {
        anchors.fill: parent
        spacing: 12

        // Header (Service Switch + Scan)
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
                    text: "Bluetooth"
                    font.pixelSize: Theme.fsTitle
                    font.weight: Font.Bold
                    color: Theme.text
                }

                Text {
                    text: root._btPowered
                          ? (root._paired.length > 0
                              ? (root._paired.length + (I18n.lang === "es" ? " dispositivos vinculados" : " paired devices"))
                              : (I18n.lang === "es" ? "Sin dispositivos" : "No devices"))
                          : (I18n.lang === "es" ? "Desactivado" : "Off")
                    font.pixelSize: Theme.fsCaption
                    color: root._btPowered ? Theme.active : Theme.textSecondary
                }
            }

            Row {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                spacing: 10

                // Scan / Stop button
                Rectangle {
                    width: scanRow.implicitWidth + 20
                    height: 32
                    radius: Theme.radiusM
                    opacity: root._btPowered ? 1.0 : 0.35
                    color: scanH.hovered && root._btPowered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20) : Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.08)
                    border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.35)
                    border.width: 0

                    Row {
                        id: scanRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            text: "󰑐"
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            color: Theme.active
                            RotationAnimator on rotation {
                                from: 0; to: 360; duration: 900
                                loops: Animation.Infinite; running: root.visible && !Theme.reduceMotion && root._scanning
                            }
                        }
                        Text {
                            text: root._scanning
                                ? (I18n.lang === "es" ? "Buscando…" : "Scanning…")
                                : (I18n.lang === "es" ? "Buscar" : "Scan")
                            font.pixelSize: Theme.fsCaption
                            font.weight: Font.Medium
                            color: Theme.active
                        }
                    }
                    HoverHandler { id: scanH; cursorShape: root._btPowered ? Qt.PointingHandCursor : Qt.ArrowCursor }
                    MouseArea { anchors.fill: parent; onClicked: if (root._btPowered) root._startScan() }
                }

                // Bluetooth Switch (NO power button)
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root._btPowered
                    onToggled: function(next) { root._setPower(next) }
                }
            }
        }

        // Discoverable toggle chip
        Rectangle {
            width: parent.width
            height: 38
            radius: Theme.radiusM
            visible: root._btPowered
            color: Theme.itemHover
            border.color: Theme.cardBorder
            border.width: 0

            Row {
                anchors {
                    left: parent.left
                    leftMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰂯"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: root._discoverable ? Theme.active : Theme.textMuted
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.lang === "es" ? "Visible para otros dispositivos" : "Visible to other devices"
                    font.pixelSize: Theme.fsLabel
                    color: Theme.text
                }
            }

            Switch {
                anchors {
                    right: parent.right
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                checked: root._discoverable
                onToggled: function(next) { root._setDiscoverable(next) }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.cardBorder }
        Item      { width: parent.width; height: 8 }

        // Scan animation strip
        Item {
            width: parent.width; height: root._scanning ? 90 : 0; clip: true
            Behavior on height { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }
            ScanRings { anchors.centerIn: parent; width: 52; height: 52; centerGlyph: "󰂯"; glyphSize: 14 }
            Text { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
            text: I18n.lang === "es" ? "Buscando dispositivos…" : "Scanning for devices…"; font.pixelSize: Theme.fsCaption; color: Theme.textSecondary }
        }

        Flickable {
            width: parent.width
            height: parent.height - 94 - (root._scanning ? 90 : 0)
            contentWidth: width; contentHeight: devCol.height
            clip: true; boundsBehavior: Flickable.StopAtBounds
            Behavior on height { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }

            Column {
                id: devCol; width: parent.width; height: implicitHeight; spacing: 4

                Item { width: parent.width; height: visible ? pLbl.implicitHeight + 4 : 0; visible: root._paired.length > 0
                    Text { id: pLbl; text: I18n.lang === "es" ? "VINCULADOS" : "PAIRED"; font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; font.letterSpacing: 1.2; color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.5) } }

                Repeater {
                    model: root._paired
                    delegate: DeviceRow { required property var modelData; width: devCol.width - 2; x: 1; device: modelData; isPaired: true }
                }

                Item { width: parent.width; height: 10; visible: root._paired.length > 0 && root._available.length > 0 }

                Item { width: parent.width; height: visible ? aLbl.implicitHeight + 4 : 0; visible: root._available.length > 0
                    Text { id: aLbl; text: root._scanning ? (I18n.lang === "es" ? "ENCONTRADOS" : "DISCOVERED") : (I18n.lang === "es" ? "DISPONIBLES" : "AVAILABLE"); font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; font.letterSpacing: 1.2; color: Theme.textMuted } }

                Repeater {
                    model: root._available
                    delegate: DeviceRow { required property var modelData; width: devCol.width - 2; x: 1; device: modelData; isPaired: false }
                }

                // Empty state
                Item {
                    width: parent.width; height: 120
                    visible: !root._scanning && root._allDevices.length === 0 && root._btPowered
                    Column { anchors.centerIn: parent; spacing: 10
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰂯"; font.family: Theme.iconFont; font.pixelSize: 32; color: Theme.textMuted }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.lang === "es" ? "Sin dispositivos" : "No devices"; font.pixelSize: Theme.fsLabel; color: Theme.textMuted }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.lang === "es" ? "Pulsa Buscar" : "Press Scan"; font.pixelSize: Theme.fsCaption; color: Theme.textMuted }
                    }
                }

                Item { width: parent.width; height: 8 }
            }
        }
    }

    // ── Bluetooth off overlay — anchors.fill + topMargin, no overflow ─────────
    Item {
        anchors { fill: parent; topMargin: 49 }
        visible: !root._btPowered
        z: 2

        Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.95) }

        Column {
            anchors.centerIn: parent; spacing: 16
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰂲"; font.family: Theme.iconFont; font.pixelSize: 42; color: Theme.textMuted }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.lang === "es" ? "Bluetooth desactivado" : "Bluetooth is off"; font.pixelSize: Theme.fsTitle; font.weight: Font.Medium; color: Theme.textMuted }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: enableRow.implicitWidth + 24; height: 34; radius: height / 2
                color: enableH.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.22) : Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.12)
                border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.40); border.width: 0
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                Row { id: enableRow; anchors.centerIn: parent; spacing: 8
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "󰂯"; font.family: Theme.iconFont; font.pixelSize: 14; color: Theme.active }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: I18n.lang === "es" ? "Activar Bluetooth" : "Enable Bluetooth"; font.pixelSize: Theme.fsLabel; font.weight: Font.Medium; color: Theme.active }
                }
                HoverHandler { id: enableH; cursorShape: Qt.PointingHandCursor }
                MouseArea { anchors.fill: parent; onClicked: root._setPower(true) }
            }
        }
    }
}
