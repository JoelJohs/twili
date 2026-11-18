pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import "../services"

// ============================================================
// Twili LockScreen — Split-Glass Bento HUD (Zero FBOs)
// ============================================================

Scope {
    id: root
    signal shakeRequested()

    readonly property string userName: Quickshell.env("USER") || "jojo"
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || (homeDir ? (homeDir + "/.cache") : "")
    readonly property string lockWallpaperPath: cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper_blurred.png") : ""
    readonly property bool isVideoWallpaper: /\.(mp4|webm|mkv)$/i.test(Theme.wallpaperPath || "")
    readonly property bool isGifWallpaper: /\.gif$/i.test(Theme.wallpaperPath || "")
    readonly property string sharpWallpaperPath: {
        const p = Theme.wallpaperPath || "";
        if (p !== "" && !/\.(mp4|webm|mkv|gif)$/i.test(p)) return "file://" + p;
        return cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper.png") : root.lockWallpaperPath;
    }
    readonly property string facePath: homeDir ? ("file://" + homeDir + "/.face") : ""

    property string passwordText: ""
    property string errorMessage: ""
    property bool authenticating: false
    property string _pendingPassword: ""
    property bool capsLockOn: false
    property string dividerState: "idle" // "idle" | "auth" | "error"

    property string weatherTemp: ""
    property string weatherCond: ""
    property string kbLayout: ""

    property date nowDate: new Date()
    readonly property string hoursStr: String(nowDate.getHours()).padStart(2, "0")
    readonly property string minsStr: String(nowDate.getMinutes()).padStart(2, "0")
    readonly property string dateStr: {
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
                        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        return days[nowDate.getDay()] + ", " + nowDate.getDate() + " de " + months[nowDate.getMonth()] + " " + nowDate.getFullYear();
    }

    readonly property var activePlayer: {
        if (!Mpris.players || !Mpris.players.values) return null;
        for (let i = 0; i < Mpris.players.values.length; i++) {
            const p = Mpris.players.values[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return p;
        }
        return Mpris.players.values.length > 0 ? Mpris.players.values[0] : null;
    }
    readonly property bool isPlaying: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false

    function lock(): void {
        if (sessionLock.locked) return;
        root.passwordText = "";
        root.errorMessage = "";
        root.authenticating = false;
        root._pendingPassword = "";
        root.dividerState = "idle";
        root.nowDate = new Date();
        Theme.screenLocked = true;
        weatherView.reload();
        kbProc.running = true;
        sessionLock.locked = true;
    }

    function unlock(): void {
        pam.abort();
        sessionLock.locked = false;
        Theme.screenLocked = false;
        root.passwordText = "";
        root.errorMessage = "";
        root.authenticating = false;
        root._pendingPassword = "";
        root.dividerState = "idle";
    }

    function submitPassword(): void {
        if (root.authenticating) return;
        if (root.passwordText.length === 0) return;
        root.errorMessage = "";
        root.authenticating = true;
        root.dividerState = "auth";
        root._pendingPassword = root.passwordText;
        if (pam.active) {
            if (pam.responseRequired) {
                pam.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        } else if (!pam.start()) {
            root.authenticating = false;
            root.dividerState = "error";
            root.errorMessage = "Error al iniciar PAM";
            root._pendingPassword = "";
            dividerResetTimer.restart();
        }
    }

    Timer {
        interval: 1000
        running: sessionLock.locked
        repeat: true
        onTriggered: root.nowDate = new Date()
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

    Timer {
        id: dividerResetTimer
        interval: 600
        repeat: false
        onTriggered: root.dividerState = "idle"
    }

    FileView {
        id: weatherView
        path: root.cacheDir + "/twili/weather.json"
        onLoaded: {
            try {
                const data = JSON.parse(weatherView.text());
                root.weatherTemp = data.temp || "";
                root.weatherCond = data.condition || "";
            } catch (e) {
                root.weatherTemp = "";
            }
        }
        onLoadFailed: weatherRefreshProc.running = true
    }

    Process {
        id: weatherRefreshProc
        command: ["sh", "-c", "SCRIPT=\"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/scripts/weather.sh\"; [ -x \"$SCRIPT\" ] && \"$SCRIPT\" >/dev/null 2>&1"]
        onExited: code => {
            if (code === 0) weatherView.reload();
        }
    }

    Process {
        id: kbProc
        command: ["sh", "-c", "hyprctl devices -j 2>/dev/null | jq -r '.keyboards[] | select(.main==true) | .active_keymap' | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (/latin\s*american/i.test(raw)) root.kbLayout = "LATAM";
                else if (/spanish/i.test(raw)) root.kbLayout = "ES";
                else if (/english.*us/i.test(raw)) root.kbLayout = "US";
                else root.kbLayout = raw ? raw.split(" ")[0].slice(0, 8) : "";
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
                Theme.screenLocked = false;
                root.passwordText = "";
                root.errorMessage = "";
                root.dividerState = "idle";
            } else {
                root.errorMessage = pam.message !== "" ? pam.message : "Contraseña incorrecta";
                root.passwordText = "";
                root.dividerState = "error";
                dividerResetTimer.restart();
                root.shakeRequested();
            }
        }

        onError: err => {
            root.authenticating = false;
            root._pendingPassword = "";
            root.errorMessage = "Error PAM: " + PamError.toString(err);
            root.dividerState = "error";
            dividerResetTimer.restart();
            root.shakeRequested();
        }
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            id: lockSurface

            Rectangle {
                id: surfaceRoot
                anchors.fill: parent
                color: Theme.background

                // 1. Sharp Base Wallpaper (~62% right side visible clean)
                Image {
                    id: sharpBg
                    property int fallbackStep: 0
                    anchors.fill: parent
                    source: {
                        if (fallbackStep === 0) return root.sharpWallpaperPath;
                        if (fallbackStep === 1 && root.cacheDir) return "file://" + root.cacheDir + "/twili/lock_wallpaper.png";
                        return root.lockWallpaperPath;
                    }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    onStatusChanged: {
                        if (status === Image.Error && fallbackStep < 2) fallbackStep += 1;
                    }
                }

                // Live wallpaper (video / gif) on the right side when locked
                AnimatedImage {
                    anchors.fill: parent
                    visible: root.isGifWallpaper
                    playing: sessionLock.locked && root.isGifWallpaper
                    source: root.isGifWallpaper ? ("file://" + Theme.wallpaperPath) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Loader {
                    anchors.fill: parent
                    active: sessionLock.locked && root.isVideoWallpaper
                    sourceComponent: Component {
                        Item {
                            Component.onCompleted: {
                                const src = ("file://" + Theme.wallpaperPath).replace(/"/g, '\\"');
                                const qmlStr = 'import QtQuick; import QtMultimedia; Item { anchors.fill: parent; MediaPlayer { source: "'
                                    + src + '"; loops: MediaPlayer.Infinite; videoOutput: vo; Component.onCompleted: play() } VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop } }';
                                try { Qt.createQmlObject(qmlStr, this, "LockLiveVideo"); } catch (e) {}
                            }
                        }
                    }
                }

                // 2. Left Frosted Split Panel (~38%) with pixel-aligned pre-blurred crop
                Item {
                    id: leftPanel
                    width: Math.max(400, parent.width * 0.38)
                    height: parent.height
                    clip: true

                    Image {
                        x: 0
                        y: 0
                        width: surfaceRoot.width
                        height: surfaceRoot.height
                        source: root.lockWallpaperPath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.surface
                        opacity: 0.52
                    }

                    Rectangle {
                        width: 1
                        height: parent.height
                        anchors.right: parent.right
                        color: root.dividerState === "error"
                            ? Theme.error
                            : (root.dividerState === "auth" ? Theme.accent : Qt.rgba(1, 1, 1, 0.14))
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    // 3. Bento HUD Card Column
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.min(360, parent.width * 0.84)
                        spacing: 14

                        // Card A: Hero Clock + Date + Weather
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: cardACol.implicitHeight + 32
                            radius: 20
                            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.10)

                            ColumnLayout {
                                id: cardACol
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 6

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 4

                                    Text {
                                        text: root.hoursStr
                                        font.family: Theme.fontMono
                                        font.pixelSize: 54
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        text: ":"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 48
                                        font.weight: Font.Light
                                        color: Theme.textSecondary
                                    }
                                    Text {
                                        text: root.minsStr
                                        font.family: Theme.fontMono
                                        font.pixelSize: 54
                                        font.weight: Font.Light
                                        color: Theme.accent
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.dateStr
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 13
                                    color: Theme.textSecondary
                                }

                                Rectangle {
                                    visible: root.weatherTemp !== ""
                                    Layout.alignment: Qt.AlignHCenter
                                    implicitWidth: weatherRow.implicitWidth + 16
                                    implicitHeight: 24
                                    radius: 12
                                    color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.08)

                                    RowLayout {
                                        id: weatherRow
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Text {
                                            text: root.weatherTemp + (root.weatherCond ? (" · " + root.weatherCond) : "")
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 11
                                            color: Theme.textPrimary
                                        }
                                    }
                                }
                            }
                        }

                        // Card B: Identity + Minimalist PAM Input
                        Rectangle {
                            id: authCard
                            Layout.fillWidth: true
                            implicitHeight: cardBCol.implicitHeight + 32
                            radius: 20
                            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.10)

                            property real shakeOffset: 0
                            transform: Translate { x: authCard.shakeOffset }

                            SequentialAnimation {
                                id: shakeAnim
                                NumberAnimation { target: authCard; property: "shakeOffset"; to: -8; duration: 30 }
                                NumberAnimation { target: authCard; property: "shakeOffset"; to: 8; duration: 30 }
                                NumberAnimation { target: authCard; property: "shakeOffset"; to: -5; duration: 30 }
                                NumberAnimation { target: authCard; property: "shakeOffset"; to: 0; duration: 30 }
                            }

                            Connections {
                                target: root
                                function onShakeRequested(): void { shakeAnim.restart(); }
                            }

                            ColumnLayout {
                                id: cardBCol
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 12

                                    // 56x56 circular avatar (zero FBOs: Canvas clip)
                                    Item {
                                        Layout.preferredWidth: 56
                                        Layout.preferredHeight: 56

                                        Image {
                                            id: avatarSrc
                                            visible: false
                                            source: root.facePath
                                            sourceSize.width: 112
                                            sourceSize.height: 112
                                            onStatusChanged: avatarCanvas.requestPaint()
                                        }

                                        Canvas {
                                            id: avatarCanvas
                                            anchors.fill: parent
                                            onPaint: {
                                                const ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);
                                                ctx.save();
                                                ctx.beginPath();
                                                ctx.arc(width / 2, height / 2, width / 2 - 1.5, 0, Math.PI * 2);
                                                ctx.clip();
                                                if (avatarSrc.status === Image.Ready) {
                                                    ctx.drawImage(avatarSrc, 0, 0, width, height);
                                                } else {
                                                    ctx.fillStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22);
                                                    ctx.fillRect(0, 0, width, height);
                                                }
                                                ctx.restore();
                                                ctx.strokeStyle = Theme.accent;
                                                ctx.lineWidth = 1.5;
                                                ctx.beginPath();
                                                ctx.arc(width / 2, height / 2, width / 2 - 1, 0, Math.PI * 2);
                                                ctx.stroke();
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: avatarSrc.status !== Image.Ready
                                            text: root.userName.slice(0, 1).toUpperCase()
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 20
                                            font.bold: true
                                            color: Theme.accent
                                        }
                                    }

                                    Text {
                                        text: root.userName
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 16
                                        font.weight: Font.DemiBold
                                        color: Theme.textPrimary
                                    }
                                }

                                // Minimalist password pill (centered dots, no placeholder noise)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 40
                                    radius: 20
                                    color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.08)
                                    border.width: (root.errorMessage !== "" || pwdField.text.length > 0 || pwdField.activeFocus) ? 1.5 : 1
                                    border.color: root.errorMessage !== ""
                                        ? Theme.error
                                        : (pwdField.text.length > 0 ? Theme.accent : Qt.rgba(1, 1, 1, 0.14))

                                    TextInput {
                                        id: pwdField
                                        anchors.fill: parent
                                        anchors.leftMargin: 16
                                        anchors.rightMargin: 16
                                        horizontalAlignment: TextInput.AlignHCenter
                                        verticalAlignment: TextInput.AlignVCenter
                                        echoMode: TextInput.Password
                                        text: root.passwordText
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 14
                                        color: Theme.textPrimary
                                        clip: true
                                        focus: true
                                        enabled: !root.authenticating
                                        onTextEdited: root.passwordText = text
                                        onAccepted: root.submitPassword()
                                        Keys.onPressed: event => {
                                            if (event.key === Qt.Key_CapsLock) {
                                                root.capsLockOn = !root.capsLockOn;
                                            }
                                        }

                                        Connections {
                                            target: root
                                            function onPasswordTextChanged(): void {
                                                if (pwdField.text !== root.passwordText) {
                                                    pwdField.text = root.passwordText;
                                                }
                                            }
                                        }

                                        Component.onCompleted: Qt.callLater(() => pwdField.forceActiveFocus())
                                    }
                                }

                                Text {
                                    visible: root.capsLockOn || root.errorMessage !== ""
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.errorMessage !== "" ? root.errorMessage : "Caps Lock activo"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    color: root.errorMessage !== "" ? Theme.error : Theme.accent
                                }
                            }
                        }

                        // Card C: MPRIS Media (if active) + Private Telemetry Pills
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: cardCCol.implicitHeight + 28
                            radius: 20
                            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.10)

                            ColumnLayout {
                                id: cardCCol
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                // MPRIS block
                                ColumnLayout {
                                    visible: root.activePlayer !== null && ((root.activePlayer.trackTitle || "") !== "" || root.isPlaying)
                                    Layout.fillWidth: true
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Rectangle {
                                            Layout.preferredWidth: 42
                                            Layout.preferredHeight: 42
                                            radius: 10
                                            color: Theme.surfaceHigh
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: (root.activePlayer && root.activePlayer.trackArtUrl) ? root.activePlayer.trackArtUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                Layout.fillWidth: true
                                                text: (root.activePlayer && root.activePlayer.trackTitle) ? root.activePlayer.trackTitle : "Reproduciendo"
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 12
                                                font.bold: true
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: (root.activePlayer && root.activePlayer.trackArtist) ? root.activePlayer.trackArtist : ""
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 11
                                                color: Theme.textSecondary
                                                elide: Text.ElideRight
                                            }
                                        }

                                        RowLayout {
                                            spacing: 6
                                            Text {
                                                text: "⏮"
                                                font.pixelSize: 13
                                                color: Theme.textSecondary
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous()
                                                }
                                            }
                                            Text {
                                                text: root.isPlaying ? "⏸" : "▶"
                                                font.pixelSize: 14
                                                color: Theme.accent
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.activePlayer && root.activePlayer.canTogglePlaying) root.activePlayer.togglePlaying()
                                                }
                                            }
                                            Text {
                                                text: "⏭"
                                                font.pixelSize: 13
                                                color: Theme.textSecondary
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next()
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 3
                                        radius: 2
                                        color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.12)

                                        Rectangle {
                                            height: parent.height
                                            radius: 2
                                            color: Theme.accent
                                            width: {
                                                if (!root.activePlayer || !root.activePlayer.length || root.activePlayer.length <= 0) return 0;
                                                const ratio = Math.max(0, Math.min(1, (root.activePlayer.position || 0) / root.activePlayer.length));
                                                return parent.width * ratio;
                                            }
                                        }
                                    }
                                }

                                // Private Telemetry Pills (Battery + Notification count + Keyboard layout)
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 8

                                    Rectangle {
                                        visible: BatteryService.hasBattery
                                        implicitWidth: batTxt.implicitWidth + 16
                                        implicitHeight: 24
                                        radius: 12
                                        color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.08)
                                        Text {
                                            id: batTxt
                                            anchors.centerIn: parent
                                            text: (BatteryService.isCharging ? "⚡ " : "🔋 ") + BatteryService.batteryPercent + "%"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: Theme.textPrimary
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: notifTxt.implicitWidth + 16
                                        implicitHeight: 24
                                        radius: 12
                                        color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.08)
                                        Text {
                                            id: notifTxt
                                            anchors.centerIn: parent
                                            text: "🔔 " + NotificationService.count
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: NotificationService.count > 0 ? Theme.accent : Theme.textSecondary
                                        }
                                    }

                                    Rectangle {
                                        visible: root.kbLayout !== ""
                                        implicitWidth: kbTxt.implicitWidth + 16
                                        implicitHeight: 24
                                        radius: 12
                                        color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.08)
                                        Text {
                                            id: kbTxt
                                            anchors.centerIn: parent
                                            text: "⌨ " + root.kbLayout
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                }
                            }
                        }

                        // Bottom Power Controls (Suspend, Reboot, Shutdown)
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 18

                            Repeater {
                                model: [
                                    { label: "Suspender", icon: "⏾", cmd: ["systemctl", "suspend"] },
                                    { label: "Reiniciar", icon: "↻", cmd: ["systemctl", "reboot"] },
                                    { label: "Apagar", icon: "⏻", cmd: ["systemctl", "poweroff"] }
                                ]

                                delegate: ColumnLayout {
                                    id: pwrItem
                                    required property var modelData
                                    spacing: 4

                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.preferredWidth: 34
                                        Layout.preferredHeight: 34
                                        radius: 17
                                        color: pwrMouse.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : "transparent"
                                        border.width: 1
                                        border.color: pwrMouse.containsMouse ? Theme.accent : Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.4)

                                        Text {
                                            anchors.centerIn: parent
                                            text: pwrItem.modelData.icon
                                            font.pixelSize: 14
                                            color: pwrMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: pwrMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(pwrItem.modelData.cmd)
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: pwrItem.modelData.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        color: Theme.textSecondary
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
