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
            root.errorMessage = "Introduce tu contraseña";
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
            root.errorMessage = "No se pudo iniciar PAM";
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

                // Continuous perimeter chassis with smooth concave notches (zero FBOs)
                NotchFrameCanvas {
                    anchors.fill: parent
                    fillColor: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
                    strokeColor: Theme.outlineVariant
                    strokeWidth: 1.5
                    sideMargin: 54
                    topMargin: 54
                    bottomMargin: 78
                    topNotchWidth: Math.min(440, width * 0.34)
                    topNotchDepth: 96
                    bottomNotchWidth: Math.min(460, width * 0.36)
                    bottomNotchDepth: 108
                }

                // ── Top Notch: Clock & Localized Date ─────────────────
                Column {
                    anchors.top: parent.top
                    anchors.topMargin: 20
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.timeStr
                        font.family: Theme.fontDisplay
                        font.pixelSize: 74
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

                // ── Top-Right: System Status (Battery, Wi-Fi, Lock) ──
                RowLayout {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 16
                    anchors.rightMargin: 54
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
                        text: (BatteryService.isCharging ? "󰂄 " : "󰁹 ") + BatteryService.batteryPercent + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }

                    Text {
                        text: "󰌾"
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        color: Theme.primary
                    }
                }

                // ── Bottom Notch: Avatar + Greeting + Password ────────
                ColumnLayout {
                    width: 340
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 28
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 46
                            radius: 12
                            color: Theme.surfaceHigh
                            border.color: Theme.primary
                            border.width: 1.5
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
                                font.family: Theme.fontMono
                                font.pixelSize: 22
                                color: Theme.primary
                            }
                        }

                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: "Bienvenido, " + root.userName
                                font.family: Theme.fontDisplay
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                            }
                            Text {
                                text: root.authenticating ? "Verificando..." : "Sesión Hyprland"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: root.authenticating ? Theme.primary : Theme.textSecondary
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 10
                        color: Theme.surfaceHigh
                        border.color: root.errorMessage !== "" ? Theme.error : (pwdInput.activeFocus ? Theme.primary : Theme.outlineVariant)
                        border.width: root.errorMessage !== "" ? 1.5 : 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 8
                            spacing: 8

                            TextInput {
                                id: pwdInput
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
                                        if (pwdInput.text !== root.passwordText) {
                                            pwdInput.text = root.passwordText;
                                        }
                                    }
                                }

                                Component.onCompleted: Qt.callLater(() => pwdInput.forceActiveFocus())

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: pwdInput.text.length === 0
                                    text: "Introduce tu contraseña..."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    color: Theme.textSecondary
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 7
                                color: Theme.primary

                                Text {
                                    anchors.centerIn: parent
                                    text: "→"
                                    font.pixelSize: 13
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

                    Text {
                        visible: root.errorMessage !== ""
                        Layout.alignment: Qt.AlignHCenter
                        text: root.errorMessage
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.error
                    }
                }

                // ── Bottom-Left: Weather Widget ───────────────────────
                RowLayout {
                    visible: root.weatherTemp !== ""
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 54
                    anchors.bottomMargin: 16
                    spacing: 10

                    Text {
                        text: root.weatherIcon !== "" ? root.weatherIcon : "󰖕"
                        font.family: Theme.fontMono
                        font.pixelSize: 26
                        color: Theme.textPrimary
                    }

                    Column {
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
                }

                // ── Bottom-Right: Real MPRIS Mini-Player ──────────────
                RowLayout {
                    visible: root.activePlayer !== null && (root.activePlayer.trackTitle || "") !== ""
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 54
                    anchors.bottomMargin: 12
                    spacing: 10
                    width: 300

                    Rectangle {
                        Layout.preferredWidth: 46
                        Layout.preferredHeight: 46
                        radius: 8
                        color: Theme.surfaceHigh
                        border.color: Theme.outlineVariant
                        border.width: 1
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
                            spacing: 8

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

                            Text {
                                text: "󰒮"
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                color: Theme.textSecondary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.activePlayer) root.activePlayer.previous()
                                }
                            }

                            Text {
                                text: root.isPlaying ? "󰏤" : "󰐊"
                                font.family: Theme.fontMono
                                font.pixelSize: 15
                                color: Theme.textPrimary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.activePlayer) root.activePlayer.togglePlaying()
                                }
                            }

                            Text {
                                text: "󰒭"
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                color: Theme.textSecondary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.activePlayer) root.activePlayer.next()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
