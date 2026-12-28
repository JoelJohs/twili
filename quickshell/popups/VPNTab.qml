import QtQuick
import Quickshell.Io
import "../"
import "../components"

// VPNTab — WireGuard connections via nmcli.
//
// Rules:
//  • Only one connection active at a time. Requesting a new one disconnects
//    the current first (in the same bash command so there is no gap).
//  • Notifications: notify-send on connect, disconnect, and failure.
//  • ShellState.vpnActive / vpnConnecting / vpnName reflect current status
//    so the bar icon can react.

Item {
    id: root

    // ── State ─────────────────────────────────────────────────────────────────
    property var    _connections:  []     // [{name, active, busy}]
    property var    _buf:          []
    property bool   _loading:      false
    property string _pendingName:  ""     // name being connected (for notif)
    property string _activeName:   ""     // currently active connection name

    // ── List WireGuard connections ─────────────────────────────────────────────
    Process {
        id: wgProc
        running: false
        command: ["sh", "-c",
            "LC_ALL=C nmcli -t -f NAME,TYPE,ACTIVE con show" +
            " | awk -F: '$2==\"wireguard\"{print $1 \"|\" ($3==\"yes\" ? \"active\" : \"inactive\")}'"]
        stdout: SplitParser {
            onRead: function(data) {
                var line = data.trim()
                if (!line) return
                var sep = line.lastIndexOf("|")
                if (sep < 0) return
                root._buf = root._buf.concat([{
                    name:   line.substring(0, sep),
                    active: line.substring(sep + 1) === "active",
                    busy:   false
                }])
            }
        }
        onExited: function(code, status) {
            var buf = root._buf.slice()

            // Only mark busy for connections whose proc is STILL running.
            // Previously we carried busy from _connections which caused the row
            // to stay "Connecting…" forever after the proc already finished.
            var connectingName    = connectProc.running    ? connectProc._name    : ""
            var disconnectingName = disconnectProc.running ? disconnectProc._name : ""

            buf.sort(function(a, b) { return a.name.localeCompare(b.name) })
            for (var j = 0; j < buf.length; j++) {
                if (buf[j].name === connectingName || buf[j].name === disconnectingName)
                    buf[j].busy = true
            }

            root._buf         = []
            root._connections = buf
            root._loading     = false

            // Sync ShellState
            var active = buf.filter(function(c) { return c.active })
            if (active.length > 0) {
                root._activeName         = active[0].name
                ShellState.vpnActive     = true
                ShellState.vpnConnecting = connectProc.running
                ShellState.vpnName       = active[0].name
            } else {
                root._activeName         = ""
                ShellState.vpnActive     = false
                ShellState.vpnConnecting = connectProc.running
                ShellState.vpnName       = connectProc.running ? connectProc._name : ""
            }
        }
    }

    // ── Connect process ────────────────────────────────────────────────────────
    // Disconnects any active WireGuard first, then brings up the requested one.
    // Kill switch is applied/removed as part of the same flow.
    Process {
        id: connectProc
        running: false
        command: []
        property string _name: ""

        stderr: StdioCollector { id: connectStderr }

        onExited: function(code, status) {
            if (code === 0) {
                // Immediately reflect connected state without waiting for wgProc
                var cname = connectProc._name
                var cons = root._connections.slice()
                for (var i = 0; i < cons.length; i++) {
                    var isTarget = cons[i].name === cname
                    cons[i] = {
                        name:   cons[i].name,
                        active: isTarget,
                        busy:   false
                    }
                }
                root._connections = cons
                ShellState.vpnActive     = true
                ShellState.vpnConnecting = false
                ShellState.vpnName       = cname

                root._notify(
                    I18n.lang === "es" ? "VPN conectada" : "VPN Connected",
                    I18n.lang === "es"
                        ? ("󰦝  " + cname + " está activa.\nTu tráfico está cifrado.")
                        : ("󰦝  " + cname + " is now active.\nYour traffic is encrypted."),
                    "normal"
                )
            } else {
                // Failure — clear busy on all, reset ShellState
                var cons2 = root._connections.slice()
                for (var j = 0; j < cons2.length; j++)
                    cons2[j] = { name: cons2[j].name, active: cons2[j].active, busy: false }
                root._connections = cons2

                ShellState.vpnConnecting = false
                ShellState.vpnActive     = false
                ShellState.vpnName       = ""

                root._notify(
                    I18n.lang === "es" ? "Error de VPN" : "VPN Failed",
                    (I18n.lang === "es" ? "No se pudo conectar a " : "Could not connect to ") + connectProc._name + ".\n" + connectStderr.text.trim(),
                    "critical"
                )
            }
            root._refresh()
        }
    }

    // ── Disconnect process ─────────────────────────────────────────────────────
    Process {
        id: disconnectProc
        running: false
        command: []
        property string _name: ""

        onExited: function(code, status) {
            // Immediately reflect disconnected state
            var dname = disconnectProc._name
            var cons = root._connections.slice()
            for (var i = 0; i < cons.length; i++)
                cons[i] = { name: cons[i].name, active: false, busy: false }
            root._connections = cons

            ShellState.vpnActive     = false
            ShellState.vpnConnecting = false
            ShellState.vpnName       = ""

            root._notify(
                I18n.lang === "es" ? "VPN desconectada" : "VPN Disconnected",
                I18n.lang === "es"
                    ? ("󰦝  " + dname + " se ha desconectado.")
                    : ("󰦝  " + dname + " has been disconnected."),
                "low"
            )
            root._refresh()
        }
    }

    // ── notify-send process ────────────────────────────────────────────────────
    Process {
        id: notifyProc
        running: false
        command: []
    }

    // ── nmcli monitor — debounced refresh ─────────────────────────────────────
    Process {
        id: monitorProc
        running: root.visible
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: function(data) { monitorDebounce.restart() }
        }
    }

    Timer {
        id: monitorDebounce
        interval: 600; repeat: false
        onTriggered: root._refresh()
    }

    // ── Logic ─────────────────────────────────────────────────────────────────

    function _refresh() {
        if (wgProc.running) return
        root._loading  = true
        root._buf      = []
        wgProc.running = false
        wgProc.running = true
    }

    function _notify(title, body, urgency) {
        // urgency: "low" | "normal" | "critical"
        notifyProc.command = [
            "notify-send",
            "--app-name=Brain Shell",
            "--urgency=" + urgency,
            "--icon=network-vpn",
            title,
            body
        ]
        notifyProc.running = false
        notifyProc.running = true
    }

    function _connect(name) {
        if (connectProc.running || disconnectProc.running) return

        // Capture currently active names BEFORE marking anything busy
        var activeNames = root._connections
            .filter(function(c) { return c.active })
            .map(function(c) { return c.name })

        // Mark ONLY the selected connection and the currently active one as busy.
        // All other connections remain untouched.
        var cons = root._connections.slice()
        for (var i = 0; i < cons.length; i++) {
            var isBusy = cons[i].name === name
                      || activeNames.indexOf(cons[i].name) >= 0
            if (isBusy)
                cons[i] = { name: cons[i].name, active: cons[i].active, busy: true }
        }
        root._connections = cons

        ShellState.vpnConnecting = true
        ShellState.vpnActive     = false
        ShellState.vpnName       = name

        connectProc._name = name

        // Down any active WireGuard first (using the reliable nmcli pattern),
        // then bring up the requested connection
        var downCmd = "LC_ALL=C nmcli -g NAME,TYPE connection show --active" +
            " | awk -F: '$2==\"wireguard\" {print $1}'" +
            " | xargs -r -I {} nmcli connection down \"{}\""

        connectProc.command = ["bash", "-c",
            downCmd + "; nmcli con up \"$1\" 2>&1", "--", name]
        connectProc.running = false
        connectProc.running = true
    }

    function _disconnect(name) {
        if (connectProc.running || disconnectProc.running) return

        var cons = root._connections.slice()
        for (var i = 0; i < cons.length; i++)
            if (cons[i].name === name)
                cons[i] = { name: cons[i].name, active: cons[i].active, busy: true }
        root._connections = cons

        disconnectProc._name   = name
        disconnectProc.command = ["nmcli", "con", "down", name]
        disconnectProc.running = false
        disconnectProc.running = true
    }

    onVisibleChanged: {
        if (root.visible) root._refresh()
    }

    Component.onCompleted: {
        root._refresh()
    }

    // ── Layout ────────────────────────────────────────────────────────────────
    Column {
        anchors.fill: parent; spacing: 0

        // Header
        Item {
            width: parent.width; height: 40

            Text {
                anchors { left: parent.left; leftMargin: 2; verticalCenter: parent.verticalCenter }
                text: "VPN"; font.pixelSize: Theme.fsTitle; font.weight: Font.Bold; color: Theme.text
            }

            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8

                // Refresh
                Rectangle {
                    width: 32; height: 32; radius: Theme.radiusM
                    color: rfH.hovered ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.15) : Theme.itemHover
                    border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.28)
                    border.width: 0
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Text {
                        id: rfIcon; anchors.centerIn: parent; text: "󰑐"; font.family: Theme.iconFont; font.pixelSize: 15
                        color: root._loading
                            ? Theme.textMuted
                            : Theme.active
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        RotationAnimator {
                            target: rfIcon; from: 0; to: 360; duration: 900
                            loops: Animation.Infinite; running: root.visible && !Theme.reduceMotion && root._loading
                            easing.type: Easing.Linear
                        }
                    }
                    HoverHandler { id: rfH; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: if (!root._loading) root._refresh() }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.cardBorder }
        Item      { width: parent.width; height: 8 }

        // Connection list
        Flickable {
            width: parent.width; height: parent.height - 49
            contentWidth: width; contentHeight: conCol.height
            clip: true; boundsBehavior: Flickable.StopAtBounds

            Column {
                id: conCol; width: parent.width; height: implicitHeight; spacing: 6

                // Active section
                Item {
                    width: parent.width; height: visible ? aLbl.implicitHeight + 4 : 0
                    visible: root._connections.some(function(c) { return c.active })
                    Text {
                        id: aLbl; text: I18n.lang === "es" ? "ACTIVA" : "ACTIVE"
                        font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; font.letterSpacing: 1.2
                        color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.5)
                    }
                }

                Repeater {
                    model: root._connections.filter(function(c) { return c.active })
                    delegate: VPNRow {
                        required property var modelData
                        width: conCol.width - 2; x: 1; con: modelData
                    }
                }

                Item {
                    width: parent.width; height: 6
                    visible: root._connections.some(function(c) { return c.active })
                          && root._connections.some(function(c) { return !c.active })
                }

                // Available section
                Item {
                    width: parent.width; height: visible ? iLbl.implicitHeight + 4 : 0
                    visible: root._connections.some(function(c) { return !c.active })
                    Text {
                        id: iLbl; text: I18n.lang === "es" ? "DISPONIBLES" : "AVAILABLE"
                        font.pixelSize: Theme.fsCaption; font.weight: Font.Bold; font.letterSpacing: 1.2
                        color: Theme.textSecondary
                    }
                }

                Repeater {
                    model: root._connections.filter(function(c) { return !c.active })
                    delegate: VPNRow {
                        required property var modelData
                        width: conCol.width - 2; x: 1; con: modelData
                    }
                }

                // Empty state
                Item {
                    width: parent.width; height: 180
                    visible: !root._loading && root._connections.length === 0
                    Column {
                        anchors.centerIn: parent; spacing: 12
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰦝"; font.family: Theme.iconFont; font.pixelSize: 36; color: Theme.textMuted }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.t("vpn_empty_title"); font.pixelSize: Theme.fsBody; color: Theme.textSecondary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.t("vpn_empty_hint"); font.pixelSize: Theme.fsCaption; color: Theme.textSecondary; horizontalAlignment: Text.AlignHCenter }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: codeText.implicitWidth + 24; height: 26; radius: Theme.radiusS
                            color: Theme.itemHover; border.color: Theme.cardBorder; border.width: 0
                            Text {
                                id: codeText; anchors.centerIn: parent
                                text: "nmcli con import type wireguard file <conf>"
                                font.pixelSize: Theme.fsCaption; font.family: Theme.fontMono
                                color: Theme.textSecondary
                            }
                        }
                    }
                }

                // Loading state
                Item {
                    width: parent.width; height: 80
                    visible: root._loading && root._connections.length === 0
                    Column {
                        anchors.centerIn: parent; spacing: 8
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "○"; font.pixelSize: Theme.fsHeading; color: Theme.active
                            SequentialAnimation on opacity {
                                running: root.visible && !Theme.reduceMotion && root._loading && root._connections.length === 0
                                loops:   Animation.Infinite
                                NumberAnimation { to: 0.15; duration: 550 }
                                NumberAnimation { to: 1.0;  duration: 550 }
                            }
                        }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.t("vpn_loading"); font.pixelSize: Theme.fsCaption; color: Theme.textSecondary }
                    }
                }

                Item { width: parent.width; height: 8 }
            }
        }
    }

    // ── VPN connection row ────────────────────────────────────────────────────
    component VPNRow: Item {
        id: vRow
        required property var con   // { name, active, busy }
        height: 54

        property bool _wasActive: false
        onConChanged: {
            if (con.active && !_wasActive) pulseAnim.restart()
            _wasActive = con.active
        }

        // Card background
        Rectangle {
            id: card; anchors.fill: parent; radius: Theme.cornerRadius
            color: vRow.con.active
                ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.08)
                : vHov.hovered ? Theme.itemHover : "transparent"
            border.color: vRow.con.active
                ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.22)
                : Theme.cardBorder
            border.width: 0
            Behavior on color        { ColorAnimation { duration: Theme.animNormal } }
            Behavior on border.color { ColorAnimation { duration: Theme.animNormal } }

            SequentialAnimation {
                id: pulseAnim; running: false
                ColorAnimation { target: card; to: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30); duration: Theme.animFast }
                ColorAnimation { target: card; to: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.08); duration: 500; easing.type: Easing.OutCubic }
            }
        }

        Row {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 12

            // Shield glyph
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰦝"; font.family: Theme.iconFont; font.pixelSize: 20
                color: vRow.con.active
                    ? Theme.active
                    : vRow.con.busy
                        ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.5)
                        : Theme.textMuted
                Behavior on color { ColorAnimation { duration: Theme.animNormal } }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 4

                Text {
                    text: vRow.con.name; font.pixelSize: Theme.fsBody
                    font.weight: vRow.con.active ? Font.Medium : Font.Normal
                    color: vRow.con.active ? Theme.text : Theme.textSecondary
                    width: 160; elide: Text.ElideRight
                }
                Text {
                    font.pixelSize: Theme.fsCaption
                    text: vRow.con.busy
                        ? (vRow.con.active
                            ? (I18n.lang === "es" ? "Desconectando…" : "Disconnecting…")
                            : (I18n.lang === "es" ? "Conectando…" : "Connecting…"))
                        : (vRow.con.active
                            ? (I18n.lang === "es" ? "Conectada" : "Connected")
                            : (I18n.lang === "es" ? "Desconectada" : "Disconnected"))
                    color: vRow.con.busy
                        ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.60)
                        : vRow.con.active ? Theme.active : Theme.textMuted
                    Behavior on color { ColorAnimation { duration: Theme.animNormal } }
                }
            }
        }

        // Right: spinner or status dot
        Item {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            width: 28; height: 28

            Text {
                anchors.centerIn: parent; visible: vRow.con.busy
                text: "○"; font.pixelSize: Theme.fsTitle; color: Theme.active
                SequentialAnimation on opacity {
                    running: root.visible && !Theme.reduceMotion && vRow.con.busy; loops: Animation.Infinite
                    NumberAnimation { to: 0.15; duration: Theme.animDurationSlow }
                    NumberAnimation { to: 1.0;  duration: Theme.animDurationSlow }
                }
            }

            Rectangle {
                anchors.centerIn: parent; visible: !vRow.con.busy
                width: 10; height: 10; radius: height / 2
                color: vRow.con.active
                    ? Theme.active
                    : vHov.hovered ? Theme.textSecondary : Theme.textMuted
                Behavior on color { ColorAnimation { duration: Theme.animNormal } }
            }
        }

        HoverHandler { id: vHov; cursorShape: Qt.PointingHandCursor }
        MouseArea {
            anchors.fill: parent
            enabled: !vRow.con.busy
            onClicked: vRow.con.active
                ? root._disconnect(vRow.con.name)
                : root._connect(vRow.con.name)
        }
    }
}
