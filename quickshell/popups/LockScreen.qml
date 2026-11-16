pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import "../components"
import "../services"

Scope {
    id: root

    readonly property string userName: Quickshell.env("USER") || "jojo"
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || (homeDir ? (homeDir + "/.cache") : "")
    readonly property string lockWallpaperPath: cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper_blurred.png") : ""
    readonly property string facePath: homeDir ? ("file://" + homeDir + "/.face") : ""
    readonly property bool isBentoPreset: ConfigService.lockscreenPreset === "caelestia-bento"

    property string passwordText: ""
    property string errorMessage: ""
    property bool authenticating: false
    property string _pendingPassword: ""

    property string weatherTemp: ""
    property string weatherCond: ""
    property string weatherIcon: ""
    property string wifiLabel: ""

    property string timeStr: formatTime(new Date())
    property string dateStr: formatDateEs(new Date())

    readonly property var activePlayer: {
        if (!Mpris.players || !Mpris.players.values) return null;
        for (let i = 0; i < Mpris.players.values.length; i++) {
            const p = Mpris.players.values[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return p;
        }
        return Mpris.players.values.length > 0 ? Mpris.players.values[0] : null;
    }
    readonly property bool isPlaying: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false

    function formatTime(d: date): string {
        const hh = String(d.getHours()).padStart(2, "0");
        const mm = String(d.getMinutes()).padStart(2, "0");
        return hh + " : " + mm;
    }

    function formatDateEs(d: date): string {
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
                        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        return days[d.getDay()] + ", " + d.getDate() + " de " + months[d.getMonth()] + " " + d.getFullYear();
    }

    function lock(): void {
        if (sessionLock.locked) return;
        root.passwordText = "";
        root.errorMessage = "";
        root.authenticating = false;
        root._pendingPassword = "";
        root.timeStr = formatTime(new Date());
        root.dateStr = formatDateEs(new Date());
        weatherView.reload();
        wifiProc.running = true;
        sessionLock.locked = true;
    }

    function unlock(): void {
        pam.abort();
        sessionLock.locked = false;
        root.passwordText = "";
        root.errorMessage = "";
        root.authenticating = false;
        root._pendingPassword = "";
    }

    function submitPassword(): void {
        if (root.authenticating) return;
        if (root.passwordText.length === 0) {
            root.errorMessage = "Contraseña requerida";
            return;
        }
        root.errorMessage = "";
        root.authenticating = true;
        root._pendingPassword = root.passwordText;
        if (pam.active) {
            if (pam.responseRequired) {
                pam.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        } else if (!pam.start()) {
            root.authenticating = false;
            root.errorMessage = "Error al iniciar PAM";
            root._pendingPassword = "";
        }
    }

    Timer {
        interval: 1000
        running: sessionLock.locked
        repeat: true
        onTriggered: {
            const now = new Date();
            root.timeStr = root.formatTime(now);
            root.dateStr = root.formatDateEs(now);
        }
    }

    Timer {
        interval: 1000
        running: sessionLock.locked && root.isPlaying && root.activePlayer !== null
        repeat: true
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionChanged) {
                root.activePlayer.positionChanged();
            }
        }
    }

    FileView {
        id: weatherView
        path: root.cacheDir + "/twili/weather.json"
        onLoaded: {
            try {
                const data = JSON.parse(weatherView.text());
                root.weatherTemp = data.temp || "";
                root.weatherCond = data.condition || "";
                root.weatherIcon = data.icon || "";
            } catch (e) {
                root.weatherTemp = "";
            }
        }
        onLoadFailed: {
            weatherRefreshProc.running = true;
        }
    }

    Process {
        id: weatherRefreshProc
        command: ["sh", "-c", "SCRIPT=\"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/scripts/weather.sh\"; [ -x \"$SCRIPT\" ] && \"$SCRIPT\" >/dev/null 2>&1"]
        onExited: code => {
            if (code === 0) weatherView.reload();
        }
    }

    Process {
        id: wifiProc
        command: ["sh", "-c", "nmcli -t -f active,ssid dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiLabel = text.trim();
            }
        }
    }

    PamContext {
        id: pam
        config: "login"
        user: root.userName

        onPamMessage: {
            if (pam.responseRequired && root._pendingPassword !== "") {
                pam.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        }

        onResponseRequiredChanged: {
            if (pam.responseRequired && root._pendingPassword !== "") {
                pam.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        }

        onCompleted: result => {
            root.authenticating = false;
            root._pendingPassword = "";
            if (result === PamResult.Success) {
                sessionLock.locked = false;
                root.passwordText = "";
                root.errorMessage = "";
            } else {
                root.errorMessage = pam.message !== "" ? pam.message : "Contraseña incorrecta";
                root.passwordText = "";
            }
        }

        onError: err => {
            root.authenticating = false;
            root._pendingPassword = "";
            root.errorMessage = "Error PAM: " + PamError.toString(err);
        }
    }

    component TelemetryRing: Item {
        id: ringItem
        required property string label
        required property string valueText
        required property real ratio
        required property color ringColor

        onRatioChanged: ringCanvas.requestPaint()

        Canvas {
            id: ringCanvas
            anchors.centerIn: parent
            width: 68
            height: 68
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const cx = width / 2;
                const cy = height / 2;
                const r = 27;
                ctx.lineWidth = 5;
                ctx.lineCap = "round";

                ctx.strokeStyle = Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.10);
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.stroke();

                const clamped = Math.max(0.02, Math.min(1, ringItem.ratio));
                ctx.strokeStyle = ringItem.ringColor;
                ctx.beginPath();
                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * clamped);
                ctx.stroke();
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 1
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ringItem.valueText
                font.family: Theme.fontMono
                font.pixelSize: 12
                font.bold: true
                color: Theme.textPrimary
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ringItem.label
                font.family: Theme.fontDisplay
                font.pixelSize: 9
                color: Theme.textSecondary
            }
        }
    }

    component PasswordPill: Rectangle {
        id: pillRoot
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        radius: 12
        color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, pillInput.activeFocus ? 0.11 : 0.07)
        border.color: root.errorMessage !== "" ? Theme.error : "transparent"
        border.width: root.errorMessage !== "" ? 1.5 : 0

        Behavior on color { ColorAnimation { duration: 140 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 8
            spacing: 8

            TextInput {
                id: pillInput
                Layout.fillWidth: true
                text: root.passwordText
                echoMode: TextInput.Password
                font.family: Theme.fontDisplay
                font.pixelSize: 13
                color: Theme.textPrimary
                clip: true
                focus: true
                enabled: !root.authenticating
                onTextEdited: root.passwordText = text
                onAccepted: root.submitPassword()

                Connections {
                    target: root
                    function onPasswordTextChanged(): void {
                        if (pillInput.text !== root.passwordText) {
                            pillInput.text = root.passwordText;
                        }
                    }
                }

                Component.onCompleted: Qt.callLater(() => pillInput.forceActiveFocus())

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: pillInput.text.length === 0 ? Text.AlignHCenter : Text.AlignLeft
                    visible: pillInput.text.length === 0
                    text: "Contraseña"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    color: Theme.textSecondary
                }
            }

            Rectangle {
                visible: pillInput.text.length > 0
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 12
                color: Theme.primary

                Text {
                    anchors.centerIn: parent
                    text: "→"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.textOnPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.submitPassword()
                }
            }
        }
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            id: lockSurface

            Rectangle {
                anchors.fill: parent
                color: Theme.background

                // Pre-blurred active wallpaper (zero live GPU blur)
                Image {
                    anchors.fill: parent
                    source: root.lockWallpaperPath
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }

                // ══════════════════════════════════════════════════════
                // PRESET 1: Notch Frame (Orgánico + 4 Esquinas)
                // ══════════════════════════════════════════════════════
                Item {
                    anchors.fill: parent
                    visible: !root.isBentoPreset

                    NotchFrameCanvas {
                        anchors.fill: parent
                        fillColor: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
                        strokeColor: Theme.outlineVariant
                        strokeWidth: 1.5
                        sideMargin: 92
                        topMargin: 72
                        bottomMargin: 72
                        topNotchWidth: Math.min(500, width * 0.36)
                        topNotchDepth: 103
                        bottomNotchWidth: Math.min(460, width * 0.36)
                        bottomNotchDepth: 84
                    }

                    // Top Notch: Clock & Localized Date
                    Column {
                        anchors.top: parent.top
                        anchors.topMargin: 28
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.timeStr
                            font.family: Theme.fontDisplay
                            font.pixelSize: 78
                            font.weight: Font.Bold
                            color: Theme.textPrimary
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.dateStr
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            color: Theme.textSecondary
                        }
                    }

                    // Top-Right: Battery, Wi-Fi, Layout & Lock
                    RowLayout {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 24
                        anchors.rightMargin: 92
                        spacing: 12

                        Text {
                            visible: root.wifiLabel !== ""
                            text: "󰤨 " + root.wifiLabel
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }

                        Text {
                            visible: BatteryService.hasBattery
                            text: (BatteryService.isCharging ? "+ " : "") + BatteryService.batteryPercent + "%"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }

                        Text {
                            text: "ES"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }

                        Text {
                            text: "󰌾"
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            color: Theme.primary
                        }
                    }

                    // Bottom Notch: Avatar + User + Session + Password Pill
                    ColumnLayout {
                        width: 340
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 26
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 10

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 14

                            Rectangle {
                                Layout.preferredWidth: 56
                                Layout.preferredHeight: 56
                                radius: 14
                                color: Theme.surfaceHigh
                                clip: true

                                Image {
                                    id: avatarImg
                                    anchors.fill: parent
                                    source: root.facePath
                                    fillMode: Image.PreserveAspectCrop
                                    visible: status === Image.Ready
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: avatarImg.status !== Image.Ready
                                    text: "󰀄"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 24
                                    color: Theme.primary
                                }
                            }

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    text: root.userName
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 20
                                    font.weight: Font.DemiBold
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: root.authenticating ? "Verificando..." : "Hyprland • Arch Linux"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    color: root.authenticating ? Theme.primary : Theme.textSecondary
                                }
                            }
                        }

                        PasswordPill {}

                        Text {
                            visible: root.errorMessage !== ""
                            Layout.alignment: Qt.AlignHCenter
                            text: root.errorMessage
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.error
                        }
                    }

                    // Bottom-Left: Weather or Compact Sysfetch + Swatches
                    RowLayout {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 92
                        anchors.bottomMargin: 16
                        spacing: 10

                        Text {
                            visible: root.weatherTemp !== ""
                            text: root.weatherIcon !== "" ? root.weatherIcon : "󰖕"
                            font.family: Theme.iconFont
                            font.pixelSize: 24
                            color: Theme.textPrimary
                        }

                        Column {
                            visible: root.weatherTemp !== ""
                            spacing: 1
                            Text {
                                text: root.weatherTemp
                                font.family: Theme.fontDisplay
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                            }
                            Text {
                                text: root.weatherCond
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.textSecondary
                            }
                        }

                        Column {
                            visible: root.weatherTemp === ""
                            spacing: 5
                            Text {
                                text: "Arch Linux • Hyprland"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: Theme.textSecondary
                            }
                            Row {
                                spacing: 5
                                Repeater {
                                    model: [Theme.primary, Theme.surfaceHigh, Theme.textPrimary, Theme.textSecondary, Theme.error]
                                    delegate: Rectangle {
                                        required property color modelData
                                        width: 9
                                        height: 9
                                        radius: 4.5
                                        color: modelData
                                    }
                                }
                            }
                        }
                    }

                    // Bottom-Right: Real MPRIS Mini-Player (hidden if no player)
                    RowLayout {
                        visible: root.activePlayer !== null && (root.activePlayer.trackTitle || "") !== ""
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 92
                        anchors.bottomMargin: 12
                        spacing: 10
                        width: 310

                        Rectangle {
                            Layout.preferredWidth: 48
                            Layout.preferredHeight: 48
                            radius: 10
                            color: Theme.surfaceHigh
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: root.activePlayer ? (root.activePlayer.trackArtUrl || "") : ""
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                Layout.fillWidth: true
                                text: root.activePlayer ? (root.activePlayer.trackTitle || "") : ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.activePlayer ? (root.activePlayer.trackArtist || "") : ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 3
                                    radius: 2
                                    color: Theme.surfaceHigh

                                    Rectangle {
                                        height: parent.height
                                        radius: 2
                                        color: Theme.primary
                                        width: {
                                            if (!root.activePlayer || !root.activePlayer.length || root.activePlayer.length <= 0) return 0;
                                            return parent.width * Math.min(1, Math.max(0, root.activePlayer.position / root.activePlayer.length));
                                        }
                                    }
                                }

                                Repeater {
                                    model: [
                                        { id: "prev", glyph: "󰒮" },
                                        { id: "play", glyph: root.isPlaying ? "󰏤" : "󰐊" },
                                        { id: "next", glyph: "󰒭" }
                                    ]
                                    delegate: Rectangle {
                                        id: mBtn
                                        required property var modelData
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 12
                                        color: mBtnMouse.containsMouse
                                            ? Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.14)
                                            : Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.06)
                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: mBtn.modelData.glyph
                                            font.family: Theme.iconFont
                                            font.pixelSize: 12
                                            color: Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: mBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (!root.activePlayer) return;
                                                if (mBtn.modelData.id === "prev") root.activePlayer.previous();
                                                else if (mBtn.modelData.id === "play") root.activePlayer.togglePlaying();
                                                else if (mBtn.modelData.id === "next") root.activePlayer.next();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════
                // PRESET 2: Caelestia Bento (3 Columnas Funcionales)
                // ══════════════════════════════════════════════════════
                Rectangle {
                    visible: root.isBentoPreset
                    anchors.centerIn: parent
                    width: Math.min(1080, parent.width - 96)
                    height: Math.min(580, parent.height - 96)
                    radius: 24
                    color: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.94)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 22
                        spacing: 16

                        // ── Columna Izquierda: Clima + Twili Fetch + MPRIS ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1
                            spacing: 12

                            // Clima
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 84
                                radius: 18
                                color: Theme.surfaceLow

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 12
                                    Text {
                                        text: root.weatherIcon !== "" ? root.weatherIcon : "󰖕"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 28
                                        color: Theme.primary
                                    }
                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            text: root.weatherTemp !== "" ? root.weatherTemp : "Local"
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 18
                                            font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: root.weatherCond !== "" ? root.weatherCond : "Sin datos de clima"
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                }
                            }

                            // Twili Fetch + Paleta HCT
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 18
                                color: Theme.surfaceLow

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 8

                                    Text {
                                        text: "Twili Fetch"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: Theme.primary
                                    }
                                    Text { text: "WM    Hyprland"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textPrimary }
                                    Text { text: "USER  " + root.userName; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textPrimary }
                                    Text { text: "OS    Arch Linux"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textSecondary }
                                    Text {
                                        visible: BatteryService.hasBattery
                                        text: "BATT  " + BatteryService.batteryPercent + "%"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        color: Theme.textSecondary
                                    }

                                    Item { Layout.fillHeight: true }

                                    Row {
                                        spacing: 7
                                        Repeater {
                                            model: [Theme.primary, Theme.surfaceBright, Theme.surfaceHigh, Theme.textPrimary, Theme.textSecondary, Theme.outline, Theme.error]
                                            delegate: Rectangle {
                                                required property color modelData
                                                width: 14
                                                height: 14
                                                radius: 7
                                                color: modelData
                                            }
                                        }
                                    }
                                }
                            }

                            // Reproductor MPRIS
                            Rectangle {
                                visible: root.activePlayer !== null && (root.activePlayer.trackTitle || "") !== ""
                                Layout.fillWidth: true
                                Layout.preferredHeight: 116
                                radius: 18
                                color: Theme.surfaceLow

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 58
                                        Layout.preferredHeight: 58
                                        radius: 12
                                        color: Theme.surfaceHigh
                                        clip: true
                                        Image {
                                            anchors.fill: parent
                                            source: root.activePlayer ? (root.activePlayer.trackArtUrl || "") : ""
                                            fillMode: Image.PreserveAspectCrop
                                            visible: status === Image.Ready
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.activePlayer ? (root.activePlayer.trackTitle || "") : ""
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.activePlayer ? (root.activePlayer.trackArtist || "") : ""
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
                                            color: Theme.textSecondary
                                            elide: Text.ElideRight
                                        }
                                        Row {
                                            spacing: 8
                                            Text {
                                                text: "󰒮"
                                                font.family: Theme.iconFont
                                                font.pixelSize: 14
                                                color: Theme.textSecondary
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.activePlayer) root.activePlayer.previous() }
                                            }
                                            Text {
                                                text: root.isPlaying ? "󰏤" : "󰐊"
                                                font.family: Theme.iconFont
                                                font.pixelSize: 16
                                                color: Theme.primary
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.activePlayer) root.activePlayer.togglePlaying() }
                                            }
                                            Text {
                                                text: "󰒭"
                                                font.family: Theme.iconFont
                                                font.pixelSize: 14
                                                color: Theme.textSecondary
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.activePlayer) root.activePlayer.next() }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Columna Central: Reloj + Avatar 104x104 + Contraseña ──
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1.15
                            radius: 20
                            color: Theme.surfaceLow

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 24
                                spacing: 14

                                Item { Layout.fillHeight: true }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.timeStr
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 64
                                    font.weight: Font.Bold
                                    color: Theme.textPrimary
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.dateStr
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    color: Theme.textSecondary
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 104
                                    Layout.preferredHeight: 104
                                    radius: 52
                                    color: Theme.surfaceHigh
                                    clip: true

                                    Image {
                                        id: bentoAvatarImg
                                        anchors.fill: parent
                                        source: root.facePath
                                        fillMode: Image.PreserveAspectCrop
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: bentoAvatarImg.status !== Image.Ready
                                        text: "󰀄"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 40
                                        color: Theme.primary
                                    }
                                }

                                Column {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 2
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.userName
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 18
                                        font.weight: Font.DemiBold
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.authenticating ? "Verificando..." : "Hyprland • Arch Linux"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: root.authenticating ? Theme.primary : Theme.textSecondary
                                    }
                                }

                                PasswordPill {}

                                Text {
                                    visible: root.errorMessage !== ""
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.errorMessage
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.error
                                }

                                Item { Layout.fillHeight: true }
                            }
                        }

                        // ── Columna Derecha: Anillos 2x2 + Notificaciones ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 200
                                radius: 18
                                color: Theme.surfaceLow

                                GridLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    columns: 2
                                    rowSpacing: 8
                                    columnSpacing: 8

                                    TelemetryRing {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        label: "CPU"
                                        valueText: Math.round(TelemetryService.cpuUsage) + "%"
                                        ratio: TelemetryService.cpuUsage / 100.0
                                        ringColor: Theme.primary
                                    }
                                    TelemetryRing {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        label: "Temp"
                                        valueText: TelemetryService.tempCpu > 0 ? (TelemetryService.tempCpu + "°") : "—"
                                        ratio: TelemetryService.tempCpu / 100.0
                                        ringColor: Theme.error
                                    }
                                    TelemetryRing {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        label: "RAM"
                                        valueText: Math.round(TelemetryService.ramUsage) + "%"
                                        ratio: TelemetryService.ramUsage / 100.0
                                        ringColor: Theme.primary
                                    }
                                    TelemetryRing {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        label: "Disco"
                                        valueText: ConfigService.diskRootPercent + "%"
                                        ratio: ConfigService.diskRootPercent / 100.0
                                        ringColor: Theme.textSecondary
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 18
                                color: Theme.surfaceLow

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 8

                                    Text {
                                        text: "Notificaciones (" + NotificationService.count + ")"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: Theme.textPrimary
                                    }

                                    Text {
                                        visible: NotificationService.count === 0
                                        text: "Sin notificaciones recientes"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        color: Theme.textSecondary
                                    }

                                    Repeater {
                                        model: NotificationService.list.slice(0, 3)
                                        delegate: Rectangle {
                                            id: nItem
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 44
                                            radius: 10
                                            color: Theme.surfaceHigh

                                            Column {
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                spacing: 1
                                                Text {
                                                    width: parent.width
                                                    text: (nItem.modelData.summary || nItem.modelData.appName || "")
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 11
                                                    font.weight: Font.DemiBold
                                                    color: Theme.textPrimary
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    width: parent.width
                                                    text: (nItem.modelData.body || "")
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 10
                                                    color: Theme.textSecondary
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }
                                    }

                                    Item { Layout.fillHeight: true }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
