pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris
import "../../../"
import "../../../services"

// ============================================================
// Twili Shell - HomeHeroCard (Protagonista Central del Inicio)
// Fusiona reloj multimodo (Reloj/Temporizador/Alarma/Cronómetro)
// y reproductor MPRIS con CAVA y letras sobre una única tarjeta
// con fondo de wallpaper (sin música) o carátula (con música).
// ============================================================

ClippingRectangle {
    id: root

    property bool active: false

    radius: Theme.cornerRadius
    color: Theme.cardBackground
    border.width: 0

    // ── Wallpaper & Cover Art ─────────────────────────────────
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || (homeDir ? (homeDir + "/.cache") : "")
    readonly property string sharpWallpaperPath: {
        var p = Theme.wallpaperPath || "";
        if (p !== "" && !/\.(mp4|webm|mkv|gif)$/i.test(p)) return "file://" + p;
        return cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper.png") : "";
    }

    function reloadWallpaper(): void {
        wallpaperImg.source = "";
        Qt.callLater(function() {
            wallpaperImg.source = root.sharpWallpaperPath;
        });
    }

    Connections {
        target: Theme
        function onWallpaperPathChanged() {
            root.reloadWallpaper();
        }
    }

    // ── Clock & Modes ─────────────────────────────────────────
    property date currentTime: new Date()
    property string activeMode: "clock" // "clock" | "timer" | "alarm" | "stopwatch"

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: root.currentTime = new Date()
    }

    onActiveChanged: {
        if (root.active) {
            root.currentTime = new Date();
            if (root.hasMedia) root.fetchLyricsForTrack();
        }
    }

    // ── MPRIS Media & Lyrics ──────────────────────────────────
    readonly property var activePlayer: {
        if (!Mpris.players || !Mpris.players.values) return null;
        for (var i = 0; i < Mpris.players.values.length; i++) {
            var p = Mpris.players.values[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return p;
        }
        for (var j = 0; j < Mpris.players.values.length; j++) {
            var q = Mpris.players.values[j];
            if (q && q.playbackState === MprisPlaybackState.Paused) return q;
        }
        return null;
    }

    readonly property bool hasMedia: activePlayer !== null
    readonly property bool isPlaying: hasMedia && activePlayer.playbackState === MprisPlaybackState.Playing
    readonly property real trackLength: activePlayer ? (activePlayer.length || 0) : 0
    property real trackPosition: activePlayer ? (activePlayer.position || 0) : 0
    property bool isSeeking: false
    property bool lyricsMode: false
    property var lyricsLines: []
    property string plainLyrics: ""
    property bool lyricsSynced: false
    property bool lyricsLoading: false
    property string _lastLyricsKey: ""

    readonly property string trackTitle: activePlayer?.trackTitle || ""
    readonly property string trackArtist: {
        if (!activePlayer) return "";
        var a = activePlayer.trackArtists || activePlayer.trackArtist;
        if (!a) return activePlayer.identity || "";
        if (Array.isArray(a)) return a.join(", ");
        return a.toString();
    }
    readonly property string artUrl: activePlayer?.trackArtUrl || ""
    readonly property int activeLyricIndex: {
        if (!root.lyricsSynced || root.lyricsLines.length === 0) return -1;
        var posMs = root.trackPosition * 1000;
        var idx = -1;
        for (var i = 0; i < root.lyricsLines.length; i++) {
            if (root.lyricsLines[i].time_ms <= posMs) idx = i;
            else break;
        }
        return idx;
    }

    function fetchLyricsForTrack(): void {
        if (!root.hasMedia || !root.trackTitle || !root.trackArtist) {
            root._lastLyricsKey = "";
            root.lyricsLines = [];
            root.plainLyrics = "";
            root.lyricsSynced = false;
            return;
        }
        var key = root.trackArtist + "\0" + root.trackTitle;
        if (key === root._lastLyricsKey) return;
        root._lastLyricsKey = key;
        root.lyricsLoading = true;
        var args = ["twili", "lyrics", "--artist", root.trackArtist, "--title", root.trackTitle];
        if (root.trackLength > 0) {
            args.push("--duration", String(Math.round(root.trackLength)));
        }
        lyricsProc.running = false;
        lyricsProc.command = args;
        lyricsProc.running = true;
    }

    onTrackTitleChanged: if (root.active) root.fetchLyricsForTrack()
    onTrackArtistChanged: if (root.active) root.fetchLyricsForTrack()
    onHasMediaChanged: if (!root.hasMedia) root.lyricsMode = false
    onIsPlayingChanged: if (!root.isPlaying) root.lyricsMode = false

    Process {
        id: lyricsProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.lyricsLoading = false;
                try {
                    var parsed = JSON.parse(text);
                    root.lyricsSynced = Boolean(parsed.synced);
                    root.lyricsLines = Array.isArray(parsed.lines) ? parsed.lines : [];
                    root.plainLyrics = parsed.plain || "";
                } catch (e) {
                    root.lyricsSynced = false;
                    root.lyricsLines = [];
                    root.plainLyrics = "";
                }
            }
        }
    }

    Connections {
        target: root.activePlayer
        function onPositionChanged() {
            if (!root.isSeeking && root.activePlayer) {
                root.trackPosition = root.activePlayer.position || 0;
            }
        }
    }

    Timer {
        interval: (root.lyricsMode && root.lyricsSynced) ? 250 : 1000
        repeat: true
        running: root.active && root.isPlaying && (root.trackLength > 0) && !root.isSeeking
        onTriggered: {
            if (root.trackLength > 0) {
                var step = (root.lyricsMode && root.lyricsSynced) ? 0.25 : 1.0;
                root.trackPosition = Math.min(root.trackPosition + step, root.trackLength);
            }
        }
    }

    function formatTime(sec: real): string {
        if (!sec || isNaN(sec) || sec <= 0) return "0:00";
        var total = Math.floor(sec);
        var m = Math.floor(total / 60);
        var s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    // ── Background Layers (Wallpaper + Album Art Crossfade) ───
    Image {
        id: wallpaperImg
        anchors.fill: parent
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
        source: root.sharpWallpaperPath
        sourceSize: Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))
        visible: status === Image.Ready
    }

    Image {
        id: coverImg
        anchors.fill: parent
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
        source: root.hasMedia ? root.artUrl : ""
        sourceSize: Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))
        opacity: (root.isPlaying && root.artUrl.length > 0 && status === Image.Ready) ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    }

    // ── Readability Scrim (Theme.surface gradient, >= 4.5:1 over light wallpapers) ──
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, root.isPlaying || root.activeMode !== "clock" ? 0.92 : 0.28)
            }
            GradientStop {
                position: 0.30
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, root.isPlaying || root.activeMode !== "clock" ? 0.62 : 0.42)
            }
            GradientStop {
                position: 0.68
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.88)
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.95)
            }
        }
    }

    // ── Top Bar: Compact Clock (when media active) + 4 Mode Icons ──
    Item {
        id: topHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 16
        height: 54
        z: 5

        // Compact Clock + Date (visible when music is playing and mode is clock)
        Column {
            anchors.left: parent.left
            anchors.top: parent.top
            spacing: 2
            opacity: (root.isPlaying && root.activeMode === "clock") ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Row {
                spacing: 0
                Text {
                    text: Qt.formatDateTime(root.currentTime, "HH:")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 34
                    font.bold: true
                    font.letterSpacing: -1
                    color: Theme.textPrimary
                }
                Text {
                    text: Qt.formatDateTime(root.currentTime, "mm")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 34
                    font.bold: true
                    font.letterSpacing: -1
                    color: Theme.accent
                }
            }

            Text {
                text: I18n.formatDate(root.currentTime, "dddd d 'de' MMMM")
                font.family: Theme.fontDisplay
                font.pixelSize: 11
                color: Theme.textSecondary
            }
        }

        // 4 Mode Switcher Pill (Top-Right)
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            height: 36
            width: modeIconsRow.implicitWidth + 10
            radius: 18
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)

            Row {
                id: modeIconsRow
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    model: [
                        { id: "clock",     icon: "󰥔", label: I18n.t("mode_clock") },
                        { id: "timer",     icon: "󰔚", label: I18n.t("mode_timer") },
                        { id: "alarm",     icon: "󰂞", label: I18n.t("mode_alarm") },
                        { id: "stopwatch", icon: "󱎫", label: I18n.t("mode_stopwatch") }
                    ]

                    delegate: Rectangle {
                        id: modeBtn
                        required property var modelData
                        readonly property bool isSelected: root.activeMode === modelData.id
                        width: 28
                        height: 28
                        radius: 14
                        color: isSelected ? Theme.accent : (modeHover.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent")
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Accessible.role: Accessible.Button
                        Accessible.name: modeBtn.modelData.label

                        Text {
                            anchors.centerIn: parent
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
                            color: modeBtn.isSelected ? Theme.textOnPrimary : Theme.textSecondary
                            text: modeBtn.modelData.icon
                        }

                        ToolTip.visible: modeHover.hovered
                        ToolTip.delay: 350
                        ToolTip.text: modeBtn.modelData.label

                        HoverHandler { id: modeHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeMode = modeBtn.modelData.id
                        }
                    }
                }
            }
        }
    }

    // ── STATE A: Huge Two-Line Clock (No Media or Paused, Clock Mode) ──
    Column {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 22
        anchors.bottomMargin: root.hasMedia ? 66 : 22
        spacing: 0
        opacity: (!root.isPlaying && root.activeMode === "clock") ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Column {
            spacing: -64

            Text {
                text: Qt.formatDateTime(root.currentTime, "HH")
                font.family: Theme.fontDisplay
                font.pixelSize: 124
                font.bold: true
                font.letterSpacing: -4
                color: Theme.textPrimary
            }

            Text {
                text: Qt.formatDateTime(root.currentTime, "mm")
                font.family: Theme.fontDisplay
                font.pixelSize: 124
                font.bold: true
                font.letterSpacing: -4
                color: Theme.accent
            }
        }

        Item { width: 1; height: 10 }

        Text {
            text: I18n.formatDate(root.currentTime, "dddd d 'de' MMMM")
            font.family: Theme.fontDisplay
            font.pixelSize: 14
            font.weight: Font.Medium
            color: Theme.textPrimary
        }
    }

    // ── ALTERNATE CLOCK MODES (Timer / Alarm / Stopwatch) ─────
    Item {
        anchors.top: topHeader.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: root.hasMedia ? mediaFooter.top : parent.bottom
        anchors.margins: 18
        visible: root.activeMode !== "clock"

        // Mode 2: TIMER
        ColumnLayout {
            anchors.centerIn: parent
            visible: root.activeMode === "timer"
            spacing: 10

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: TimerService.formattedTimerRemaining
                font.family: Theme.fontMono
                font.pixelSize: 44
                font.bold: true
                color: TimerService.timerRemaining === 0 ? Theme.error : Theme.textPrimary
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8
                visible: !TimerService.isTimerRunning

                Repeater {
                    model: [
                        { label: "1m", sec: 60 },
                        { label: "5m", sec: 300 },
                        { label: "10m", sec: 600 },
                        { label: "25m", sec: 1500 }
                    ]
                    delegate: Rectangle {
                        id: presetBtn
                        required property var modelData
                        implicitWidth: 42
                        implicitHeight: 24
                        radius: 6
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                        Text {
                            anchors.centerIn: parent
                            text: presetBtn.modelData.label
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: TimerService.setTimerDuration(presetBtn.modelData.sec)
                        }
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 10

                Rectangle {
                    implicitWidth: 80
                    implicitHeight: 30
                    radius: 8
                    color: Theme.accent
                    Text {
                        anchors.centerIn: parent
                        text: TimerService.isTimerRunning ? I18n.t("action_pause") : I18n.t("action_start")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textOnPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (TimerService.isTimerRunning) TimerService.pauseTimer();
                            else TimerService.startTimer();
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 74
                    implicitHeight: 30
                    radius: 8
                    color: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.22)
                    Text {
                        anchors.centerIn: parent
                        text: I18n.t("action_reset")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TimerService.resetTimer()
                    }
                }
            }
        }

        // Mode 3: ALARMS
        ColumnLayout {
            anchors.fill: parent
            visible: root.activeMode === "alarm"
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: I18n.t("alarms_title") + " (" + TimerService.alarms.length + ")"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 6
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        font.pixelSize: 16
                        font.bold: true
                        color: Theme.accent
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var now = new Date();
                            var hh = (now.getHours() + 1) % 24;
                            var timeStr = (hh < 10 ? "0" + hh : hh) + ":00";
                            TimerService.addAlarm(timeStr, I18n.t("mode_alarm") + " " + (TimerService.alarms.length + 1));
                        }
                    }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: TimerService.alarms
                spacing: 6

                delegate: Rectangle {
                    id: almRow
                    required property var modelData
                    width: ListView.view ? ListView.view.width : 0
                    height: 32
                    radius: 8
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: almRow.modelData.time
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                            color: almRow.modelData.enabled ? Theme.textPrimary : Theme.textMuted
                        }

                        Text {
                            text: almRow.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            implicitWidth: 30
                            implicitHeight: 16
                            radius: 8
                            color: almRow.modelData.enabled ? Theme.accent : Qt.rgba(Theme.textMuted.r, Theme.textMuted.g, Theme.textMuted.b, 0.35)
                            Rectangle {
                                width: 12; height: 12; radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                x: almRow.modelData.enabled ? 16 : 2
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: TimerService.toggleAlarm(almRow.modelData.id)
                            }
                        }

                        Text {
                            text: "✕"
                            font.pixelSize: 11
                            color: delM.containsMouse ? Theme.error : Theme.textSecondary
                            MouseArea {
                                id: delM
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: TimerService.removeAlarm(almRow.modelData.id)
                            }
                        }
                    }
                }
            }
        }

        // Mode 4: STOPWATCH
        ColumnLayout {
            anchors.centerIn: parent
            visible: root.activeMode === "stopwatch"
            spacing: 12

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: TimerService.formattedStopwatch
                font.family: Theme.fontMono
                font.pixelSize: 42
                font.bold: true
                color: Theme.textPrimary
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 10

                Rectangle {
                    implicitWidth: 80
                    implicitHeight: 30
                    radius: 8
                    color: Theme.accent
                    Text {
                        anchors.centerIn: parent
                        text: TimerService.isStopwatchRunning ? I18n.t("action_pause") : I18n.t("action_start")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textOnPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (TimerService.isStopwatchRunning) TimerService.pauseStopwatch();
                            else TimerService.startStopwatch();
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 74
                    implicitHeight: 30
                    radius: 8
                    color: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.22)
                    Text {
                        anchors.centerIn: parent
                        text: I18n.t("action_reset")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TimerService.resetStopwatch()
                    }
                }
            }
        }
    }

    // ── STATE B: Lyrics Overlay (when media playing & lyricsMode) ──
    Rectangle {
        visible: root.isPlaying && root.lyricsMode && root.activeMode === "clock"
        anchors.top: topHeader.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: mediaFooter.top
        anchors.margins: 16
        radius: 12
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
        clip: true

        ListView {
            id: lyricsList
            anchors.fill: parent
            anchors.margins: 10
            visible: root.lyricsSynced && root.lyricsLines.length > 0
            clip: true
            spacing: 6
            highlightMoveDuration: 220
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: height * 0.35
            preferredHighlightEnd: height * 0.55
            currentIndex: root.activeLyricIndex
            model: root.lyricsLines

            delegate: Item {
                id: lyricRow
                required property var modelData
                required property int index
                readonly property bool isActive: root.activeLyricIndex === lyricRow.index

                width: lyricsList.width
                height: lyricText.implicitHeight + 8

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 3
                        Layout.preferredHeight: 16
                        radius: 2
                        color: Theme.accent
                        visible: lyricRow.isActive
                    }

                    Text {
                        id: lyricText
                        Layout.fillWidth: true
                        text: lyricRow.modelData.text || "♪"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: lyricRow.isActive
                        color: lyricRow.isActive ? Theme.textPrimary : Theme.textSecondary
                        opacity: lyricRow.isActive ? 1.0 : 0.60
                        wrapMode: Text.WordWrap
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: (root.activePlayer && root.activePlayer.canSeek) ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (root.activePlayer && root.activePlayer.canSeek) {
                            var targetSec = lyricRow.modelData.time_ms / 1000.0;
                            root.trackPosition = targetSec;
                            root.activePlayer.position = targetSec;
                        }
                    }
                }
            }
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 10
            visible: !root.lyricsSynced && root.plainLyrics.length > 0
            contentWidth: width
            contentHeight: plainText.implicitHeight
            clip: true

            Text {
                id: plainText
                width: parent.width
                text: root.plainLyrics
                font.family: Theme.fontDisplay
                font.pixelSize: 12
                color: Theme.textSecondary
                wrapMode: Text.WordWrap
                lineHeight: 1.3
            }
        }

        Text {
            anchors.centerIn: parent
            visible: !root.lyricsSynced && root.plainLyrics.length === 0
            text: root.lyricsLoading
                ? (I18n.lang === "es" ? "Buscando letras..." : "Searching lyrics...")
                : (I18n.lang === "es" ? "Sin letras disponibles" : "No lyrics available")
            font.family: Theme.fontDisplay
            font.pixelSize: 12
            color: Theme.textSecondary
        }
    }

    // ── STATE B: Full-Width CAVA + Media Footer (Playing) / Single-Line Bar (Paused) ──
    ColumnLayout {
        id: mediaFooter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 18
        spacing: 10
        opacity: root.hasMedia ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // Full-width CAVA bars (only while playing in clock mode without lyrics)
        RowLayout {
            visible: root.isPlaying && root.activeMode === "clock" && !root.lyricsMode
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            spacing: 4

            Repeater {
                model: CavaService.barCount
                delegate: Item {
                    id: barSlot
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        radius: 4
                        color: Theme.accent
                        opacity: root.isPlaying ? 0.85 : 0.35

                        readonly property real rawVal: (root.active && root.isPlaying && CavaService.isAudioActive && CavaService.values && CavaService.values.length > barSlot.index)
                            ? CavaService.values[barSlot.index]
                            : 0

                        height: Math.max(6, Math.min(parent.height, (rawVal / 100.0) * parent.height))
                        Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                    }
                }
            }
        }

        // Title + Artist (playing state)
        ColumnLayout {
            visible: root.isPlaying
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: root.trackTitle
                font.family: Theme.fontDisplay
                font.pixelSize: 17
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: root.trackArtist
                font.family: Theme.fontDisplay
                font.pixelSize: 12
                color: Theme.textSecondary
                elide: Text.ElideRight
            }
        }

        // Controls + Progress Scrubber + Time + Lyrics Button
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Previous (keeps its slot when paused so Play/Pause stays at the exact same position)
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                opacity: root.isPlaying ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                color: prevH.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent"
                Text {
                    anchors.centerIn: parent
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 13
                    color: Theme.textPrimary
                    text: "󰒮"
                }
                HoverHandler { id: prevH; enabled: root.isPlaying; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    enabled: root.isPlaying
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous()
                }
            }

            // Play / Pause Circle
            Rectangle {
                implicitWidth: 36
                implicitHeight: 36
                radius: 18
                color: Theme.accent
                Text {
                    anchors.centerIn: parent
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 16
                    color: Theme.textOnPrimary
                    text: root.isPlaying ? "󰏤" : "󰐊"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.activePlayer && root.activePlayer.canTogglePlaying) root.activePlayer.togglePlaying()
                }
            }

            // Paused single-line title
            Text {
                visible: !root.isPlaying
                Layout.fillWidth: true
                text: root.trackTitle
                font.family: Theme.fontDisplay
                font.pixelSize: 13
                font.weight: Font.Medium
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            // Next
            Rectangle {
                visible: root.isPlaying
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: nextH.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent"
                Text {
                    anchors.centerIn: parent
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 13
                    color: Theme.textPrimary
                    text: "󰒭"
                }
                HoverHandler { id: nextH; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next()
                }
            }

            // Progress Scrubber
            Rectangle {
                id: seekTrack
                visible: root.isPlaying
                Layout.fillWidth: true
                implicitHeight: 5
                radius: 2.5
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    radius: 2.5
                    color: Theme.accent
                    width: root.trackLength > 0
                        ? parent.width * Math.max(0, Math.min(1, root.trackPosition / root.trackLength))
                        : 0
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: (root.activePlayer && root.activePlayer.canSeek) ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onPressed: mouse => {
                        if (root.activePlayer && root.activePlayer.canSeek && root.trackLength > 0) {
                            root.isSeeking = true;
                            root.trackPosition = Math.max(0, Math.min(1, mouse.x / seekTrack.width)) * root.trackLength;
                        }
                    }
                    onPositionChanged: mouse => {
                        if (root.isSeeking && root.trackLength > 0) {
                            root.trackPosition = Math.max(0, Math.min(1, mouse.x / seekTrack.width)) * root.trackLength;
                        }
                    }
                    onReleased: {
                        if (root.isSeeking && root.activePlayer) {
                            root.activePlayer.position = root.trackPosition;
                        }
                        root.isSeeking = false;
                    }
                }
            }

            // Elapsed / Total Time
            Text {
                visible: root.isPlaying
                text: root.formatTime(root.trackPosition) + " / " + root.formatTime(root.trackLength)
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: Theme.textSecondary
            }

            // Lyrics Button
            Rectangle {
                visible: root.isPlaying
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: root.lyricsMode
                    ? Theme.accent
                    : (lyrH.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent")
                Text {
                    anchors.centerIn: parent
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    text: "󰲸"
                    color: root.lyricsMode ? Theme.textOnPrimary : Theme.textSecondary
                }
                HoverHandler { id: lyrH; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.lyricsMode = !root.lyricsMode
                }
            }
        }
    }
}
