import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications

// ============================================================
// Twili Shell Dynamic Island (Unified Central Island)
// Inspired by Brain_Shell physical morphing architecture.
//
// States:
// 1. "idle"      - Compact pill (Time, Date, Media icon, Notif dot)
// 2. "osd"       - Transient morphing for Volume (0-150% dual color) / Brightness
// 3. "toast"     - Transient morphing for incoming Notification toast
// 4. "expanded"  - Full Dashboard (Interactive Calendar + Timer | Notifs + MPRIS)
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string historyPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/notifications.json"

    WlrLayershell.namespace: "twili:dynamic-island"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (root.currentState === "expanded") ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    mask: Region {
        item: (root.currentState === "expanded") ? backdropArea : islandCard
    }

    // ── Island State Machine ──────────────────────────────────
    // "idle" | "osd" | "toast" | "expanded"
    property string currentState: "idle"

    // References for mutual exclusion
    property var quickSettingsRef: null
    property var launcherRef: null
    property bool dnd: false

    function showDashboard(): void {
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        dismissTimer.stop();
        root.currentState = "expanded";
        islandCard.forceActiveFocus();
    }

    function collapseToIdle(): void {
        dismissTimer.stop();
        root.currentState = "idle";
    }

    function toggleDashboard(): void {
        if (root.currentState === "expanded") {
            root.collapseToIdle();
        } else {
            root.showDashboard();
        }
    }

    // ── Single-shot Transient Auto-Dismiss Timer ──────────────
    Timer {
        id: dismissTimer
        repeat: false
        running: false
        onTriggered: {
            if (root.currentState === "osd" || root.currentState === "toast") {
                root.currentState = "idle";
            }
        }
    }

    // ── Time & Date (Idle State) ──────────────────────────────
    property date currentTime: new Date()

    Timer {
        id: clockTimer
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    // ── MPRIS Reactive Player & Deduplication ─────────────────
    function isRealMprisPlayer(p) {
        if (!p) return false;
        var name = (p.dbusName || "").toLowerCase();
        var id = (p.identity || "").toLowerCase();
        if (name.indexOf("playerctld") !== -1 || id.indexOf("playerctld") !== -1) return false;
        return true;
    }

    readonly property var realMprisPlayers: {
        if (!Mpris.players || !Mpris.players.values) return [];
        var list = [];
        for (var i = 0; i < Mpris.players.values.length; i++) {
            var p = Mpris.players.values[i];
            if (root.isRealMprisPlayer(p)) list.push(p);
        }
        return list;
    }

    readonly property var activePlayer: {
        var list = root.realMprisPlayers;
        if (list.length === 0) return null;
        for (var i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing) return list[i];
        }
        return list[0];
    }

    onActivePlayerChanged: {
        if (activePlayer) {
            root.trackPosition = activePlayer.position || 0;
        } else {
            root.trackPosition = 0;
        }
    }

    readonly property bool isMediaPlaying: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false
    readonly property real trackLength: activePlayer ? (activePlayer.length || 0) : 0
    property real trackPosition: 0
    property bool isSeekingMpris: false

    readonly property string trackArtist: {
        if (!root.activePlayer) return "";
        var a = root.activePlayer.trackArtists || root.activePlayer.trackArtist;
        if (!a) return root.activePlayer.identity || "";
        if (Array.isArray(a)) return a.join(", ");
        return a.toString();
    }
    readonly property string trackAlbum: root.activePlayer?.trackAlbum || ""

    Connections {
        target: root.activePlayer
        function onPositionChanged() {
            if (!root.isSeekingMpris && root.activePlayer) {
                root.trackPosition = root.activePlayer.position || 0;
            }
        }
    }

    Timer {
        id: posTimer
        interval: 1000
        repeat: true
        running: (root.currentState === "expanded") && root.isMediaPlaying && (root.trackLength > 0) && !root.isSeekingMpris
        onTriggered: {
            if (root.trackLength > 0) {
                root.trackPosition = Math.min(root.trackPosition + 1.0, root.trackLength);
            }
        }
    }

    function formatTime(sec) {
        if (!sec || isNaN(sec) || sec <= 0) return "0:00";
        var total = Math.floor(sec);
        var m = Math.floor(total / 60);
        var s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    // ── OSD State & Logic ─────────────────────────────────────
    property string osdType: "volume" // "volume" | "brightness"
    property int osdValue: 50
    property bool osdMuted: false

    function triggerOsd(type, val, muted) {
        if (root.currentState === "expanded") return;
        root.osdType = type;
        var maxLimit = (type === "volume") ? 150 : 100;
        root.osdValue = Math.max(0, Math.min(maxLimit, val));
        root.osdMuted = muted;
        root.currentState = "osd";
        dismissTimer.interval = 2400;
        dismissTimer.restart();
    }

    // Reactive PipeWire volume tracker
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }
    property var defaultSink: Pipewire.defaultAudioSink
    property real currentVolume: (defaultSink && defaultSink.audio) ? defaultSink.audio.volume : 0.0
    property bool isAudioMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    property bool pwReady: false

    Component.onCompleted: {
        Qt.callLater(() => { root.pwReady = true; });
    }

    onCurrentVolumeChanged: {
        if (!root.pwReady) return;
        root.triggerOsd("volume", Math.round(root.currentVolume * 100), root.isAudioMuted);
    }
    onIsAudioMutedChanged: {
        if (!root.pwReady) return;
        root.triggerOsd("volume", Math.round(root.currentVolume * 100), root.isAudioMuted);
    }

    // ── Notification Server & Toast State ─────────────────────
    property string toastAppName: ""
    property string toastSummary: ""
    property string toastBody: ""
    property var notificationsHistory: []
    property int notifCounter: 0
    property string pendingJson: ""

    // Debounced and atomic writer for notifications
    Timer {
        id: saveDebounceTimer
        interval: 2000
        repeat: false
        running: false
        onTriggered: root.flushHistoryToDisk()
    }

    Process {
        id: saveProcess
        command: [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"",
            "--",
            root.historyPath
        ]
        stdinEnabled: true
        running: false
        onRunningChanged: {
            if (running) {
                write(root.pendingJson);
                stdinEnabled = false;
            }
        }
    }

    function flushHistoryToDisk() {
        root.pendingJson = JSON.stringify(root.notificationsHistory, null, 2);
        saveProcess.running = false;
        saveProcess.stdinEnabled = true;
        saveProcess.running = true;
    }

    FileView {
        id: historyLoader
        path: root.historyPath
        printErrors: false
        onLoaded: {
            try {
                var parsed = JSON.parse(text());
                if (Array.isArray(parsed)) root.notificationsHistory = parsed;
            } catch (e) {
                root.notificationsHistory = [];
            }
        }
    }

    NotificationServer {
        id: server
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notif => {
            notif.tracked = true;
            root.notifCounter++;
            var uniqueId = Date.now() * 1000 + (root.notifCounter % 1000);
            var entry = {
                "id": uniqueId,
                "time": Date.now(),
                "appName": notif.appName || "Sistema",
                "summary": notif.summary || "",
                "body": notif.body || "",
                "urgency": notif.urgency ? notif.urgency.toString() : "normal"
            };

            var updated = [entry].concat(root.notificationsHistory);
            if (updated.length > 100) updated = updated.slice(0, 100);
            root.notificationsHistory = updated;
            saveDebounceTimer.restart();

            // Display toast if DND is inactive and not in expanded dashboard
            if (!root.dnd && root.currentState !== "expanded") {
                root.toastAppName = entry.appName;
                root.toastSummary = entry.summary;
                root.toastBody = entry.body;
                root.currentState = "toast";
                dismissTimer.interval = 3800;
                dismissTimer.restart();
            }
        }
    }

    function clearAllNotifications(): void {
        root.notificationsHistory = [];
        root.flushHistoryToDisk();
    }

    function removeNotification(id): void {
        var updated = [];
        for (var i = 0; i < root.notificationsHistory.length; i++) {
            if (root.notificationsHistory[i].id !== id) {
                updated.push(root.notificationsHistory[i]);
            }
        }
        root.notificationsHistory = updated;
        root.flushHistoryToDisk();
    }

    // ── IPC Handlers ──────────────────────────────────────────
    IpcHandler {
        target: "dynamicisland"
        function toggle(): void { root.toggleDashboard(); }
        function show(): void { root.showDashboard(); }
        function hide(): void { root.collapseToIdle(); }
    }

    IpcHandler {
        target: "osd"
        function showBrightness(val: string): void {
            var num = parseFloat(val);
            if (isNaN(num)) num = 50;
            root.triggerOsd("brightness", Math.round(num), false);
        }
        function showVolume(val: string, muted: bool): void {
            var num = parseFloat(val);
            if (isNaN(num)) num = 100;
            root.triggerOsd("volume", Math.round(num), !!muted);
        }
    }

    // ── Full-Screen Backdrop Area for Outside Clicks ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        enabled: root.currentState === "expanded"
        onClicked: root.collapseToIdle()
    }

    // ── Physical Dynamic Island Card ──────────────────────────
    Rectangle {
        id: islandCard
        anchors.top: parent.top
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter

        // Absorbs inner clicks so they don't propagate to backdropArea
        MouseArea {
            anchors.fill: parent
        }

        width: {
            if (root.currentState === "expanded") return 760;
            if (root.currentState === "toast") return 420;
            if (root.currentState === "osd") return 300;
            return idleContent.implicitWidth + 28;
        }

        height: {
            if (root.currentState === "expanded") return 460;
            if (root.currentState === "toast") return Math.max(74, toastLayout.implicitHeight + 20);
            if (root.currentState === "osd") return 40;
            return 34;
        }

        radius: (root.currentState === "expanded") ? 22 : 17
        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1
        clip: true

        Behavior on width {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        focus: true
        Keys.onEscapePressed: root.collapseToIdle()

        // ══════════════════════════════════════════════════════════
        // VIEW 1: IDLE COMPACT PILL
        // ══════════════════════════════════════════════════════════
        RowLayout {
            id: idleContent
            visible: root.currentState === "idle"
            anchors.centerIn: parent
            spacing: 8

            // Media Active Indicator
            Text {
                visible: root.isMediaPlaying
                font.family: root.iconFont
                font.pixelSize: 13
                color: Theme.accent
                text: "󰎆"
            }

            // Time and Date string (e.g. "18:35 · Lun 26")
            Text {
                text: Qt.formatDateTime(root.currentTime, "hh:mm · ddd d")
                color: Theme.textPrimary
                font.pixelSize: 12
                font.bold: true
            }

            // Notification / DND status dot
            Text {
                visible: root.dnd || root.notificationsHistory.length > 0
                font.family: root.iconFont
                font.pixelSize: root.dnd ? 12 : 8
                color: root.dnd ? Theme.textMuted : Theme.accent
                text: root.dnd ? "󰂛" : "●"
            }
        }

        MouseArea {
            id: idleArea
            visible: root.currentState === "idle"
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: root.showDashboard()
        }

        // ══════════════════════════════════════════════════════════
        // VIEW 2: TRANSIENT OSD (Volume / Brightness)
        // ══════════════════════════════════════════════════════════
        RowLayout {
            id: osdContent
            visible: root.currentState === "osd"
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10

            Text {
                font.family: root.iconFont
                font.pixelSize: 17
                color: root.osdMuted ? Theme.error : ((root.osdType === "volume" && root.osdValue > 100) ? Theme.error : Theme.accent)
                text: {
                    if (root.osdType === "brightness") return "󰃠";
                    if (root.osdMuted || root.osdValue === 0) return "󰝟";
                    if (root.osdValue < 33) return "󰕿";
                    if (root.osdValue < 66) return "󰖀";
                    return "󰕾";
                }
            }

            // Dual color progress bar
            Rectangle {
                id: osdTrack
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: Theme.surfaceContainer
                clip: true

                // Base fill (0 - 100%)
                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    radius: 4
                    color: root.osdMuted ? Theme.error : Theme.accent
                    width: {
                        if (root.osdType === "volume") {
                            var b = Math.min(100, root.osdValue);
                            return parent.width * (b / 150.0);
                        }
                        return parent.width * (Math.min(100, root.osdValue) / 100.0);
                    }
                }

                // Over-amplification fill (100 - 150%)
                Rectangle {
                    visible: root.osdType === "volume" && root.osdValue > 100
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    x: parent.width * (100.0 / 150.0)
                    width: Math.max(0, parent.width * ((root.osdValue - 100) / 150.0))
                    radius: 4
                    color: Theme.error
                }

                // 100% divider line
                Rectangle {
                    visible: root.osdType === "volume"
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    x: Math.round(parent.width * (100.0 / 150.0)) - 1
                    width: 2
                    color: Theme.islandSurfaceBorder
                }
            }

            Text {
                text: root.osdMuted ? "Mute" : root.osdValue + "%"
                color: (root.osdType === "volume" && root.osdValue > 100) ? Theme.error : Theme.textPrimary
                font.pixelSize: 12
                font.bold: true
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
            }
        }

        // ══════════════════════════════════════════════════════════
        // VIEW 3: TRANSIENT NOTIFICATION TOAST
        // ══════════════════════════════════════════════════════════
        RowLayout {
            id: toastLayout
            visible: root.currentState === "toast"
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                color: Theme.itemSelected

                Text {
                    anchors.centerIn: parent
                    font.family: root.iconFont
                    font.pixelSize: 16
                    color: Theme.accent
                    text: "󰂚"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: root.toastAppName
                        color: Theme.accent
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "ahora"
                        color: Theme.textMuted
                        font.pixelSize: 10
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.toastSummary
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    visible: root.toastBody.length > 0
                    Layout.fillWidth: true
                    text: root.toastBody
                    color: Theme.textSecondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }

        MouseArea {
            id: toastArea
            visible: root.currentState === "toast"
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.collapseToIdle()
        }

        // ══════════════════════════════════════════════════════════
        // VIEW 4: EXPANDED DASHBOARD (Bento Grid)
        // ══════════════════════════════════════════════════════════
        ColumnLayout {
            id: dashboardContent
            visible: root.currentState === "expanded"
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            // Dashboard Header Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    font.family: root.iconFont
                    font.pixelSize: 18
                    color: Theme.accent
                    text: "󰃮"
                }

                Text {
                    text: "Dashboard Central"
                    color: Theme.textPrimary
                    font.pixelSize: 15
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 14
                    color: dashCloseArea.containsMouse ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 14
                        color: Theme.textSecondary
                        text: "󰅖"
                    }

                    MouseArea {
                        id: dashCloseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.collapseToIdle()
                    }
                }
            }

            // Main Columns
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                // ── LEFT COLUMN: Calendar & Quick Timer ────────────────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 360
                    radius: 14
                    color: Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.04) : Qt.rgba(0.0, 0.0, 0.0, 0.03)
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Interactive Month Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            property date viewDate: root.currentTime

                            Rectangle {
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: 13
                                color: calPrevArea.containsMouse ? Theme.itemHover : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.textSecondary
                                    text: "󰅁"
                                }
                                MouseArea {
                                    id: calPrevArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var d = new Date(parent.parent.viewDate);
                                        d.setMonth(d.getMonth() - 1);
                                        parent.parent.viewDate = d;
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: Qt.formatDateTime(parent.viewDate, "MMMM yyyy").toUpperCase()
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Rectangle {
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: 13
                                color: calNextArea.containsMouse ? Theme.itemHover : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.textSecondary
                                    text: "󰅂"
                                }
                                MouseArea {
                                    id: calNextArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var d = new Date(parent.parent.viewDate);
                                        d.setMonth(d.getMonth() + 1);
                                        parent.parent.viewDate = d;
                                    }
                                }
                            }
                        }

                        // Day of week labels
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Repeater {
                                model: ["L", "M", "M", "J", "V", "S", "D"]
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData
                                    color: Theme.textMuted
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }

                        // Calendar Month Days Grid (5-6 weeks)
                        GridLayout {
                            id: calGrid
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 7
                            rowSpacing: 4
                            columnSpacing: 2

                            Repeater {
                                model: 35 // 5 weeks view
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 8

                                    // Calculate day number relative to current viewDate
                                    readonly property int dayNumber: {
                                        var now = root.currentTime;
                                        var firstDay = new Date(now.getFullYear(), now.getMonth(), 1).getDay();
                                        var shift = (firstDay === 0) ? 6 : (firstDay - 1);
                                        var d = index - shift + 1;
                                        return (d > 0 && d <= 31) ? d : 0;
                                    }
                                    readonly property bool isToday: dayNumber === root.currentTime.getDate()

                                    color: isToday ? Theme.accent : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        visible: parent.dayNumber > 0
                                        text: parent.dayNumber.toString()
                                        color: parent.isToday ? Theme.textOnPrimary : Theme.textPrimary
                                        font.pixelSize: 12
                                        font.bold: parent.isToday
                                    }
                                }
                            }
                        }

                        // Quick Timer / Pomodoro Widget
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 52
                            radius: 12
                            color: Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 16
                                    color: Theme.accent
                                    text: "󰄉"
                                }

                                Text {
                                    id: timerDisplay
                                    property int secondsLeft: 0
                                    property bool running: false
                                    text: {
                                        if (secondsLeft <= 0) return "Timer: Listo";
                                        var m = Math.floor(secondsLeft / 60);
                                        var s = secondsLeft % 60;
                                        return (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s);
                                    }
                                    color: running ? Theme.accent : Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                Timer {
                                    id: quickTimer
                                    interval: 1000
                                    repeat: true
                                    running: timerDisplay.running && timerDisplay.secondsLeft > 0
                                    onTriggered: {
                                        timerDisplay.secondsLeft--;
                                        if (timerDisplay.secondsLeft <= 0) {
                                            timerDisplay.running = false;
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                // Quick Presets (5m, 15m, 25m)
                                Repeater {
                                    model: [
                                        { label: "5m", sec: 300 },
                                        { label: "15m", sec: 900 },
                                        { label: "25m", sec: 1500 }
                                    ]
                                    delegate: Rectangle {
                                        implicitWidth: 38
                                        implicitHeight: 28
                                        radius: 8
                                        color: timerBtnArea.containsMouse ? Theme.itemSelected : Theme.itemHover

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: Theme.textPrimary
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: timerBtnArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                timerDisplay.secondsLeft = modelData.sec;
                                                timerDisplay.running = true;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── RIGHT COLUMN: Notifications Center & MPRIS ─────────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 370
                    radius: 14
                    color: Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.04) : Qt.rgba(0.0, 0.0, 0.0, 0.03)
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Notifications Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: Theme.accent
                                text: "󰂚"
                            }

                            Text {
                                text: "Notificaciones (" + root.notificationsHistory.length + ")"
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Item { Layout.fillWidth: true }

                            // Clear All Button
                            Rectangle {
                                visible: root.notificationsHistory.length > 0
                                implicitWidth: 76
                                implicitHeight: 24
                                radius: 6
                                color: clearArea.containsMouse ? Theme.itemSelected : "transparent"

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 12
                                        color: Theme.textSecondary
                                        text: "󰎟"
                                    }
                                    Text {
                                        text: "Limpiar"
                                        color: Theme.textSecondary
                                        font.pixelSize: 11
                                    }
                                }

                                MouseArea {
                                    id: clearArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.clearAllNotifications()
                                }
                            }
                        }

                        // Notifications Scroll List
                        ListView {
                            id: notifList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 6
                            model: root.notificationsHistory

                            delegate: Rectangle {
                                required property var modelData
                                width: notifList.width
                                implicitHeight: notifRow.implicitHeight + 14
                                radius: 10
                                color: itemHoverArea.containsMouse ? Theme.itemHover : Theme.surfaceContainer

                                RowLayout {
                                    id: notifRow
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: modelData.appName || "App"
                                                color: Theme.accent
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: modelData.summary || ""
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Text {
                                            visible: (modelData.body || "").length > 0
                                            Layout.fillWidth: true
                                            text: modelData.body || ""
                                            color: Theme.textSecondary
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }
                                    }

                                    // Dismiss button
                                    Rectangle {
                                        implicitWidth: 22
                                        implicitHeight: 22
                                        radius: 11
                                        color: delArea.containsMouse ? Theme.itemSelected : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: root.iconFont
                                            font.pixelSize: 11
                                            color: Theme.textMuted
                                            text: "󰅖"
                                        }

                                        MouseArea {
                                            id: delArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.removeNotification(modelData.id)
                                        }
                                    }
                                }

                                MouseArea {
                                    id: itemHoverArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                }
                            }

                            Text {
                                visible: root.notificationsHistory.length === 0
                                anchors.centerIn: parent
                                text: "No hay notificaciones"
                                color: Theme.textMuted
                                font.pixelSize: 12
                            }
                        }

                        // MPRIS Media Card (Bottom of Right Column)
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: mprisCol.implicitHeight + 20
                            radius: 14
                            color: Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            ColumnLayout {
                                id: mprisCol
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                // Top Row: Album Art + Info Column + Controls
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    // Album Art Container (48x48)
                                    Rectangle {
                                        implicitWidth: 48
                                        implicitHeight: 48
                                        radius: 10
                                        color: Theme.surface
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1
                                        clip: true

                                        Image {
                                            id: coverImage
                                            anchors.fill: parent
                                            source: (root.activePlayer && root.activePlayer.trackArtUrl) ? root.activePlayer.trackArtUrl : ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            smooth: true
                                            visible: status === Image.Ready && source.toString().length > 0
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !coverImage.visible
                                            font.family: root.iconFont
                                            font.pixelSize: 22
                                            color: root.isMediaPlaying ? Theme.accent : Theme.textMuted
                                            text: "󰎆"
                                        }
                                    }

                                    // Info Column: Title (Marquee) + Artist/Album
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Item {
                                            id: titleContainer
                                            Layout.fillWidth: true
                                            implicitHeight: 18
                                            clip: true

                                            TextMetrics {
                                                id: titleMetrics
                                                font: titleText.font
                                                text: titleText.text
                                            }

                                            Text {
                                                id: titleText
                                                text: root.activePlayer ? (root.activePlayer.trackTitle || "Sin reproducción") : "Sin reproductor"
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true

                                                readonly property bool shouldMarquee: (titleMetrics.width > titleContainer.width) && root.isMediaPlaying

                                                onShouldMarqueeChanged: {
                                                    if (!shouldMarquee) x = 0;
                                                }
                                                onTextChanged: {
                                                    x = 0;
                                                    if (shouldMarquee) marqueeAnim.restart();
                                                }

                                                SequentialAnimation on x {
                                                    id: marqueeAnim
                                                    running: titleText.shouldMarquee
                                                    loops: Animation.Infinite

                                                    PauseAnimation { duration: 1500 }
                                                    NumberAnimation {
                                                        from: 0
                                                        to: -(titleMetrics.width - titleContainer.width + 12)
                                                        duration: Math.max(1000, (titleMetrics.width - titleContainer.width) * 35)
                                                        easing.type: Easing.Linear
                                                    }
                                                    PauseAnimation { duration: 1500 }
                                                    NumberAnimation {
                                                        from: -(titleMetrics.width - titleContainer.width + 12)
                                                        to: 0
                                                        duration: 500
                                                        easing.type: Easing.OutCubic
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                if (!root.activePlayer) return "MPRIS inactivo";
                                                var art = root.trackArtist;
                                                var alb = root.trackAlbum;
                                                if (art.length > 0 && alb.length > 0) return art + " · " + alb;
                                                if (art.length > 0) return art;
                                                if (alb.length > 0) return alb;
                                                return root.activePlayer.identity || "Reproduciendo";
                                            }
                                            color: Theme.textSecondary
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Controls: Prev, Play/Pause, Next
                                    RowLayout {
                                        spacing: 6

                                        Rectangle {
                                            implicitWidth: 28
                                            implicitHeight: 28
                                            radius: 14
                                            color: prevArea.containsMouse ? Theme.itemHover : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                font.family: root.iconFont
                                                font.pixelSize: 14
                                                color: Theme.textPrimary
                                                text: "󰒮"
                                            }
                                            MouseArea {
                                                id: prevArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.activePlayer) root.activePlayer.previous()
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 34
                                            implicitHeight: 34
                                            radius: 17
                                            color: Theme.accent
                                            Text {
                                                anchors.centerIn: parent
                                                font.family: root.iconFont
                                                font.pixelSize: 16
                                                color: Theme.textOnPrimary
                                                text: root.isMediaPlaying ? "󰏤" : "󰐊"
                                            }
                                            MouseArea {
                                                id: playArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (root.activePlayer) {
                                                        if (typeof root.activePlayer.playPause === "function") root.activePlayer.playPause();
                                                        else if (root.isMediaPlaying) root.activePlayer.pause();
                                                        else root.activePlayer.play();
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 28
                                            implicitHeight: 28
                                            radius: 14
                                            color: nextArea.containsMouse ? Theme.itemHover : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                font.family: root.iconFont
                                                font.pixelSize: 14
                                                color: Theme.textPrimary
                                                text: "󰒭"
                                            }
                                            MouseArea {
                                                id: nextArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.activePlayer) root.activePlayer.next()
                                            }
                                        }
                                    }
                                }

                                // Bottom Row: Scrubber Progress Track + Timestamps
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: root.formatTime(root.trackPosition)
                                        color: Theme.textSecondary
                                        font.pixelSize: 10
                                        font.family: "JetBrains Mono"
                                        Layout.preferredWidth: 32
                                        horizontalAlignment: Text.AlignLeft
                                    }

                                    Rectangle {
                                        id: scrubberTrack
                                        Layout.fillWidth: true
                                        implicitHeight: scrubHover.hovered || scrubberMouse.dragActive ? 6 : 4
                                        radius: 3
                                        color: Theme.islandSurfaceBorder

                                        Behavior on implicitHeight {
                                            NumberAnimation { duration: 120 }
                                        }

                                        HoverHandler {
                                            id: scrubHover
                                        }

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: root.trackLength > 0 ? Math.max(0, Math.min(parent.width, parent.width * (root.trackPosition / root.trackLength))) : 0
                                            radius: 3
                                            color: Theme.accent
                                        }

                                        Rectangle {
                                            visible: (scrubHover.hovered || scrubberMouse.dragActive) && root.trackLength > 0
                                            x: Math.max(0, Math.min(scrubberTrack.width - 10, (root.trackPosition / root.trackLength) * scrubberTrack.width - 5))
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 10
                                            height: 10
                                            radius: 5
                                            color: Theme.textPrimary
                                            border.color: Theme.accent
                                            border.width: 1
                                        }

                                        MouseArea {
                                            id: scrubberMouse
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            property bool dragActive: false

                                            function updateFromMouse(mouseX) {
                                                if (!root.activePlayer || root.trackLength <= 0) return;
                                                var frac = Math.max(0.0, Math.min(1.0, mouseX / scrubberTrack.width));
                                                root.trackPosition = frac * root.trackLength;
                                            }

                                            onPressed: mouse => {
                                                dragActive = true;
                                                root.isSeekingMpris = true;
                                                updateFromMouse(mouse.x);
                                            }
                                            onPositionChanged: mouse => {
                                                if (dragActive) updateFromMouse(mouse.x);
                                            }
                                            onReleased: mouse => {
                                                if (dragActive) {
                                                    dragActive = false;
                                                    root.isSeekingMpris = false;
                                                    if (root.activePlayer && root.trackLength > 0) {
                                                        var frac = Math.max(0.0, Math.min(1.0, mouse.x / scrubberTrack.width));
                                                        root.activePlayer.position = frac * root.trackLength;
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        text: root.formatTime(root.trackLength)
                                        color: Theme.textSecondary
                                        font.pixelSize: 10
                                        font.family: "JetBrains Mono"
                                        Layout.preferredWidth: 32
                                        horizontalAlignment: Text.AlignRight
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
