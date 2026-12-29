pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../"
import "../../components"
import "../../services"

// ============================================================
// Twili LockContent — 4-Style Lock Screen UI (Zero FBOs)
// Styles: side-card (default/fallback), notch-frame, caelestia-bento, minimal-center.
// Single shared password field across all styles; always visible and focused.
// ============================================================

Rectangle {
    id: surfaceRoot
    color: "#0e0e14"

    property bool locked: true
    property string preset: ConfigService.lockscreenPreset
    property string userName: Quickshell.env("USER") || ""
    property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || ((Quickshell.env("HOME") || "") ? ((Quickshell.env("HOME") || "") + "/.cache") : "")
    property string lockWallpaperPath: cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper_blurred.png") : ""
    property bool isVideoWallpaper: /\.(mp4|webm|mkv)$/i.test(Theme.wallpaperPath || "")
    property bool isGifWallpaper: /\.gif$/i.test(Theme.wallpaperPath || "")
    property string sharpWallpaperPath: {
        const p = Theme.wallpaperPath || "";
        if (p !== "" && !/\.(mp4|webm|mkv|gif)$/i.test(p)) return "file://" + p;
        return cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper.png") : surfaceRoot.lockWallpaperPath;
    }

    property string passwordText: ""
    property string errorMessage: ""
    property bool authenticating: false
    property bool capsLockOn: false
    property string dividerState: "idle" // "idle" | "auth" | "error"

    property string weatherTemp: ""
    property string weatherCond: ""
    property string kbLayout: ""

    property string hoursStr: String(new Date().getHours()).padStart(2, "0")
    property string minsStr: String(new Date().getMinutes()).padStart(2, "0")
    property string dateStr: {
        const d = new Date();
        if (I18n.lang === "en") {
            const daysEn = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
            const monthsEn = ["January", "February", "March", "April", "May", "June",
                              "July", "August", "September", "October", "November", "December"];
            return daysEn[d.getDay()] + ", " + monthsEn[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear();
        }
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
                        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        return days[d.getDay()] + ", " + d.getDate() + " de " + months[d.getMonth()] + " " + d.getFullYear();
    }

    property var activePlayer: null
    property bool isPlaying: false

    // Unknown or invalid preset always falls back safely to side-card
    readonly property string activePreset: {
        const p = surfaceRoot.preset || "side-card";
        if (p === "notch-frame" || p === "caelestia-bento" || p === "minimal-center" || p === "side-card") return p;
        return "side-card";
    }

    readonly property bool hasMedia: activePlayer !== null && ((activePlayer.trackTitle || "") !== "" || isPlaying)

    // Lighten accent when needed so minutes and icons always reach >= 4.5:1 on dark lock panels
    readonly property color lockAccent: {
        function lin(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
        function lum(r, g, b) { return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b); }
        var r = Theme.accent.r, g = Theme.accent.g, b = Theme.accent.b;
        for (var i = 0; i < 12 && lum(r, g, b) < 0.28; i++) {
            r = r + (1.0 - r) * 0.18;
            g = g + (1.0 - g) * 0.18;
            b = b + (1.0 - b) * 0.18;
        }
        return Qt.rgba(r, g, b, 1.0);
    }

    readonly property color lockError: {
        function lin(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
        function lum(r, g, b) { return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b); }
        var r = Theme.error.r, g = Theme.error.g, b = Theme.error.b;
        for (var i = 0; i < 12 && lum(r, g, b) < 0.26; i++) {
            r = r + (1.0 - r) * 0.20;
            g = g + (1.0 - g) * 0.20;
            b = b + (1.0 - b) * 0.20;
        }
        return Qt.rgba(r, g, b, 1.0);
    }

    readonly property string telemetryText: {
        const parts = [];
        if (BatteryService.hasBattery) parts.push((BatteryService.isCharging ? "⚡" : "") + BatteryService.batteryPercent + "%");
        parts.push(NotificationService.count + " " + (NotificationService.count === 1 ? I18n.t("lock_notif_one") : I18n.t("lock_notif_many")));
        if (surfaceRoot.kbLayout !== "") parts.push(surfaceRoot.kbLayout);
        return parts.join(" · ");
    }

    // Two-step confirmation for Reboot & Shutdown (3s timeout); Suspend stays direct
    property string confirmPowerId: ""
    Timer {
        id: confirmPowerTimer
        interval: 3000
        repeat: false
        onTriggered: surfaceRoot.confirmPowerId = ""
    }

    function handlePowerClick(kind: string, cmd: var): void {
        if (kind === "suspend") {
            surfaceRoot.confirmPowerId = "";
            Quickshell.execDetached(cmd);
            return;
        }
        if (surfaceRoot.confirmPowerId === kind) {
            surfaceRoot.confirmPowerId = "";
            confirmPowerTimer.stop();
            Quickshell.execDetached(cmd);
        } else {
            surfaceRoot.confirmPowerId = kind;
            confirmPowerTimer.restart();
        }
    }

    // Minimalist style pointer-reveal state (no loop animations)
    property bool pointerActive: false
    Timer {
        id: pointerHideTimer
        interval: 4000
        repeat: false
        onTriggered: surfaceRoot.pointerActive = false
    }

    // One-shot entrance (panel slides 24px in 350ms, then content fades in); 180ms exit on unlock
    property bool _entered: false
    property bool _contentEntered: false
    Timer {
        id: contentRevealTimer
        interval: 120
        repeat: false
        onTriggered: surfaceRoot._contentEntered = true
    }
    Component.onCompleted: {
        surfaceRoot._entered = true;
        contentRevealTimer.start();
        surfaceRoot.focusPassword();
    }

    readonly property alias passwordInput: pwdField

    signal passwordEdited(string text)
    signal passwordSubmitted()
    signal capsLockToggled()

    function triggerShake(): void {
        shakeAnim.restart();
    }

    function focusPassword(): void {
        Qt.callLater(function() { pwdField.forceActiveFocus(); });
    }

    onActivePresetChanged: surfaceRoot.focusPassword()

    // ── Reusable Subcomponents ──────────────────────────────────
    component PowerBar: Row {
        id: pBar
        property int buttonSize: 36
        property int itemSpacing: 22
        property bool showLabels: true
        spacing: itemSpacing

        Repeater {
            model: [
                { id: "suspend", labelKey: "lock_suspend",  cmd: ["systemctl", "suspend"] },
                { id: "reboot",  labelKey: "lock_reboot",   cmd: ["systemctl", "reboot"] },
                { id: "power",   labelKey: "lock_poweroff", cmd: ["systemctl", "poweroff"] }
            ]

            delegate: Column {
                id: pwrItem
                required property var modelData
                readonly property bool isConfirming: surfaceRoot.confirmPowerId === modelData.id
                spacing: 5

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: pBar.buttonSize
                    height: pBar.buttonSize
                    radius: pBar.buttonSize / 2
                    color: pwrItem.isConfirming
                        ? Qt.rgba(surfaceRoot.lockError.r, surfaceRoot.lockError.g, surfaceRoot.lockError.b, 0.24)
                        : (pwrMouse.containsMouse
                            ? Qt.rgba(surfaceRoot.lockAccent.r, surfaceRoot.lockAccent.g, surfaceRoot.lockAccent.b, 0.22)
                            : Qt.rgba(0, 0, 0, 0.26))
                    border.width: pwrItem.isConfirming ? 1.5 : 1
                    border.color: pwrItem.isConfirming
                        ? surfaceRoot.lockError
                        : (pwrMouse.containsMouse ? surfaceRoot.lockAccent : Qt.rgba(0.96, 0.96, 0.98, 0.35))

                    Canvas {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        property color strokeCol: pwrItem.isConfirming
                            ? surfaceRoot.lockError
                            : (pwrMouse.containsMouse ? surfaceRoot.lockAccent : "#f4f4f8")
                        onStrokeColChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            ctx.strokeStyle = strokeCol;
                            ctx.lineWidth = 1.7;
                            ctx.lineCap = "round";
                            const kind = pwrItem.modelData.id;
                            if (kind === "suspend") {
                                ctx.beginPath();
                                ctx.arc(9.5, 9, 5.5, 0.35 * Math.PI, 1.65 * Math.PI);
                                ctx.stroke();
                            } else if (kind === "reboot") {
                                ctx.beginPath();
                                ctx.arc(9, 9, 5.5, 0.25 * Math.PI, 1.85 * Math.PI);
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.moveTo(13.5, 3.5);
                                ctx.lineTo(14.5, 6.5);
                                ctx.lineTo(11.5, 6.5);
                                ctx.stroke();
                            } else {
                                ctx.beginPath();
                                ctx.arc(9, 9.5, 5.5, -0.32 * Math.PI, 1.32 * Math.PI);
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.moveTo(9, 3);
                                ctx.lineTo(9, 8.5);
                                ctx.stroke();
                            }
                        }
                    }

                    MouseArea {
                        id: pwrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: surfaceRoot.handlePowerClick(pwrItem.modelData.id, pwrItem.modelData.cmd)
                    }
                }

                Text {
                    visible: pBar.showLabels
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: pwrItem.isConfirming ? I18n.t("lock_confirm") : I18n.t(pwrItem.modelData.labelKey)
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    font.bold: pwrItem.isConfirming
                    color: pwrItem.isConfirming ? surfaceRoot.lockError : "#e4e4ee"
                }
            }
        }
    }

    component MediaStrip: Column {
        id: mStrip
        property int artSize: 40
        spacing: 8

        RowLayout {
            width: parent.width
            spacing: 10

            ClippingRectangle {
                Layout.preferredWidth: mStrip.artSize
                Layout.preferredHeight: mStrip.artSize
                radius: Theme.radiusS
                color: Qt.rgba(0.96, 0.96, 0.98, 0.08)
                contentUnderBorder: true

                Image {
                    anchors.fill: parent
                    source: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtUrl) ? surfaceRoot.activePlayer.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    mipmap: true
                    smooth: true
                    asynchronous: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackTitle) ? surfaceRoot.activePlayer.trackTitle : ""
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.bold: true
                    color: "#f4f4f8"
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtist) ? surfaceRoot.activePlayer.trackArtist : ""
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    color: "#dcdce6"
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                spacing: 8
                Text {
                    text: "⏮"
                    font.pixelSize: 13
                    color: "#dcdce6"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoPrevious) surfaceRoot.activePlayer.previous()
                    }
                }
                Text {
                    text: surfaceRoot.isPlaying ? "⏸" : "▶"
                    font.pixelSize: 14
                    color: surfaceRoot.lockAccent
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canTogglePlaying) surfaceRoot.activePlayer.togglePlaying()
                    }
                }
                Text {
                    text: "⏭"
                    font.pixelSize: 13
                    color: "#dcdce6"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoNext) surfaceRoot.activePlayer.next()
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 2
            radius: 1
            color: Qt.rgba(0.96, 0.96, 0.98, 0.16)

            Rectangle {
                height: parent.height
                radius: 1
                color: surfaceRoot.lockAccent
                width: {
                    if (!surfaceRoot.activePlayer || !surfaceRoot.activePlayer.length || surfaceRoot.activePlayer.length <= 0) return 0;
                    const ratio = Math.max(0, Math.min(1, (surfaceRoot.activePlayer.position || 0) / surfaceRoot.activePlayer.length));
                    return parent.width * ratio;
                }
            }
        }
    }

    component StatusFeedback: Text {
        visible: surfaceRoot.capsLockOn || surfaceRoot.errorMessage !== ""
        horizontalAlignment: Text.AlignHCenter
        text: surfaceRoot.errorMessage !== "" ? surfaceRoot.errorMessage : I18n.t("lock_caps_lock")
        font.family: Theme.fontDisplay
        font.pixelSize: 12
        font.bold: surfaceRoot.errorMessage !== ""
        color: surfaceRoot.errorMessage !== "" ? surfaceRoot.lockError : surfaceRoot.lockAccent
    }

    // ── Background Layers ───────────────────────────────────────
    // Sharp wallpaper (used by side-card right side & notch-frame fullscreen)
    Image {
        id: sharpBg
        property int fallbackStep: 0
        anchors.fill: parent
        visible: surfaceRoot.activePreset === "side-card" || surfaceRoot.activePreset === "notch-frame"
        source: {
            if (fallbackStep === 0) return surfaceRoot.sharpWallpaperPath;
            if (fallbackStep === 1 && surfaceRoot.cacheDir) return "file://" + surfaceRoot.cacheDir + "/twili/lock_wallpaper.png";
            return surfaceRoot.lockWallpaperPath;
        }
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: false
        onStatusChanged: {
            if (status === Image.Error && fallbackStep < 2) fallbackStep += 1;
        }
    }

    // Pre-blurred wallpaper fullscreen (used by caelestia-bento & minimal-center)
    Image {
        anchors.fill: parent
        visible: surfaceRoot.activePreset === "caelestia-bento" || surfaceRoot.activePreset === "minimal-center"
        source: surfaceRoot.lockWallpaperPath
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: false
    }

    // Live wallpaper (video / gif) when sharp background is shown
    AnimatedImage {
        anchors.fill: parent
        visible: (surfaceRoot.activePreset === "side-card" || surfaceRoot.activePreset === "notch-frame") && surfaceRoot.isGifWallpaper
        playing: surfaceRoot.locked && visible
        source: surfaceRoot.isGifWallpaper ? ("file://" + Theme.wallpaperPath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Loader {
        anchors.fill: parent
        active: surfaceRoot.locked && surfaceRoot.isVideoWallpaper && (surfaceRoot.activePreset === "side-card" || surfaceRoot.activePreset === "notch-frame")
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

    // Dark scrim for blurred fullscreen styles
    Rectangle {
        anchors.fill: parent
        visible: surfaceRoot.activePreset === "caelestia-bento" || surfaceRoot.activePreset === "minimal-center"
        color: "#0e0e14"
        opacity: surfaceRoot.activePreset === "minimal-center" ? 0.50 : 0.42
    }

    // Pointer activity detector for Minimalista reveal
    MouseArea {
        anchors.fill: parent
        enabled: surfaceRoot.activePreset === "minimal-center"
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onPositionChanged: {
            surfaceRoot.pointerActive = true;
            pointerHideTimer.restart();
        }
    }

    // ── Animated Content Wrapper (220ms opacity + 8px offset) ───
    Item {
        id: contentStage
        anchors.fill: parent
        opacity: surfaceRoot._entered ? 1.0 : 0.0
        transform: Translate {
            y: surfaceRoot._entered ? 0 : 8
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // ========================================================
        // STYLE 1: LATERAL (side-card) — Default & Fallback
        // Improved hierarchy: hero clock + identity centered, footer at bottom,
        // 350ms 24px slide-in, 180ms slide-out on unlock, >= 12px typography.
        // ========================================================
        Item {
            id: sideCardLayout
            visible: surfaceRoot.activePreset === "side-card"
            width: Math.max(400, Math.min(560, parent.width * 0.38))
            height: parent.height
            clip: true

            readonly property bool compactH: height < 860
            opacity: surfaceRoot.locked ? 1.0 : 0.0
            transform: Translate {
                x: (surfaceRoot._entered && surfaceRoot.locked) ? 0 : -24
                Behavior on x {
                    NumberAnimation {
                        duration: surfaceRoot.locked ? 350 : 180
                        easing.type: surfaceRoot.locked ? Easing.OutCubic : Easing.InCubic
                    }
                }
            }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InCubic } }

            Image {
                x: 0
                y: 0
                width: surfaceRoot.width
                height: surfaceRoot.height
                source: surfaceRoot.lockWallpaperPath
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: false
            }

            // Subtle album-art tint (<= 12%) behind the dark veil so contrast stays >= 4.5:1
            Image {
                anchors.fill: parent
                visible: surfaceRoot.hasMedia && status === Image.Ready
                source: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtUrl) ? surfaceRoot.activePlayer.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                opacity: 0.12
                asynchronous: true
                cache: true
            }

            // Dark tint guarantees >= 4.5:1 text contrast even over pure white wallpapers
            Rectangle {
                anchors.fill: parent
                color: "#0e0e14"
                opacity: 0.64
            }

            Rectangle {
                width: 1
                height: parent.height
                anchors.right: parent.right
                color: surfaceRoot.dividerState === "error"
                    ? surfaceRoot.lockError
                    : (surfaceRoot.dividerState === "auth" ? surfaceRoot.lockAccent : Qt.rgba(0.96, 0.96, 0.98, 0.16))
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            // Inner content fades in right after the panel slides in
            Item {
                anchors.fill: parent
                opacity: surfaceRoot._contentEntered ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // Top hero group: two-line signature clock + date + identity & password
                // Anchored from top so toggling music never shifts this block.
                Column {
                    id: sideHeroCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: sideCardLayout.compactH ? 24 : 44
                    width: Math.min(340, parent.width * 0.80)
                    spacing: sideCardLayout.compactH ? 14 : 24

                    Column {
                        width: parent.width
                        spacing: 4

                        // Two-line stacked signature clock (bold hours + light accent minutes)
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: sideCardLayout.compactH ? -18 : -26

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: surfaceRoot.hoursStr
                                font.family: Theme.fontDisplay
                                font.pixelSize: sideCardLayout.compactH ? 104 : 148
                                font.bold: true
                                lineHeight: 0.90
                                color: "#f4f4f8"
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: surfaceRoot.minsStr
                                font.family: Theme.fontDisplay
                                font.pixelSize: sideCardLayout.compactH ? 104 : 148
                                font.weight: Font.Light
                                lineHeight: 0.90
                                color: surfaceRoot.lockAccent
                            }
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: surfaceRoot.dateStr
                            font.family: Theme.fontDisplay
                            font.pixelSize: sideCardLayout.compactH ? 13 : 14
                            color: "#e4e4ee"
                        }

                        Text {
                            visible: surfaceRoot.weatherTemp !== ""
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: surfaceRoot.weatherTemp + (surfaceRoot.weatherCond ? (" · " + surfaceRoot.weatherCond) : "")
                            font.family: Theme.fontDisplay
                            font.pixelSize: sideCardLayout.compactH ? 12 : 13
                            color: "#f0f0f6"
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: sideCardLayout.compactH ? 8 : 12

                        Avatar {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: sideCardLayout.compactH ? 48 : 64
                            borderWidth: 1.5
                            borderColor: surfaceRoot.lockAccent
                            fallbackText: surfaceRoot.userName.slice(0, 1).toUpperCase()
                            fallbackBg: Qt.rgba(surfaceRoot.lockAccent.r, surfaceRoot.lockAccent.g, surfaceRoot.lockAccent.b, 0.22)
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: surfaceRoot.userName
                            font.family: Theme.fontDisplay
                            font.pixelSize: sideCardLayout.compactH ? 15 : 17
                            font.weight: Font.DemiBold
                            color: "#f4f4f8"
                        }

                        Item {
                            id: sidePwdSlot
                            width: parent.width
                            height: sideCardLayout.compactH ? 42 : 44
                        }

                        // Always reserve space for error/CapsLock text so layout never shifts on failure (43.1)
                        Item {
                            width: parent.width
                            height: Math.max(18, sideStatusFeedback.implicitHeight)

                            StatusFeedback {
                                id: sideStatusFeedback
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }

                // Middle music showcase slot (empty without shifting layout when no media plays)
                Item {
                    id: sideMusicSlot
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: sideHeroCol.bottom
                    anchors.topMargin: sideCardLayout.compactH ? 12 : 16
                    anchors.bottom: sideFooterCol.top
                    anchors.bottomMargin: sideCardLayout.compactH ? 12 : 16
                    width: Math.min(340, parent.width * 0.80)
                    visible: surfaceRoot.hasMedia

                    readonly property int maxArtSize: sideCardLayout.compactH ? 120 : 196
                    readonly property int mediaChromeHeight: sideMediaTextCol.implicitHeight + sideMediaCtrlRow.implicitHeight + (sideHeroMediaCol.spacing * 2)
                    readonly property int availableArtSize: Math.floor(height - mediaChromeHeight)
                    readonly property bool fitsHeroMedia: availableArtSize >= 96
                    readonly property int artSize: fitsHeroMedia ? Math.min(maxArtSize, availableArtSize) : 0

                    // Full cover-art card when space fits
                    Column {
                        id: sideHeroMediaCol
                        visible: sideMusicSlot.fitsHeroMedia
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: sideCardLayout.compactH ? 8 : 12

                        ClippingRectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: sideMusicSlot.artSize
                            height: sideMusicSlot.artSize
                            radius: Theme.radiusL
                            color: Qt.rgba(0.96, 0.96, 0.98, 0.10)
                            contentUnderBorder: true

                            Image {
                                id: sideCoverImg
                                anchors.fill: parent
                                source: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtUrl) ? surfaceRoot.activePlayer.trackArtUrl : ""
                                fillMode: Image.PreserveAspectCrop
                                mipmap: true
                                smooth: true
                                asynchronous: true
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !sideCoverImg.visible
                                text: "󰝚"
                                font.family: Theme.iconFont
                                font.pixelSize: sideCardLayout.compactH ? 36 : 52
                                color: surfaceRoot.lockAccent
                            }
                        }

                        Column {
                            id: sideMediaTextCol
                            width: parent.width
                            spacing: 2

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackTitle) ? surfaceRoot.activePlayer.trackTitle : ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: sideCardLayout.compactH ? 14 : 15
                                font.weight: Font.DemiBold
                                color: "#f4f4f8"
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                visible: text !== ""
                                text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtist) ? surfaceRoot.activePlayer.trackArtist : ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: sideCardLayout.compactH ? 12 : 13
                                color: "#e4e4ee"
                                elide: Text.ElideRight
                            }
                        }

                        // Previous / Play-Pause / Next controls
                        Row {
                            id: sideMediaCtrlRow
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 18

                            Rectangle {
                                width: sideCardLayout.compactH ? 32 : 36
                                height: width
                                radius: height / 2
                                color: prevH.hovered ? Qt.rgba(0.96, 0.96, 0.98, 0.16) : Qt.rgba(0.96, 0.96, 0.98, 0.08)
                                Text { anchors.centerIn: parent; text: "󰒮"; font.family: Theme.iconFont; font.pixelSize: 16; color: "#f4f4f8" }
                                HoverHandler { id: prevH; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoPrevious) surfaceRoot.activePlayer.previous() }
                            }

                            Rectangle {
                                width: sideCardLayout.compactH ? 36 : 42
                                height: width
                                radius: height / 2
                                color: surfaceRoot.lockAccent
                                Text { anchors.centerIn: parent; text: surfaceRoot.isPlaying ? "󰏤" : "󰐊"; font.family: Theme.iconFont; font.pixelSize: 18; color: "#14141c" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canTogglePlaying) surfaceRoot.activePlayer.togglePlaying() }
                            }

                            Rectangle {
                                width: sideCardLayout.compactH ? 32 : 36
                                height: width
                                radius: height / 2
                                color: nextH.hovered ? Qt.rgba(0.96, 0.96, 0.98, 0.16) : Qt.rgba(0.96, 0.96, 0.98, 0.08)
                                Text { anchors.centerIn: parent; text: "󰒭"; font.family: Theme.iconFont; font.pixelSize: 16; color: "#f4f4f8" }
                                HoverHandler { id: nextH; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoNext) surfaceRoot.activePlayer.next() }
                            }
                        }
                    }

                    // Compact fallback strip if screen height is too short
                    MediaStrip {
                        visible: !sideMusicSlot.fitsHeroMedia
                        anchors.centerIn: parent
                        width: parent.width
                    }
                }

                // Footer group anchored to bottom: Telemetry & Power buttons
                Column {
                    id: sideFooterCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: sideCardLayout.compactH ? 18 : 28
                    width: Math.min(340, parent.width * 0.80)
                    spacing: sideCardLayout.compactH ? 10 : 14

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: "#e4e4ee"
                        text: surfaceRoot.telemetryText
                    }

                    PowerBar {
                        anchors.horizontalCenter: parent.horizontalCenter
                        buttonSize: sideCardLayout.compactH ? 34 : 38
                        itemSpacing: 26
                    }
                }
            }
        }

        // ========================================================
        // STYLE 2: MUESCA (notch-frame) — Twili Signature
        // ========================================================
        Item {
            id: notchFrameLayout
            visible: surfaceRoot.activePreset === "notch-frame"
            anchors.fill: parent

            // Top Notch (flush with top edge: clock, date, weather)
            Item {
                id: topNotchWrap
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(540, parent.width * 0.44)
                height: topNotchCol.implicitHeight + 34

                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const r = 24;
                        const ear = 22;
                        ctx.fillStyle = "rgba(16, 16, 22, 0.86)";
                        ctx.beginPath();
                        ctx.moveTo(0, 0);
                        ctx.quadraticCurveTo(ear, 0, ear, ear);
                        ctx.lineTo(ear, height - r);
                        ctx.quadraticCurveTo(ear, height, ear + r, height);
                        ctx.lineTo(width - ear - r, height);
                        ctx.quadraticCurveTo(width - ear, height, width - ear, height - r);
                        ctx.lineTo(width - ear, ear);
                        ctx.quadraticCurveTo(width - ear, 0, width, 0);
                        ctx.closePath();
                        ctx.fill();
                    }
                }

                Column {
                    id: topNotchCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 12
                    width: parent.width - 72
                    spacing: 4

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4

                        Text {
                            anchors.baseline: notchMins.baseline
                            text: surfaceRoot.hoursStr
                            font.family: Theme.fontMono
                            font.pixelSize: 64
                            font.bold: true
                            color: "#f4f4f8"
                        }
                        Text {
                            anchors.baseline: notchMins.baseline
                            text: ":"
                            font.family: Theme.fontMono
                            font.pixelSize: 56
                            font.weight: Font.Light
                            color: "#c8c8d4"
                        }
                        Text {
                            id: notchMins
                            text: surfaceRoot.minsStr
                            font.family: Theme.fontMono
                            font.pixelSize: 64
                            font.weight: Font.Light
                            color: surfaceRoot.lockAccent
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: surfaceRoot.dateStr + (surfaceRoot.weatherTemp !== "" ? ("  ·  " + surfaceRoot.weatherTemp + (surfaceRoot.weatherCond ? (" " + surfaceRoot.weatherCond) : "")) : "")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        color: "#dcdce6"
                        elide: Text.ElideRight
                    }
                }
            }

            // Bottom Notch (flush with bottom edge: avatar, username, password, power)
            Item {
                id: bottomNotchWrap
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(460, parent.width * 0.40)
                height: bottomNotchCol.implicitHeight + 32

                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const r = 24;
                        const ear = 22;
                        ctx.fillStyle = "rgba(16, 16, 22, 0.88)";
                        ctx.beginPath();
                        ctx.moveTo(0, height);
                        ctx.quadraticCurveTo(ear, height, ear, height - ear);
                        ctx.lineTo(ear, r);
                        ctx.quadraticCurveTo(ear, 0, ear + r, 0);
                        ctx.lineTo(width - ear - r, 0);
                        ctx.quadraticCurveTo(width - ear, 0, width - ear, r);
                        ctx.lineTo(width - ear, height - ear);
                        ctx.quadraticCurveTo(width - ear, height, width, height);
                        ctx.closePath();
                        ctx.fill();
                    }
                }

                Column {
                    id: bottomNotchCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 14
                    width: parent.width - 84
                    spacing: 10

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 12

                        Avatar {
                            size: 48
                            borderWidth: 1.5
                            borderColor: surfaceRoot.lockAccent
                            fallbackText: surfaceRoot.userName.slice(0, 1).toUpperCase()
                            fallbackBg: Qt.rgba(surfaceRoot.lockAccent.r, surfaceRoot.lockAccent.g, surfaceRoot.lockAccent.b, 0.22)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: surfaceRoot.userName
                            font.family: Theme.fontDisplay
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: "#f4f4f8"
                        }
                    }

                    Item {
                        id: notchPwdSlot
                        width: parent.width
                        height: 40
                    }

                    StatusFeedback { width: parent.width }

                    PowerBar {
                        anchors.horizontalCenter: parent.horizontalCenter
                        buttonSize: 32
                        itemSpacing: 20
                    }
                }
            }

            // Bottom-left discrete music pill
            Rectangle {
                visible: surfaceRoot.hasMedia
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 24
                width: 290
                height: notchMedia.implicitHeight + 22
                radius: 16
                color: Qt.rgba(0.06, 0.06, 0.09, 0.80)
                border.width: 1
                border.color: Qt.rgba(0.96, 0.96, 0.98, 0.14)

                MediaStrip {
                    id: notchMedia
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
                    artSize: 36
                }
            }

            // Bottom-right discrete status pill
            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 24
                width: notchStatusTxt.implicitWidth + 28
                height: 36
                radius: 18
                color: Qt.rgba(0.06, 0.06, 0.09, 0.80)
                border.width: 1
                border.color: Qt.rgba(0.96, 0.96, 0.98, 0.14)

                Text {
                    id: notchStatusTxt
                    anchors.centerIn: parent
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: "#e8e8f0"
                    text: surfaceRoot.telemetryText
                }
            }
        }

        // ========================================================
        // STYLE 3: COMPLETO (caelestia-bento) — 3-Column Bento
        // ========================================================
        Column {
            id: bentoLayout
            visible: surfaceRoot.activePreset === "caelestia-bento"
            anchors.centerIn: parent
            width: Math.min(1040, parent.width * 0.86)
            spacing: 22

            Rectangle {
                width: parent.width
                height: 360
                radius: 22
                color: Qt.rgba(0.07, 0.07, 0.10, 0.80)
                border.width: 1
                border.color: surfaceRoot.dividerState === "error"
                    ? surfaceRoot.lockError
                    : Qt.rgba(0.96, 0.96, 0.98, 0.14)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 20

                    // Column 1: Weather + Status
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        radius: 16
                        color: Qt.rgba(0.96, 0.96, 0.98, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(0.96, 0.96, 0.98, 0.08)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 14

                            Text {
                                text: I18n.t("lock_weather_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: surfaceRoot.lockAccent
                            }

                            ColumnLayout {
                                spacing: 4
                                Text {
                                    text: surfaceRoot.weatherTemp !== "" ? surfaceRoot.weatherTemp : "--"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 38
                                    font.bold: true
                                    color: "#f4f4f8"
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: surfaceRoot.weatherCond !== "" ? surfaceRoot.weatherCond : "—"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 13
                                    color: "#dcdce6"
                                    elide: Text.ElideRight
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Qt.rgba(0.96, 0.96, 0.98, 0.10)
                            }

                            Text {
                                text: I18n.t("lock_status_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: surfaceRoot.lockAccent
                            }

                            Text {
                                Layout.fillWidth: true
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                color: "#e8e8f0"
                                text: surfaceRoot.telemetryText
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // Column 2: Clock, Avatar, Username, Password
                    Column {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1.35
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 12

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4

                            Text {
                                anchors.baseline: bentoMins.baseline
                                text: surfaceRoot.hoursStr
                                font.family: Theme.fontMono
                                font.pixelSize: 66
                                font.bold: true
                                color: "#f4f4f8"
                            }
                            Text {
                                anchors.baseline: bentoMins.baseline
                                text: ":"
                                font.family: Theme.fontMono
                                font.pixelSize: 58
                                font.weight: Font.Light
                                color: "#c8c8d4"
                            }
                            Text {
                                id: bentoMins
                                text: surfaceRoot.minsStr
                                font.family: Theme.fontMono
                                font.pixelSize: 66
                                font.weight: Font.Light
                                color: surfaceRoot.lockAccent
                            }
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: surfaceRoot.dateStr
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            color: "#dcdce6"
                        }

                        Avatar {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: 62
                            borderWidth: 1.5
                            borderColor: surfaceRoot.lockAccent
                            fallbackText: surfaceRoot.userName.slice(0, 1).toUpperCase()
                            fallbackBg: Qt.rgba(surfaceRoot.lockAccent.r, surfaceRoot.lockAccent.g, surfaceRoot.lockAccent.b, 0.22)
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: surfaceRoot.userName
                            font.family: Theme.fontDisplay
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: "#f4f4f8"
                        }

                        Item {
                            id: bentoPwdSlot
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(310, parent.width)
                            height: 40
                        }

                        StatusFeedback { width: parent.width }
                    }

                    // Column 3: Music with large cover art
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        radius: 16
                        color: Qt.rgba(0.96, 0.96, 0.98, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(0.96, 0.96, 0.98, 0.08)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 12

                            Text {
                                text: I18n.t("lock_music_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: surfaceRoot.lockAccent
                            }

                            Item {
                                visible: !surfaceRoot.hasMedia
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.centerIn: parent
                                    text: I18n.t("lock_no_media")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    color: "#b8b8c6"
                                }
                            }

                            ColumnLayout {
                                visible: surfaceRoot.hasMedia
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 10

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 112
                                    Layout.preferredHeight: 112
                                    radius: 14
                                    color: Qt.rgba(0.96, 0.96, 0.98, 0.08)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtUrl) ? surfaceRoot.activePlayer.trackArtUrl : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackTitle) ? surfaceRoot.activePlayer.trackTitle : ""
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: "#f4f4f8"
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtist) ? surfaceRoot.activePlayer.trackArtist : ""
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    color: "#dcdce6"
                                    elide: Text.ElideRight
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 18

                                    Text {
                                        text: "⏮"
                                        font.pixelSize: 16
                                        color: "#dcdce6"
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoPrevious) surfaceRoot.activePlayer.previous()
                                        }
                                    }
                                    Text {
                                        text: surfaceRoot.isPlaying ? "⏸" : "▶"
                                        font.pixelSize: 18
                                        color: surfaceRoot.lockAccent
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canTogglePlaying) surfaceRoot.activePlayer.togglePlaying()
                                        }
                                    }
                                    Text {
                                        text: "⏭"
                                        font.pixelSize: 16
                                        color: "#dcdce6"
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoNext) surfaceRoot.activePlayer.next()
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 3
                                    radius: 1.5
                                    color: Qt.rgba(0.96, 0.96, 0.98, 0.16)

                                    Rectangle {
                                        height: parent.height
                                        radius: 1.5
                                        color: surfaceRoot.lockAccent
                                        width: {
                                            if (!surfaceRoot.activePlayer || !surfaceRoot.activePlayer.length || surfaceRoot.activePlayer.length <= 0) return 0;
                                            const ratio = Math.max(0, Math.min(1, (surfaceRoot.activePlayer.position || 0) / surfaceRoot.activePlayer.length));
                                            return parent.width * ratio;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            PowerBar {
                anchors.horizontalCenter: parent.horizontalCenter
                itemSpacing: 32
            }
        }

        // ========================================================
        // STYLE 4: MINIMALISTA (minimal-center)
        // ========================================================
        Column {
            id: minimalLayout
            visible: surfaceRoot.activePreset === "minimal-center"
            anchors.centerIn: parent
            width: Math.min(440, parent.width * 0.7)
            spacing: 18

            Column {
                width: parent.width
                spacing: 6

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    Text {
                        anchors.baseline: minMins.baseline
                        text: surfaceRoot.hoursStr
                        font.family: Theme.fontMono
                        font.pixelSize: 112
                        font.bold: true
                        color: "#f4f4f8"
                    }
                    Text {
                        anchors.baseline: minMins.baseline
                        text: ":"
                        font.family: Theme.fontMono
                        font.pixelSize: 98
                        font.weight: Font.Light
                        color: "#c8c8d4"
                    }
                    Text {
                        id: minMins
                        text: surfaceRoot.minsStr
                        font.family: Theme.fontMono
                        font.pixelSize: 112
                        font.weight: Font.Light
                        color: surfaceRoot.lockAccent
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: surfaceRoot.dateStr
                    font.family: Theme.fontDisplay
                    font.pixelSize: 15
                    color: "#dcdce6"
                }
            }

            // Avatar revealed on pointer move
            Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 56
                borderWidth: 1.5
                borderColor: surfaceRoot.lockAccent
                fallbackText: surfaceRoot.userName.slice(0, 1).toUpperCase()
                fallbackBg: Qt.rgba(surfaceRoot.lockAccent.r, surfaceRoot.lockAccent.g, surfaceRoot.lockAccent.b, 0.22)
                opacity: surfaceRoot.pointerActive ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }

            Item {
                id: minPwdSlot
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(310, parent.width)
                height: 40
            }

            StatusFeedback { width: parent.width }

            // Power buttons revealed on pointer move
            PowerBar {
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: surfaceRoot.pointerActive ? 1.0 : 0.0
                enabled: surfaceRoot.pointerActive
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
        }
    }

    // ── Single Shared Password Field (reparented into active style's slot) ──
    Rectangle {
        id: pwdPill
        parent: {
            if (surfaceRoot.activePreset === "notch-frame") return notchPwdSlot;
            if (surfaceRoot.activePreset === "caelestia-bento") return bentoPwdSlot;
            if (surfaceRoot.activePreset === "minimal-center") return minPwdSlot;
            return sidePwdSlot;
        }
        anchors.fill: parent
        radius: 20
        color: Qt.rgba(0, 0, 0, 0.32)
        border.width: 1.5
        border.color: surfaceRoot.errorMessage !== ""
            ? surfaceRoot.lockError
            : (pwdField.text.length > 0 ? surfaceRoot.lockAccent : Qt.rgba(0.96, 0.96, 0.98, 0.34))

        property real shakeOffset: 0
        transform: Translate { x: pwdPill.shakeOffset }

        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: pwdPill; property: "shakeOffset"; to: -8; duration: 30 }
            NumberAnimation { target: pwdPill; property: "shakeOffset"; to: 8; duration: 30 }
            NumberAnimation { target: pwdPill; property: "shakeOffset"; to: -5; duration: 30 }
            NumberAnimation { target: pwdPill; property: "shakeOffset"; to: 0; duration: 30 }
        }

        TextInput {
            id: pwdField
            objectName: "lock_password_input"
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            text: surfaceRoot.passwordText
            font.family: Theme.fontDisplay
            font.pixelSize: 14
            color: "#f4f4f8"
            clip: true
            focus: true
            enabled: !surfaceRoot.authenticating
            onTextEdited: surfaceRoot.passwordEdited(text)
            onAccepted: surfaceRoot.passwordSubmitted()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_CapsLock) {
                    surfaceRoot.capsLockToggled();
                }
            }

            Connections {
                target: surfaceRoot
                function onPasswordTextChanged(): void {
                    if (pwdField.text !== surfaceRoot.passwordText) {
                        pwdField.text = surfaceRoot.passwordText;
                    }
                }
            }

            Component.onCompleted: Qt.callLater(function() { pwdField.forceActiveFocus(); })
        }
    }
}
