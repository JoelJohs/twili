import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

// ============================================================
// Twili Shell Quick Settings / Control Center (Dynamic Island)
// Features:
// - Overlay Layer: exclusionMode: ExclusionMode.Ignore
//   (strictly zero tiling resize on Hyprland open windows).
// - Zero Polling: Event-driven via Quickshell.Bluetooth & Pipewire;
//   Wi-Fi queried on-demand only when panel is visible.
// - Strict Contrast: Semantic tokens from Theme.qml, zero cascade opacity.
// - Hardware Toggles: Wi-Fi, Bluetooth, Do Not Disturb (DND).
// - Audio Section: Master volume slider + Sink selector (Pipewire nodes).
// - Session Actions: Lock (hyprlock), Suspend, Reboot, Poweroff.
// - IPC: 'quickshell ipc call quicksettings toggle/show/hide'
// - Keyboard Dismiss: Escape key closes panel.
// ============================================================

PanelWindow {
    id: root

    property var notificationsRef: null
    property var dynamicIslandRef: null
    property var launcherRef: null
    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:quicksettings"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.quickSettingsVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        right: true
    }
    margins {
        top: 48
        right: 16
    }

    implicitWidth: 400
    implicitHeight: panelCard.implicitHeight + 10
    color: "transparent"
    visible: root.quickSettingsVisible

    mask: Region {
        item: root.quickSettingsVisible ? panelCard : null
    }

    // ── Panel State ───────────────────────────────────────────
    property bool quickSettingsVisible: false
    property bool dnd: notificationsRef ? notificationsRef.dnd : false
    property bool sinksExpanded: false

    function open(): void {
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState === "expanded") {
            root.dynamicIslandRef.collapseToIdle();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        root.quickSettingsVisible = true;
        root.sinksExpanded = false;
        root.refreshWifi();
        panelCard.forceActiveFocus();
    }

    function close(): void {
        root.quickSettingsVisible = false;
        root.sinksExpanded = false;
    }

    function toggle(): void {
        if (root.quickSettingsVisible) {
            root.close();
        } else {
            root.open();
        }
    }

    function toggleDnd(): void {
        if (root.notificationsRef) {
            root.notificationsRef.dnd = !root.notificationsRef.dnd;
            root.dnd = root.notificationsRef.dnd;
        } else {
            root.dnd = !root.dnd;
        }
    }

    // ── Wi-Fi State & Management (On-Demand) ──────────────────
    property bool wifiEnabled: true
    property string wifiSsid: ""

    Process {
        id: wifiCheckProc
        command: [
            "sh", "-c",
            "nmcli radio wifi && (nmcli -t -f ACTIVE,SSID dev wifi | grep -E '^(sí|yes):' | head -n 1 || true)"
        ]
        running: false
        stdout: SplitParser {
            onRead: data => {
                var lines = data.trim().split("\n");
                if (lines.length > 0 && lines[0].length > 0) {
                    root.wifiEnabled = (lines[0].trim() === "enabled");
                }
                if (lines.length > 1 && lines[1].length > 0) {
                    var parts = lines[1].split(":");
                    root.wifiSsid = parts.slice(1).join(":");
                } else {
                    root.wifiSsid = "";
                }
            }
        }
    }

    function refreshWifi(): void {
        wifiCheckProc.running = false;
        wifiCheckProc.running = true;
    }

    function toggleWifi(): void {
        var target = !root.wifiEnabled;
        root.wifiEnabled = target;
        Quickshell.execDetached(["nmcli", "radio", "wifi", target ? "on" : "off"]);
        wifiRefreshTimer.restart();
    }

    Timer {
        id: wifiRefreshTimer
        interval: 600
        repeat: false
        running: false
        onTriggered: root.refreshWifi()
    }

    // ── Bluetooth State & Management (Native Quickshell) ──────
    readonly property bool bluetoothAvailable: (Bluetooth.adapters ? Bluetooth.adapters.values.length > 0 : false)
    readonly property bool bluetoothEnabled: (Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false)
    readonly property int bluetoothConnectedCount: {
        if (!Bluetooth.devices) return 0;
        return Bluetooth.devices.values.filter(d => d.connected).length;
    }

    function toggleBluetooth(): void {
        if (Bluetooth.defaultAdapter) {
            Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
        } else {
            Quickshell.execDetached(["bluetoothctl", "power", root.bluetoothEnabled ? "off" : "on"]);
        }
    }

    // ── Audio State & Management (Pipewire) ───────────────────
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    readonly property real volume: Pipewire.defaultAudioSink?.audio?.volume ?? 0.0
    readonly property bool muted: Pipewire.defaultAudioSink?.audio?.muted ?? false
    readonly property string currentSinkName: {
        var s = Pipewire.defaultAudioSink;
        if (!s) return "Dispositivo de audio";
        return s.description || s.name || "Altavoces / Auriculares";
    }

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
        root.sinksExpanded = false;
    }

    // ── Session Management (UWSM / systemctl) ─────────────────
    function lockSession(): void {
        root.close();
        Quickshell.execDetached(["hyprlock"]);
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

        function toggle(): void {
            root.toggle();
        }

        function show(): void {
            root.open();
        }

        function hide(): void {
            root.close();
        }
    }

    // ── Bento Grid Main Container ─────────────────────────────
    Rectangle {
        id: panelCard
        anchors.top: parent.top
        anchors.right: parent.right
        width: 400
        implicitHeight: cardContent.implicitHeight + 28
        radius: 18
        clip: true

        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        focus: true
        Keys.onEscapePressed: root.close()

        ColumnLayout {
            id: cardContent
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 14
            spacing: 12

            // 1. Header Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    font.family: root.iconFont
                    font.pixelSize: 16
                    color: Theme.accent
                    text: "󰒓"
                }

                Text {
                    Layout.fillWidth: true
                    text: "Panel de control"
                    color: Theme.textPrimary
                    font.pixelSize: 14
                    font.bold: true
                }

                // Close Button
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 13
                    color: closeArea.containsMouse ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 13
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

            // 2. Hardware Toggles Grid (Bento cards)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Wi-Fi Toggle Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: 12
                    color: root.wifiEnabled ? Theme.itemSelected : Theme.itemHover
                    border.color: root.wifiEnabled ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 20
                            color: root.wifiEnabled ? Theme.accent : Theme.textMuted
                            text: root.wifiEnabled ? "󰤨" : "󰤮"
                        }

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
                                text: root.wifiEnabled ? (root.wifiSsid.length > 0 ? root.wifiSsid : "Conectado") : "Desactivado"
                                color: Theme.textSecondary
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleWifi()
                    }
                }

                // Bluetooth Toggle Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: 12
                    color: root.bluetoothEnabled ? Theme.itemSelected : Theme.itemHover
                    border.color: root.bluetoothEnabled ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 20
                            color: root.bluetoothEnabled ? Theme.accent : Theme.textMuted
                            text: root.bluetoothEnabled ? "󰂯" : "󰂲"
                        }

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
                                text: root.bluetoothEnabled ? (root.bluetoothConnectedCount > 0 ? (root.bluetoothConnectedCount + " disp.") : "Activo") : "Desactivado"
                                color: Theme.textSecondary
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleBluetooth()
                    }
                }

                // DND Toggle Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: 12
                    color: root.dnd ? Theme.itemSelected : Theme.itemHover
                    border.color: root.dnd ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 20
                            color: root.dnd ? Theme.accent : Theme.textMuted
                            text: root.dnd ? "󰂛" : "󰂚"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: "No molestar"
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.dnd ? "Silenciado" : "Normal"
                                color: Theme.textSecondary
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleDnd()
                    }
                }
            }

            // 3. Audio & Volume Bento Section
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: audioCol.implicitHeight + 20
                radius: 14
                color: Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.04) : Qt.rgba(0.0, 0.0, 0.0, 0.03)
                border.color: Theme.islandSurfaceBorder
                border.width: 1

                ColumnLayout {
                    id: audioCol
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 10
                    spacing: 8

                    // Volume Header & Percentage
                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "Volumen principal"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: root.muted ? "Silenciado" : Math.round(root.volume * 100) + "%"
                            color: root.muted ? Theme.textMuted : Theme.accent
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    // Volume Slider Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        // Mute Icon Button
                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 8
                            color: muteArea.containsMouse ? Theme.itemHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: root.muted ? Theme.textMuted : Theme.accent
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

                        // Interactive Slider Track
                        Rectangle {
                            id: sliderTrack
                            Layout.fillWidth: true
                            implicitHeight: 8
                            radius: 4
                            color: Theme.surfaceContainer

                            // Base fill (0% - 100%)
                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                width: Math.max(0, Math.min(sliderTrack.width * (1.0 / 1.5), sliderTrack.width * (root.muted ? 0 : (root.volume / 1.5))))
                                radius: 4
                                color: root.muted ? Theme.error : Theme.accent
                            }

                            // Over-amplification boost fill (100% - 150%)
                            Rectangle {
                                visible: !root.muted && root.volume > 1.0
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                x: sliderTrack.width * (1.0 / 1.5)
                                width: Math.max(0, Math.min(sliderTrack.width * (0.5 / 1.5), sliderTrack.width * ((root.volume - 1.0) / 1.5)))
                                radius: 4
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
                                x: Math.max(0, Math.min(sliderTrack.width - 14, sliderTrack.width * (root.muted ? 0 : (root.volume / 1.5)) - 7))
                                anchors.verticalCenter: parent.verticalCenter
                                width: 14
                                height: 14
                                radius: 7
                                color: Theme.textPrimary
                                border.color: root.volume > 1.0 ? Theme.error : Theme.accent
                                border.width: 1
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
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

                    // Sink Selector Pill
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: 8
                        color: sinkPillArea.containsMouse ? Theme.itemHover : Theme.surfaceContainer
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 14
                                color: Theme.accent
                                text: "󰓃"
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.currentSinkName
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 12
                                color: Theme.textSecondary
                                text: root.sinksExpanded ? "󰅃" : "󰅀"
                            }
                        }

                        MouseArea {
                            id: sinkPillArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.sinksExpanded = !root.sinksExpanded
                        }
                    }

                    // Expanded Sinks List
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.sinksExpanded
                        spacing: 4

                        Repeater {
                            model: root.availableSinks

                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 32
                                radius: 6
                                color: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.id === modelData.id) ? Theme.itemSelected : (sinkItemArea.containsMouse ? Theme.itemHover : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 13
                                        color: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.id === modelData.id) ? Theme.accent : Theme.textMuted
                                        text: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.id === modelData.id) ? "󰄲" : "󰄱"
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.description || modelData.name || "Dispositivo"
                                        color: Theme.textPrimary
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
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
                }
            }

            // 4. Session Action Buttons (Bento Footer)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Lock button
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 44
                    radius: 10
                    color: lockArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.textPrimary
                            text: "󰌾"
                        }

                        Text {
                            text: "Bloquear"
                            color: Theme.textPrimary
                            font.pixelSize: 11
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
                    implicitHeight: 44
                    radius: 10
                    color: suspArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.textPrimary
                            text: "󰤄"
                        }

                        Text {
                            text: "Suspender"
                            color: Theme.textPrimary
                            font.pixelSize: 11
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
                    implicitHeight: 44
                    radius: 10
                    color: rebootArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.textPrimary
                            text: "󰑐"
                        }

                        Text {
                            text: "Reiniciar"
                            color: Theme.textPrimary
                            font.pixelSize: 11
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
                    implicitHeight: 44
                    radius: 10
                    color: pwrArea.containsMouse ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22) : Theme.itemHover
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: pwrArea.containsMouse ? Theme.error : Theme.textPrimary
                            text: "󰐥"
                        }

                        Text {
                            text: "Apagar"
                            color: pwrArea.containsMouse ? Theme.error : Theme.textPrimary
                            font.pixelSize: 11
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
