import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import "../components"
import "../services"
import ".."

// ============================================================
// Twili Shell - QuickControl (Brain_Shell Right-Edge OSD Engine)
// Vertical sliders for Volume & Brightness melting seamlessly
// into the right screen border with Liquid Glass and auto-dismiss.
// ============================================================

PanelWindow {
    id: root

    readonly property int fw: Theme.cornerRadius
    readonly property int fh: Theme.cornerRadius
    readonly property int popupHeight: 495
    readonly property int popupWidth: 236

    WlrLayershell.namespace: "twili:quickcontrol"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: true

    readonly property bool isShellFullscreen: {
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.hasFullscreen) return true;
        if (Hyprland.activeToplevel && Hyprland.activeToplevel.fullscreen) return true;
        if (Hyprland.activeToplevel && Hyprland.activeToplevel.lastIpcObject && Hyprland.activeToplevel.lastIpcObject.fullscreen > 0) return true;
        return false;
    }

    mask: Region {
        item: root.isOpen ? backdropArea : (root.isShellFullscreen ? null : edgeTriggerStrip)
    }

    // ── Fullscreen Backdrop (Click outside to close) ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Escape"
        onActivated: root.close()
    }

    // ── Edge Hover Hotspot (1000ms Dwell Guard, Disabled in Fullscreen) ──
    Timer {
        id: hoverDwellTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (edgeHover.hovered && !root.isShellFullscreen) {
                root.open();
            }
        }
    }

    Item {
        id: edgeTriggerStrip
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: root.popupHeight

        HoverHandler {
            id: edgeHover
            enabled: !root.isShellFullscreen
            onHoveredChanged: {
                if (hovered) {
                    hoverDwellTimer.restart();
                } else {
                    hoverDwellTimer.stop();
                }
            }
        }
    }

    property bool isOpen: false
    property bool triggerHovered: false

    function open() {
        autoDismissTimer.stop();
        hoverDwellTimer.stop();
        root.isOpen = true;
        Qt.callLater(() => {
            sizer.forceActiveFocus();
        });
    }

    function close() {
        autoDismissTimer.stop();
        hoverDwellTimer.stop();
        root.isOpen = false;
        root.triggerHovered = false;
    }

    function toggle() {
        if (root.isOpen) root.close();
        else root.open();
    }

    // Auto-dismiss single-shot timer for OSD key changes
    Timer {
        id: autoDismissTimer
        interval: 1800
        repeat: false
        onTriggered: {
            root.isOpen = false;
        }
    }

    function pingOsd() {
        root.isOpen = true;
        autoDismissTimer.restart();
    }

    // ── Audio State ───────────────────────────────────────────
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    readonly property real currentVolume: (root.sink && root.sink.audio) ? root.sink.audio.volume : 0.0
    readonly property bool currentMuted: (root.sink && root.sink.audio) ? root.sink.audio.muted : false

    // ── Brightness State (Centralized via BrightnessService) ───
    onIsOpenChanged: {
        if (root.isOpen) {
            BrightnessService.refresh();
            Qt.callLater(() => {
                sizer.forceActiveFocus();
            });
        }
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "quickcontrol"

        function ping() {
            root.pingOsd();
        }

        function toggle() {
            root.toggle();
        }

        function show() {
            root.open();
        }

        function hide() {
            root.close();
        }

        function showVolume(val: real) {
            if (root.sink && root.sink.ready) {
                root.sink.audio.volume = Math.max(0.0, Math.min(1.5, val / 100));
            }
            root.pingOsd();
        }

        function showBrightness(val: real) {
            BrightnessService.updateFromOsd(val);
            root.pingOsd();
        }
    }

    // ── Sliding Layout ────────────────────────────────────────
    PopupSlide {
        id: slide
        anchors.fill: parent
        edge: "right"
        open: root.isOpen
        hoverEnabled: false
        triggerHovered: false
        onCloseRequested: {
            root.close();
        }

        Item {
            id: sizer
            focus: root.isOpen
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            width: root.popupWidth
            height: root.popupHeight

            // Block clicks on the panel from falling through to backdrop
            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            Keys.onEscapePressed: root.close()

            PopupShape {
                id: bg
                anchors.fill: parent
                attachedEdge: "right"
                color: Theme.islandSurface
                borderColor: Theme.islandSurfaceBorder
                borderWidth: Theme.borderStroke
                radius: Theme.cornerRadius
                flareWidth: root.fw
                flareHeight: root.fh
            }

            // Sliders & Gamer Mode Container
            Column {
                anchors {
                    fill: parent
                    topMargin: root.fh + 14
                    bottomMargin: root.fh + 12
                    leftMargin: 8
                    rightMargin: 12
                }
                spacing: 14
                anchors.horizontalCenter: parent.horizontalCenter

                // Sliders Row
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    // 1. Audio Slider
                    ChannelColumn {
                        maxValue: 1.5
                        label: "Audio"
                        icon: {
                            if (!root.sink || !root.sink.ready) return "󰕾";
                            if (root.sink.audio.muted) return "󰖁";
                            if (root.sink.audio.volume > 0.6) return "󰕾";
                            if (root.sink.audio.volume > 0.2) return "󰖀";
                            return "󰕿";
                        }
                        value: (root.sink && root.sink.ready) ? root.sink.audio.volume : 0
                        muted: (root.sink && root.sink.audio) ? Boolean(root.sink.audio.muted) : false
                        active: (root.sink && root.sink.ready) ? true : false

                        onVolumeChanged: v => {
                            if (root.sink && root.sink.ready) {
                                root.sink.audio.volume = v;
                                root.pingOsd();
                            }
                        }
                        onMuteToggled: {
                            if (root.sink && root.sink.ready) {
                                root.sink.audio.muted = !root.sink.audio.muted;
                                root.pingOsd();
                            }
                        }
                    }

                    // 2. Brightness Slider
                    ChannelColumn {
                        label: "Brillo"
                        icon: BrightnessService.icon
                        value: BrightnessService.brightness
                        muted: false
                        active: true

                        onVolumeChanged: v => {
                            BrightnessService.setBrightness(v * 100);
                            root.pingOsd();
                        }
                    }
                }

                // ── Bento Power & Asus Battery Care Card ─────────────
                Rectangle {
                    id: powerCard
                    width: parent.width
                    height: powerCardCol.implicitHeight + 16
                    radius: Theme.cornerRadius
                    color: Theme.surfaceHigh
                    border.color: Theme.cardBorder
                    border.width: 1

                    ColumnLayout {
                        id: powerCardCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 8
                        }
                        spacing: 8

                        // Fila 1: Salud de Batería Asus (Umbral 80%)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                                font.family: Theme.iconFont
                                font.pixelSize: 14
                                color: BatteryService.isCareMode ? Theme.accent : Theme.textPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: BatteryService.batteryPercent + "%"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: BatteryService.isCharging
                                        ? (BatteryService.isCareMode ? "Conectado (Límite 80%)" : "Cargando")
                                        : "En batería"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: careBtnText.implicitWidth + 12
                                Layout.preferredHeight: 22
                                radius: 11
                                color: BatteryService.isCareMode
                                    ? Theme.accent
                                    : (careMouse.containsMouse ? Theme.surfaceContainer : Theme.surfaceLow)
                                border.color: BatteryService.isCareMode ? Theme.accent : Theme.cardBorder
                                border.width: 1
                                opacity: BatteryService.isBusy ? 0.5 : 1.0

                                Text {
                                    id: careBtnText
                                    anchors.centerIn: parent
                                    text: "Límite 80%"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: BatteryService.isCareMode ? Theme.textOnPrimary : Theme.textPrimary
                                }

                                MouseArea {
                                    id: careMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !BatteryService.isBusy
                                    cursorShape: BatteryService.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                                    onClicked: BatteryService.toggleThreshold()
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.cardBorder
                        }

                        // Fila 2: Perfil Térmico + Auto AC
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    Layout.fillWidth: true
                                    text: ConfigService.gamerModeActive ? "Perfil (Gamer)" : "Perfil Térmico"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: ConfigService.gamerModeActive ? Theme.accent : Theme.textSecondary
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    Layout.preferredWidth: autoAcText.implicitWidth + 10
                                    Layout.preferredHeight: 18
                                    radius: 9
                                    color: ConfigService.autoPowerProfile
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                        : Theme.surfaceLow
                                    border.color: ConfigService.autoPowerProfile ? Theme.accent : Theme.cardBorder
                                    border.width: 1

                                    Text {
                                        id: autoAcText
                                        anchors.centerIn: parent
                                        text: "Auto AC"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: ConfigService.autoPowerProfile ? Theme.accent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ConfigService.autoPowerProfile = !ConfigService.autoPowerProfile
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                opacity: ConfigService.gamerModeActive ? 0.45 : 1.0

                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "Ahorro" },
                                        { id: "balanced", label: "Balance" },
                                        { id: "performance", label: "Turbo" }
                                    ]

                                    delegate: Rectangle {
                                        id: profSeg
                                        required property var modelData
                                        required property int index
                                        readonly property bool active: ConfigService.activePowerProfile === profSeg.modelData.id

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24
                                        radius: 8
                                        color: profSeg.active
                                            ? Theme.accent
                                            : (profMouse.containsMouse ? Theme.surfaceContainer : Theme.surfaceLow)
                                        border.color: profSeg.active ? Theme.accent : Theme.cardBorder
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: profSeg.modelData.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 9
                                            font.bold: profSeg.active
                                            color: profSeg.active ? Theme.textOnPrimary : Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: profMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !ConfigService.gamerModeActive
                                            cursorShape: ConfigService.gamerModeActive ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                                            onClicked: ConfigService.setPowerProfile(profSeg.modelData.id)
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

    // ── Reusable ChannelColumn Component ─────────────────────
    component ChannelColumn: Item {
        id: col

        property string label: ""
        property string icon: ""
        property real value: 0.0
        property real maxValue: 1.0
        property bool muted: false
        property bool active: false

        readonly property int trackHeight: 180
        readonly property int barW: 24
        readonly property int thumbD: barW - 6

        signal volumeChanged(real value)
        signal muteToggled()

        implicitWidth: inner.implicitWidth
        implicitHeight: inner.implicitHeight

        readonly property string pctText: active ? Math.round(value * 100) + "%" : "--%"

        Column {
            id: inner
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: col.pctText
                color: col.muted ? Theme.textMuted : ((col.maxValue > 1.0 && col.value > 1.0) ? Theme.error : Theme.textPrimary)
                font.family: Theme.fontDisplay
                font.pixelSize: 13
                font.bold: true
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: col.barW
                height: col.trackHeight

                Rectangle {
                    id: track
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.rgba(1, 1, 1, 0.10)
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    // Base fill bar (0 - 100%)
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: {
                            if (col.value <= 0) return 0;
                            var ratio = (col.maxValue > 1.0) ? (Math.min(1.0, col.value) / col.maxValue) : Math.min(1.0, col.value);
                            return Math.max(parent.radius * 2, parent.height * ratio);
                        }
                        radius: parent.radius
                        color: col.muted ? Theme.textMuted : Theme.accent
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on height { NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                    }

                    // Over-amplification boost fill (100% - 150%)
                    Rectangle {
                        visible: !col.muted && col.maxValue > 1.0 && col.value > 1.0
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(track.height * (1.0 / col.maxValue))
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Math.max(0, track.height * Math.min((col.maxValue - 1.0) / col.maxValue, (col.value - 1.0) / col.maxValue))
                        radius: parent.radius
                        color: Theme.error
                        Behavior on height { NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                    }

                    // 100% marker line
                    Rectangle {
                        visible: col.maxValue > 1.0
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(track.height * (1.0 / col.maxValue)) - 1
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        color: Qt.rgba(1, 1, 1, 0.45)
                    }

                    // Thumb
                    Rectangle {
                        id: thumb
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: col.thumbD
                        height: width
                        radius: width / 2
                        color: col.muted ? Theme.textMuted : ((col.maxValue > 1.0 && col.value > 1.0) ? Theme.error : "#ffffff")
                        y: {
                            var travel = track.height - height;
                            var frac = Math.max(0.0, Math.min(1.0, col.value / col.maxValue));
                            return Math.max(0, Math.min(travel, (1.0 - frac) * travel));
                        }
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeVerCursor
                        function calc(my) {
                            var travel = track.height - thumb.height;
                            var frac = Math.max(0.0, Math.min(1.0, 1.0 - (my - thumb.height / 2) / travel));
                            return frac * col.maxValue;
                        }
                        onPressed: col.volumeChanged(calc(mouseY))
                        onPositionChanged: if (pressed) col.volumeChanged(calc(mouseY))
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            var step = 0.05;
                            var delta = event.angleDelta.y > 0 ? step : -step;
                            col.volumeChanged(Math.max(0.0, Math.min(col.maxValue, col.value + delta)));
                        }
                    }
                }
            }

            // Icon & Mute Toggle
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: col.barW + 16
                height: 28
                radius: Theme.cornerRadius - 6
                color: col.muted
                       ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22)
                       : Qt.rgba(Theme.islandSurfaceBorder.r, Theme.islandSurfaceBorder.g, Theme.islandSurfaceBorder.b, 0.08)
                border.color: col.muted ? Theme.error : Theme.islandSurfaceBorder
                border.width: 1
                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: col.muted ? Theme.error : Theme.textPrimary
                    text: col.icon
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: col.muteToggled()
                }
            }

            // Label
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: col.label
                color: Theme.textMuted
                font.family: Theme.fontDisplay
                font.pixelSize: 10
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 0.8
                elide: Text.ElideRight
                width: col.barW + 40
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
