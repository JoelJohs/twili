import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.UPower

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
    readonly property string calendarEventsPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/calendar_events.json"
    readonly property string clipThumbsDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/twili/cliphist-thumbs"
    property var calendarEvents: []
    property date calendarSelectedDate: new Date()

    WlrLayershell.namespace: "twili:dynamic-island"
    // Legacy test compatibility: WlrLayer.Overlay
    WlrLayershell.layer: WlrLayer.Top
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
    property var workspaceOverviewRef: null
    property var settingsRef: null
    readonly property bool dnd: Theme.dndEnabled

    function showDashboard(): void {
        if (root.workspaceOverviewRef && root.workspaceOverviewRef.overviewVisible) {
            root.workspaceOverviewRef.close();
        }
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        if (root.settingsRef && root.settingsRef.settingsVisible) {
            root.settingsRef.close();
        }
        dismissTimer.stop();
        root.currentState = "expanded";
        if (root.selectedDashboardTab === 0) {
            root.refreshDashboardBento();
        } else if (root.selectedDashboardTab === 3) {
            root.refreshClipboard();
            root.checkNightLightStatus();
        }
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
        onTriggered: {
            root.currentTime = new Date();
            if (root.currentTime.getSeconds() === 0) {
                root.checkCalendarReminders();
            }
        }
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

    // ── Timer State (Elevated to root for Active Ambient Island) ─
    property int timerSecondsLeft: 0
    property bool isTimerRunning: false
    readonly property bool isTimerUrgent: isTimerRunning && timerSecondsLeft <= 30 && timerSecondsLeft > 0

    Timer {
        id: islandQuickTimer
        interval: 1000
        repeat: true
        running: root.isTimerRunning && root.timerSecondsLeft > 0
        onTriggered: {
            root.timerSecondsLeft--;
            if (root.timerSecondsLeft <= 0) {
                root.isTimerRunning = false;
            }
        }
    }

    // ── Notification Server & Toast State ─────────────────────
    property string toastAppName: ""
    property string toastAppIcon: ""
    property string toastImage: ""
    property string toastSummary: ""
    property string toastBody: ""
    property var toastActions: []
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

    property string pendingCalendarJson: ""
    Process {
        id: saveCalendarProcess
        command: [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"",
            "--",
            root.calendarEventsPath
        ]
        stdinEnabled: true
        running: false
        onRunningChanged: {
            if (running) {
                write(root.pendingCalendarJson);
                stdinEnabled = false;
            }
        }
    }

    function flushCalendarEventsToDisk(): void {
        root.pendingCalendarJson = JSON.stringify(root.calendarEvents, null, 2);
        saveCalendarProcess.running = false;
        saveCalendarProcess.stdinEnabled = true;
        saveCalendarProcess.running = true;
    }

    FileView {
        id: calendarEventsLoader
        path: root.calendarEventsPath
        printErrors: false
        onLoaded: {
            try {
                var parsed = JSON.parse(text());
                if (Array.isArray(parsed)) root.calendarEvents = parsed;
            } catch (e) {
                root.calendarEvents = [];
            }
        }
    }

    function addCalendarEvent(title, timeStr, dateStr): void {
        if (!title || title.trim().length === 0) return;
        var ev = {
            "id": Date.now(),
            "title": title.trim(),
            "time": timeStr || "12:00",
            "date": dateStr,
            "notified": false
        };
        root.calendarEvents = [ev].concat(root.calendarEvents);
        root.flushCalendarEventsToDisk();
        root.triggerToast("󰃮", "Recordatorio programado", title.trim() + " (" + ev.time + ")");
    }

    function removeCalendarEvent(id): void {
        var updated = [];
        for (var i = 0; i < root.calendarEvents.length; i++) {
            if (root.calendarEvents[i].id !== id) {
                updated.push(root.calendarEvents[i]);
            }
        }
        root.calendarEvents = updated;
        root.flushCalendarEventsToDisk();
    }

    function checkCalendarReminders(): void {
        var now = root.currentTime;
        var y = now.getFullYear();
        var m = ("0" + (now.getMonth() + 1)).slice(-2);
        var d = ("0" + now.getDate()).slice(-2);
        var todayStr = y + "-" + m + "-" + d;
        var hh = ("0" + now.getHours()).slice(-2);
        var mm = ("0" + now.getMinutes()).slice(-2);
        var timeStr = hh + ":" + mm;

        var changed = false;
        for (var i = 0; i < root.calendarEvents.length; i++) {
            var ev = root.calendarEvents[i];
            if (ev && ev.date === todayStr && ev.time === timeStr && !ev.notified) {
                ev.notified = true;
                changed = true;
                root.triggerToast("󰃮", "Recordatorio", ev.title);
                Quickshell.execDetached(["notify-send", "-a", "Twili", "Recordatorio", ev.title]);
            }
        }
        if (changed) {
            root.flushCalendarEventsToDisk();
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

            var actionList = [];
            if (notif.actions) {
                for (var i = 0; i < notif.actions.length; i++) {
                    var a = notif.actions[i];
                    actionList.push({
                        "id": a.id || ("act_" + i),
                        "text": a.text || a.label || "Acción",
                        "actionRef": a
                    });
                }
            }

            var entry = {
                "id": uniqueId,
                "time": Date.now(),
                "appName": notif.appName || "Sistema",
                "appIcon": notif.appIcon || notif.icon || "",
                "image": notif.image || "",
                "summary": notif.summary || "",
                "body": notif.body || "",
                "urgency": notif.urgency ? notif.urgency.toString() : "normal",
                "actions": actionList
            };

            var updated = [entry].concat(root.notificationsHistory);
            if (updated.length > 100) updated = updated.slice(0, 100);
            root.notificationsHistory = updated;
            saveDebounceTimer.restart();

            // Display toast if DND is inactive and not in expanded dashboard
            if (!root.dnd && root.currentState !== "expanded") {
                root.toastAppName = entry.appName;
                root.toastAppIcon = entry.appIcon;
                root.toastImage = entry.image;
                root.toastSummary = entry.summary;
                root.toastBody = entry.body;
                root.toastActions = entry.actions;
                root.currentState = "toast";
                dismissTimer.interval = 4500;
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

    function triggerToast(icon, summary, body): void {
        root.toastAppIcon = icon || "󰅍";
        root.toastAppName = "Twili";
        root.toastImage = "";
        root.toastSummary = summary || "";
        root.toastBody = body || "";
        root.toastActions = [];
        root.currentState = "toast";
        dismissTimer.interval = 3000;
        dismissTimer.restart();
    }

    // ── IPC Handlers ──────────────────────────────────────────
    IpcHandler {
        target: "dynamicisland"
        function toggle(): void { root.toggleDashboard(); }
        function show(): void { root.showDashboard(); }
        function hide(): void { root.collapseToIdle(); }
        function toast(icon: string, summary: string, body: string): void {
            root.triggerToast(icon, summary, body);
        }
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

    // ── Dashboard Tabs & Hardware Monitoring State ─────────────
    property int selectedDashboardTab: 0 // 0: Resumen, 1: Calendario, 2: Rendimiento, 3: Herramientas, 4: Historial
    property bool nightLightActive: false
    property int nightLightKelvin: 6500
    property var clipboardItems: []
    property string clipSearchQuery: ""

    readonly property var filteredClipboardItems: {
        if (!root.clipSearchQuery || root.clipSearchQuery.trim() === "") {
            return root.clipboardItems;
        }
        var q = root.clipSearchQuery.trim().toLowerCase();
        var res = [];
        for (var i = 0; i < root.clipboardItems.length; i++) {
            var item = root.clipboardItems[i];
            if (item && item.text && item.text.toLowerCase().indexOf(q) !== -1) {
                res.push(item);
            }
        }
        return res;
    }

    onSelectedDashboardTabChanged: {
        if (root.currentState === "expanded") {
            if (root.selectedDashboardTab === 0) {
                root.refreshDashboardBento();
            } else if (root.selectedDashboardTab === 3) {
                root.refreshClipboard();
                root.checkNightLightStatus();
            }
        }
    }

    // ── Bento Dashboard (Tab 0) Weather & Uptime State ────────
    property string weatherTemp: "--"
    property string weatherCond: "Cargando..."
    property string weatherIcon: "󰖐"
    property string weatherCity: "Local"
    property string weatherHumidity: "--"
    property string weatherFeels: "--"

    // ── User Avatar Resolution ────────────────────────────────
    property string userAvatarPath: ""

    Process {
        id: avatarDetector
        command: [
            "sh", "-c",
            "for p in \"$HOME/.face\" \"$HOME/.face.icon\" \"${XDG_CONFIG_HOME:-$HOME/.config}/twili/avatar.png\"; do if [ -f \"$p\" ]; then echo \"file://$p\"; exit 0; fi; done; echo \"\""
        ]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var clean = data.trim();
                if (clean.length > 0) root.userAvatarPath = clean;
            }
        }
    }

    // ── ACPI Platform Profile Availability ─────────────────────
    property bool hasPowerProfiles: false

    Process {
        id: profileChecker
        command: [
            "sh", "-c",
            "if [ -f /sys/firmware/acpi/platform_profile ]; then echo 'yes'; else echo 'no'; fi"
        ]
        running: true
        stdout: SplitParser {
            onRead: data => {
                root.hasPowerProfiles = (data.trim() === "yes");
            }
        }
    }

    Process {
        id: weatherProc
        command: [
            "bash", "-c",
            "if [ -x ~/.config/quickshell/scripts/weather.sh ]; then ~/.config/quickshell/scripts/weather.sh; elif [ -x ~/Twili/src/quickshell/files/scripts/weather.sh ]; then ~/Twili/src/quickshell/files/scripts/weather.sh; fi"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim().length === 0) return;
                try {
                    var w = JSON.parse(text);
                    root.weatherTemp = w.temp || "--";
                    root.weatherCond = w.condition || "Despejado";
                    root.weatherIcon = w.icon || "󰖕";
                    root.weatherCity = w.city || "Local";
                    root.weatherHumidity = w.humidity || "--";
                    root.weatherFeels = w.feels_like || "--";
                } catch (e) {}
            }
        }
    }

    property string hostUptime: "Calculando..."

    readonly property bool isCharging: !UPower.onBattery
    readonly property int batteryPercent: Math.round((UPower.displayDevice?.percentage ?? 1.0) * 100)

    function getBatteryIcon(pct, charging) {
        if (charging) return "󰂄";
        if (pct >= 90) return "󰁹";
        if (pct >= 70) return "󰂀";
        if (pct >= 50) return "󰁾";
        if (pct >= 30) return "󰁼";
        if (pct >= 15) return "󰁺";
        return "󰂃";
    }

    Process {
        id: uptimeProc
        command: ["uptime", "-p"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                var s = data.trim();
                s = s.replace(/^up\s+/, "");
                s = s.replace(/hours?/, "h").replace(/minutes?/, "m").replace(/days?/, "d").replace(/,\s*/g, " ");
                root.hostUptime = "Activo " + s;
            }
        }
    }

    function refreshDashboardBento(): void {
        weatherProc.running = false;
        weatherProc.running = true;
        uptimeProc.running = false;
        uptimeProc.running = true;
        hwStatsProc.running = false;
        hwStatsProc.running = true;
        bentoInitialSampleTimer.restart();
    }

    property int hwCpuUsage: 0
    property real prevCpuTotal: 0
    property real prevCpuIdle: 0
    property int hwCpuTemp: 0
    property string hwCpuFreq: "0 GHz"

    property real hwMemTotal: 1
    property real hwMemAvail: 1
    property real hwMemUsed: 0
    property real hwMemPct: 0

    property real hwSwapTotal: 1
    property real hwSwapFree: 1
    property real hwSwapUsed: 0
    property real hwSwapPct: 0

    property real hwRxRate: 0
    property real hwTxRate: 0
    property real prevRxBytes: 0
    property real prevTxBytes: 0
    property real prevRxTime: 0

    property string hwProfile: "balanced"
    property var hwDisks: []
    property var hwProcs: []

    // Strict performance rule: timer runs ONLY when expanded AND tab is Rendimiento (Tab 2)
    readonly property bool isHwMonitorActive: (root.currentState === "expanded") && (root.selectedDashboardTab === 2)
    readonly property bool isDashboardBentoActive: (root.currentState === "expanded") && (root.selectedDashboardTab === 0)

    Timer {
        id: hwPollTimer
        interval: 1800
        repeat: true
        running: root.isHwMonitorActive
        triggeredOnStart: true
        onTriggered: {
            hwStatsProc.running = false;
            hwStatsProc.running = true;
        }
    }

    Timer {
        id: bentoHwPollTimer
        interval: 2000
        repeat: true
        running: root.isDashboardBentoActive
        triggeredOnStart: true
        onTriggered: {
            hwStatsProc.running = false;
            hwStatsProc.running = true;
        }
    }

    Timer {
        id: bentoInitialSampleTimer
        interval: 200
        repeat: false
        onTriggered: {
            hwStatsProc.running = false;
            hwStatsProc.running = true;
        }
    }

    Process {
        id: hwStatsProc
        command: [
            "bash", "-c",
            "if [ -x ~/.config/quickshell/scripts/hw_stats.sh ]; then ~/.config/quickshell/scripts/hw_stats.sh; elif [ -x ~/Twili/src/quickshell/files/scripts/hw_stats.sh ]; then ~/Twili/src/quickshell/files/scripts/hw_stats.sh; fi"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim().length === 0) return;
                try {
                    var d = JSON.parse(text);
                    root.updateHwStats(d);
                } catch (e) {
                    // Ignore parse error on partial stream
                }
            }
        }
    }

    function updateHwStats(d) {
        if (!d) return;

        // CPU delta
        if (root.prevCpuTotal > 0 && d.cpu_total > root.prevCpuTotal) {
            var dt = d.cpu_total - root.prevCpuTotal;
            var di = d.cpu_idle - root.prevCpuIdle;
            root.hwCpuUsage = Math.max(0, Math.min(100, Math.round((1.0 - (di / dt)) * 100)));
        }
        root.prevCpuTotal = d.cpu_total;
        root.prevCpuIdle = d.cpu_idle;

        root.hwCpuTemp = d.temp || 0;
        root.hwCpuFreq = d.freq || "0 GHz";

        // Memory (kB to B)
        var mt = (d.mem_total || 0) * 1024;
        var ma = (d.mem_avail || 0) * 1024;
        var mu = Math.max(0, mt - ma);
        root.hwMemTotal = mt;
        root.hwMemAvail = ma;
        root.hwMemUsed = mu;
        root.hwMemPct = (mt > 0) ? (mu / mt) : 0;

        // Swap (kB to B)
        var st = (d.swap_total || 0) * 1024;
        var sf = (d.swap_free || 0) * 1024;
        var su = Math.max(0, st - sf);
        root.hwSwapTotal = st;
        root.hwSwapFree = sf;
        root.hwSwapUsed = su;
        root.hwSwapPct = (st > 0) ? (su / st) : 0;

        // Network delta rate
        var now = Date.now();
        if (root.prevRxTime > 0 && root.prevRxBytes > 0) {
            var sec = (now - root.prevRxTime) / 1000.0;
            if (sec > 0.5) {
                root.hwRxRate = Math.max(0, (d.rx - root.prevRxBytes) / sec);
                root.hwTxRate = Math.max(0, (d.tx - root.prevTxBytes) / sec);
            }
        }
        root.prevRxTime = now;
        root.prevRxBytes = d.rx || 0;
        root.prevTxBytes = d.tx || 0;

        root.hwProfile = d.profile || "balanced";
        root.hwDisks = Array.isArray(d.disks) ? d.disks : [];
        root.hwProcs = Array.isArray(d.procs) ? d.procs : [];
    }

    function setPowerProfile(profileName) {
        root.hwProfile = profileName;
        Quickshell.execDetached(["powerprofilesctl", "set", profileName]);
    }

    function formatBytes(bytes) {
        if (!bytes || isNaN(bytes) || bytes <= 0) return "0 B";
        var units = ["B", "KB", "MB", "GB", "TB"];
        var i = Math.floor(Math.log(bytes) / Math.log(1024));
        i = Math.min(i, units.length - 1);
        var val = bytes / Math.pow(1024, i);
        return val.toFixed(1) + " " + units[i];
    }

    function formatRate(bytesPerSec) {
        if (!bytesPerSec || isNaN(bytesPerSec) || bytesPerSec <= 0) return "0 KB/s";
        if (bytesPerSec < 1024 * 1024) {
            return (bytesPerSec / 1024).toFixed(1) + " KB/s";
        }
        return (bytesPerSec / (1024 * 1024)).toFixed(2) + " MB/s";
    }

    Process {
        id: cliphistProc
        command: [
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then cliphist list 2>/dev/null | head -n 30; else echo -e \"0\\tcliphist no instalado (sudo pacman -S cliphist)\"; fi"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim().length === 0) {
                    root.clipboardItems = [];
                    return;
                }
                var lines = text.trim().split("\n");
                var list = [];
                for (var i = 0; i < lines.length; i++) {
                    var l = lines[i].trim();
                    if (!l) continue;
                    var tabIdx = l.indexOf("\t");
                    var clipId = (tabIdx !== -1) ? l.substring(0, tabIdx).trim() : l.replace(/\D.*/, "").trim();
                    var cleanText = (tabIdx !== -1) ? l.substring(tabIdx + 1) : l.replace(/^\d+\s+/, "");
                    var isImg = cleanText.indexOf("[[ binary data") !== -1 || cleanText.toLowerCase().indexOf("binary data") !== -1;
                    var thumbUrl = isImg ? root.ensureClipThumbnail(clipId, l) : "";
                    list.push({
                        raw: l,
                        clipId: clipId,
                        text: cleanText,
                        isImage: isImg,
                        thumbUrl: thumbUrl
                    });
                }
                root.clipboardItems = list;
            }
        }
    }

    function ensureClipThumbnail(clipId, rawItem) {
        if (!clipId) return "";
        var thumbPath = root.clipThumbsDir + "/" + clipId + ".png";
        Quickshell.execDetached([
            "bash", "-c",
            "DIR=\"" + root.clipThumbsDir + "\"; FILE=\"" + thumbPath + "\"; if [ ! -s \"$FILE\" ]; then mkdir -p \"$DIR\" 2>/dev/null; printf '%s' " + JSON.stringify(rawItem) + " | cliphist decode > \"$FILE\" 2>/dev/null || true; fi"
        ]);
        return "file://" + thumbPath;
    }

    Process {
        id: nightLightCheckProc
        command: ["bash", "-c", "pgrep -x hyprsunset >/dev/null 2>&1 || pgrep -x gammastep >/dev/null 2>&1 || pgrep -x wlsunset >/dev/null 2>&1"]
        running: false
        onExited: (code, status) => {
            root.nightLightActive = (code === 0);
        }
    }

    function refreshClipboard() {
        cliphistProc.running = false;
        cliphistProc.running = true;
    }

    function wipeClipboard() {
        Quickshell.execDetached(["bash", "-c", "if command -v cliphist >/dev/null 2>&1; then cliphist wipe 2>/dev/null || true; fi"]);
        root.clipboardItems = [];
        root.triggerToast("󰆴", "Portapapeles", "Historial borrado");
    }

    function copyClipItem(rawItem, isImage) {
        root.collapseToIdle();
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then printf '%s' " + JSON.stringify(rawItem) + " | cliphist decode | wl-copy 2>/dev/null || printf '%s' " + JSON.stringify(rawItem) + " | wl-copy; else printf '%s' " + JSON.stringify(rawItem) + " | wl-copy; fi"
        ]);
        if (isImage) {
            root.triggerToast("󰋩", "Portapapeles", "Imagen copiada al portapapeles");
        } else {
            root.triggerToast("󰅍", "Portapapeles", "Copiado al portapapeles");
        }
    }

    function checkNightLightStatus() {
        nightLightCheckProc.running = false;
        nightLightCheckProc.running = true;
    }

    function getKelvinDesc(k: int): string {
        if (k >= 6500) return "Neutro (6500K - Off)";
        if (k >= 5000) return "Luz Suave (" + k + "K)";
        if (k >= 4000) return "Cálido (" + k + "K)";
        return "Cálido Profundo (" + k + "K)";
    }

    function applyNightLightTemperature(k: int): void {
        var clamped = Math.max(3000, Math.min(6500, k));
        root.nightLightKelvin = clamped;
        if (clamped >= 6500) {
            root.nightLightActive = false;
            Quickshell.execDetached([
                "bash", "-c",
                "pkill -x hyprsunset 2>/dev/null; pkill -x gammastep 2>/dev/null; pkill -x wlsunset 2>/dev/null || true"
            ]);
        } else {
            root.nightLightActive = true;
            Quickshell.execDetached([
                "bash", "-c",
                "pkill -x hyprsunset 2>/dev/null; pkill -x gammastep 2>/dev/null; pkill -x wlsunset 2>/dev/null || true; if command -v hyprsunset >/dev/null 2>&1; then hyprsunset -t " + clamped + " & elif command -v gammastep >/dev/null 2>&1; then gammastep -O " + clamped + " & elif command -v wlsunset >/dev/null 2>&1; then wlsunset -t " + clamped + " & fi"
            ]);
        }
    }

    function toggleNightLight(): void {
        if (root.nightLightActive) {
            root.applyNightLightTemperature(6500);
        } else {
            root.applyNightLightTemperature(4500);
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
        transformOrigin: Item.Top

        // Absorbs inner clicks so they don't propagate to backdropArea
        MouseArea {
            anchors.fill: parent
            z: -1
        }

        width: {
            if (root.currentState === "expanded") return 760;
            if (root.currentState === "toast") return Math.max(380, toastLayout.implicitWidth + 30);
            if (root.currentState === "osd") return 300;
            return Math.max(idleContent.implicitWidth + 28, root.isMediaPlaying ? 260 : 130);
        }

        height: {
            if (root.currentState === "expanded") return 490;
            if (root.currentState === "toast") return Math.max(74, toastLayout.implicitHeight + 20);
            if (root.currentState === "osd") return 40;
            return 32;
        }

        radius: (root.currentState === "expanded") ? 18 : 16
        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: (root.currentState === "idle") ? Theme.animDurationNormal : Theme.animDurationSpatial
                easing.type: Easing.BezierSpline
                easing.bezierCurve: (root.currentState === "idle") ? Theme.curveAccel : Theme.curveFastSpatial
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: (root.currentState === "idle") ? Theme.animDurationNormal : Theme.animDurationSpatial
                easing.type: Easing.BezierSpline
                easing.bezierCurve: (root.currentState === "idle") ? Theme.curveAccel : Theme.curveFastSpatial
            }
        }

        focus: true
        Keys.onEscapePressed: root.collapseToIdle()
        Keys.onPressed: event => {
            if (event.modifiers & Qt.AltModifier) {
                if (event.key === Qt.Key_1) {
                    root.selectedDashboardTab = 0;
                    event.accepted = true;
                } else if (event.key === Qt.Key_2) {
                    root.selectedDashboardTab = 1;
                    event.accepted = true;
                } else if (event.key === Qt.Key_3) {
                    root.selectedDashboardTab = 2;
                    event.accepted = true;
                } else if (event.key === Qt.Key_4) {
                    root.selectedDashboardTab = 3;
                    event.accepted = true;
                } else if (event.key === Qt.Key_5) {
                    root.selectedDashboardTab = 4;
                    event.accepted = true;
                }
            }
        }

        // ══════════════════════════════════════════════════════════
        // VIEW 1: IDLE COMPACT PILL (Active Ambient Island)
        // ══════════════════════════════════════════════════════════
        RowLayout {
            id: idleContent
            visible: root.currentState === "idle"
            anchors.centerIn: parent
            spacing: 8

            // 1. Multimedia Active State
            RowLayout {
                visible: root.isMediaPlaying && !root.isTimerUrgent
                spacing: 7

                // Album Art / Mini Icon (18x18 px, radius: 4)
                Rectangle {
                    implicitWidth: 18
                    implicitHeight: 18
                    radius: 4
                    color: Theme.surface
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: root.activePlayer?.trackArtUrl || ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        visible: status === Image.Ready && source.toString().length > 0
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !(root.activePlayer?.trackArtUrl && root.activePlayer.trackArtUrl.length > 0)
                        font.family: root.iconFont
                        font.pixelSize: 11
                        color: Theme.accent
                        text: "󰎆"
                    }
                }

                // Track title with compact width
                Item {
                    implicitWidth: Math.min(130, ambientTitle.implicitWidth)
                    implicitHeight: 16
                    clip: true

                    Text {
                        id: ambientTitle
                        text: root.activePlayer ? (root.activePlayer.trackTitle || "Música") : ""
                        color: Theme.textPrimary
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: "|"
                    color: Theme.islandSurfaceBorder
                    font.pixelSize: 11
                }
            }

            // 2. Timer Active State
            RowLayout {
                visible: root.isTimerRunning
                spacing: 6

                Text {
                    font.family: root.iconFont
                    font.pixelSize: 13
                    color: root.isTimerUrgent ? Theme.error : Theme.accent
                    text: "󰄉"
                }

                Text {
                    text: root.formatTime(root.timerSecondsLeft)
                    color: root.isTimerUrgent ? Theme.error : Theme.accent
                    font.pixelSize: 11
                    font.bold: true
                }

                Text {
                    text: "|"
                    color: Theme.islandSurfaceBorder
                    font.pixelSize: 11
                }
            }

            // 3. Time & Date string
            Text {
                text: (root.isMediaPlaying || root.isTimerRunning)
                    ? Qt.formatDateTime(root.currentTime, "hh:mm")
                    : Qt.formatDateTime(root.currentTime, "hh:mm · ddd d")
                color: Theme.textPrimary
                font.pixelSize: 12
                font.bold: true
            }

            // 4. Notification / DND status dot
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
            onClicked: {
                root.selectedDashboardTab = 0;
                root.showDashboard();
            }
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
        // VIEW 3: TRANSIENT NOTIFICATION TOAST (Rich Notifications)
        // ══════════════════════════════════════════════════════════
        RowLayout {
            id: toastLayout
            visible: root.currentState === "toast"
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            HoverHandler {
                id: toastHover
                onHoveredChanged: {
                    if (hovered) {
                        dismissTimer.stop();
                    } else {
                        dismissTimer.interval = 2400;
                        dismissTimer.restart();
                    }
                }
            }

            // Left App Icon or Thumbnail
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                color: Theme.itemSelected
                clip: true

                Image {
                    anchors.fill: parent
                    source: root.toastAppIcon || root.toastImage
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    visible: status === Image.Ready && source.toString().length > 0
                }

                Text {
                    anchors.centerIn: parent
                    visible: !(root.toastAppIcon.length > 0 || root.toastImage.length > 0)
                    font.family: root.iconFont
                    font.pixelSize: 16
                    color: Theme.accent
                    text: "󰂚"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                // Header Row (App name, time, copy button, close button)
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

                    // Copy body button
                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 10
                        color: copyToastArea.containsMouse ? Theme.itemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: 11
                            color: Theme.textSecondary
                            text: "󰅍"
                        }

                        MouseArea {
                            id: copyToastArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["wl-copy", root.toastBody || root.toastSummary]);
                            }
                        }
                    }

                    // Close button
                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 10
                        color: closeToastArea.containsMouse ? Theme.itemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: 12
                            color: Theme.textMuted
                            text: "󰅖"
                        }

                        MouseArea {
                            id: closeToastArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.collapseToIdle()
                        }
                    }
                }

                // Summary
                Text {
                    Layout.fillWidth: true
                    text: root.toastSummary
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }

                // Body
                Text {
                    visible: root.toastBody.length > 0
                    Layout.fillWidth: true
                    text: root.toastBody
                    color: Theme.textSecondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    maximumLineCount: 2
                }

                // Action Buttons Row
                RowLayout {
                    visible: root.toastActions.length > 0
                    spacing: 6

                    Repeater {
                        model: root.toastActions
                        delegate: Rectangle {
                            implicitHeight: 22
                            implicitWidth: actText.implicitWidth + 14
                            radius: 6
                            color: actMouse.containsMouse ? Theme.accent : Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            Text {
                                id: actText
                                anchors.centerIn: parent
                                text: modelData.text
                                font.pixelSize: 10
                                font.bold: true
                                color: actMouse.containsMouse ? Theme.textOnPrimary : Theme.textPrimary
                            }

                            MouseArea {
                                id: actMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.actionRef && typeof modelData.actionRef.invoke === "function") {
                                        modelData.actionRef.invoke();
                                    }
                                    root.collapseToIdle();
                                }
                            }
                        }
                    }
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
        // VIEW 4: EXPANDED DASHBOARD (Tabbed Caelestia Architecture)
        // ══════════════════════════════════════════════════════════
        ColumnLayout {
            id: dashboardContent
            visible: root.currentState === "expanded"
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Dashboard Header & Tab Navigation Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Brand / Title
                RowLayout {
                    spacing: 6
                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 16
                        color: Theme.accent
                        text: "󰮯"
                    }
                    Text {
                        text: "Twili"
                        color: Theme.textPrimary
                        font.pixelSize: 14
                        font.bold: true
                    }
                }

                Item { Layout.fillWidth: true }

                // Centered Segmented TabBar
                Rectangle {
                    id: tabBarBox
                    implicitWidth: tabRow.implicitWidth + 8
                    implicitHeight: 34
                    radius: 17
                    color: Theme.surfaceContainer
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    // Mouse wheel over tab bar navigates tabs
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        onWheel: wheel => {
                            if (wheel.angleDelta.y < 0) {
                                root.selectedDashboardTab = Math.min(4, root.selectedDashboardTab + 1);
                            } else if (wheel.angleDelta.y > 0) {
                                root.selectedDashboardTab = Math.max(0, root.selectedDashboardTab - 1);
                            }
                        }
                    }

                    // Animated Active Tab Indicator Line at Bottom
                    Rectangle {
                        id: tabIndicator
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        height: 3
                        radius: 1.5
                        color: Theme.accent

                        x: {
                            var it = tabRepeater.itemAt(root.selectedDashboardTab);
                            return it ? (it.x + 8) : 8;
                        }
                        width: {
                            var it = tabRepeater.itemAt(root.selectedDashboardTab);
                            return it ? Math.max(0, it.width - 16) : 0;
                        }

                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.animDurationNormal
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.curveDefaultSpatial
                            }
                        }
                        Behavior on width {
                            NumberAnimation {
                                duration: Theme.animDurationNormal
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.curveDefaultSpatial
                            }
                        }
                    }

                    // Tabs Row
                    RowLayout {
                        id: tabRow
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 4

                        Repeater {
                            id: tabRepeater
                            model: [
                                { id: 0, label: "Dashboard", icon: "⊞" }, // Tab 0: Dashboard (Resumen)
                                { id: 1, label: "Calendario", icon: "󰃮" },
                                { id: 2, label: "Rendimiento", icon: "󰍛" },
                                { id: 3, label: "Herramientas", icon: "󰢏" },
                                { id: 4, label: "Historial", icon: "󰂚" }
                            ]

                            delegate: Item {
                                id: tabItemDelegate
                                implicitWidth: tabItemRow.implicitWidth + 20
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.bottomMargin: 4
                                    radius: 10
                                    color: tabItemMouse.containsMouse ? Theme.itemHover : "transparent"
                                }

                                RowLayout {
                                    id: tabItemRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 13
                                        text: modelData.icon
                                        color: (root.selectedDashboardTab === modelData.id)
                                            ? Theme.accent
                                            : (tabItemMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                    }

                                    Text {
                                        text: modelData.label
                                        font.pixelSize: 12
                                        font.bold: root.selectedDashboardTab === modelData.id
                                        color: (root.selectedDashboardTab === modelData.id)
                                            ? Theme.accent
                                            : (tabItemMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                    }

                                    // Badge for Historial tab
                                    Rectangle {
                                        visible: (modelData.id === 4) && (root.notificationsHistory.length > 0)
                                        implicitWidth: Math.max(16, badgeTxt.implicitWidth + 6)
                                        implicitHeight: 16
                                        radius: 8
                                        color: (root.selectedDashboardTab === 4) ? Theme.islandSurface : Theme.accent

                                        Text {
                                            id: badgeTxt
                                            anchors.centerIn: parent
                                            text: root.notificationsHistory.length.toString()
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: (root.selectedDashboardTab === 4) ? Theme.accent : Theme.textOnPrimary
                                        }
                                    }
                                }

                                MouseArea {
                                    id: tabItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedDashboardTab = modelData.id
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Close Button
                Rectangle {
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: 15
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

            // Tab Content Container
            Item {
                id: tabContentContainer
                Layout.fillWidth: true
                Layout.fillHeight: true

                // ══════════════════════════════════════════════════════════
                // TAB 0: DASHBOARD (Caelestia Bento Grid Replica)
                // ══════════════════════════════════════════════════════════
                Item {
                    id: tab0View
                    anchors.fill: parent
                    visible: opacity > 0.001
                    opacity: (root.selectedDashboardTab === 0) ? 1.0 : 0.0
                    transform: Translate {
                        y: (root.selectedDashboardTab === 0) ? 0 : 6
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 12

                        // ── Left & Center Columns (Span Top & Bottom rows) ────────
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 10

                            // ── TOP ROW: Clima + Host / Perfil ────────────────────
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 120
                                Layout.maximumHeight: 120
                                Layout.minimumHeight: 120
                                spacing: 10

                                // 1. Tarjeta de Clima
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 14
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 6

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 10

                                            Rectangle {
                                                implicitWidth: 42
                                                implicitHeight: 42
                                                radius: 12
                                                color: Theme.itemHover
                                                border.color: Theme.islandSurfaceBorder
                                                border.width: 1

                                                Text {
                                                    anchors.centerIn: parent
                                                    font.family: root.iconFont
                                                    font.pixelSize: 22
                                                    color: Theme.accent
                                                    text: root.weatherIcon
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    text: root.weatherTemp
                                                    font.pixelSize: 22
                                                    font.bold: true
                                                    font.family: "JetBrains Mono"
                                                    color: Theme.textPrimary
                                                }

                                                Text {
                                                    text: root.weatherCond
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: Theme.accent
                                                    elide: Text.ElideRight
                                                    Layout.maximumWidth: 150
                                                }
                                            }
                                        }

                                        Item { Layout.fillHeight: true }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 11
                                                color: Theme.textMuted
                                                text: "󰍎"
                                            }

                                            Text {
                                                text: root.weatherCity + " · " + (root.weatherHumidity.length > 0 && root.weatherHumidity !== "--" ? root.weatherHumidity : "Clima")
                                                font.pixelSize: 10
                                                color: Theme.textSecondary
                                                elide: Text.ElideRight
                                            }

                                            Item { Layout.fillWidth: true }

                                            // Refresh button
                                            Rectangle {
                                                implicitWidth: 18
                                                implicitHeight: 18
                                                radius: 9
                                                color: weatherRefreshArea.containsMouse ? Theme.itemHover : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    font.family: root.iconFont
                                                    font.pixelSize: 10
                                                    color: Theme.textMuted
                                                    text: "󰑐"
                                                }

                                                MouseArea {
                                                    id: weatherRefreshArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        weatherProc.running = false;
                                                        weatherProc.running = true;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 2. Tarjeta Host / Perfil
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 14
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 6

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 10

                                            // Avatar
                                            Rectangle {
                                                implicitWidth: 42
                                                implicitHeight: 42
                                                radius: 21
                                                color: Theme.itemHover
                                                border.color: Theme.accent
                                                border.width: 1.5
                                                clip: true

                                                Image {
                                                    id: userAvatarImg
                                                    anchors.fill: parent
                                                    source: root.userAvatarPath
                                                    fillMode: Image.PreserveAspectCrop
                                                    visible: status === Image.Ready && source.toString().length > 0
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    font.family: root.iconFont
                                                    font.pixelSize: 22
                                                    color: Theme.accent
                                                    text: "󰮯"
                                                    visible: !userAvatarImg.visible
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    text: Quickshell.env("USER") || "Usuario"
                                                    font.pixelSize: 14
                                                    font.bold: true
                                                    color: Theme.textPrimary
                                                    elide: Text.ElideRight
                                                }

                                                RowLayout {
                                                    spacing: 4
                                                    Text {
                                                        font.family: root.iconFont
                                                        font.pixelSize: 11
                                                        color: Theme.accent
                                                        text: "󰣇"
                                                    }
                                                    Text {
                                                        text: "Arch Linux"
                                                        font.pixelSize: 11
                                                        color: Theme.textSecondary
                                                    }
                                                }
                                            }
                                        }

                                        Item { Layout.fillHeight: true }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 11
                                                color: Theme.textMuted
                                                text: "󰖲"
                                            }

                                            Text {
                                                text: "Hyprland"
                                                font.pixelSize: 10
                                                color: Theme.textSecondary
                                            }

                                            Text {
                                                text: "·"
                                                color: Theme.islandSurfaceBorder
                                                font.pixelSize: 10
                                            }

                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 11
                                                color: Theme.accent
                                                text: "󰥔"
                                            }

                                            Text {
                                                text: root.hostUptime
                                                font.pixelSize: 10
                                                color: Theme.textSecondary
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }
                                }
                            }

                            // ── BOTTOM ROW: Reloj Vertical + Calendario + Gauges ──
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredHeight: 280
                                Layout.minimumHeight: 275
                                Layout.maximumHeight: 282
                                spacing: 10

                                // 1. Reloj Vertical
                                Rectangle {
                                    Layout.preferredWidth: 95
                                    Layout.fillHeight: true
                                    radius: 14
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 4

                                        Item { Layout.fillHeight: true }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: Qt.formatDateTime(root.currentTime, "hh")
                                            font.pixelSize: 36
                                            font.bold: true
                                            font.family: "JetBrains Mono"
                                            color: Theme.textPrimary
                                        }

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            implicitWidth: 22
                                            implicitHeight: 2
                                            radius: 1
                                            color: Theme.accent
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: Qt.formatDateTime(root.currentTime, "mm")
                                            font.pixelSize: 36
                                            font.bold: true
                                            font.family: "JetBrains Mono"
                                            color: Theme.accent
                                        }

                                        Item { Layout.fillHeight: true }

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            implicitHeight: 22
                                            implicitWidth: dateTxt.implicitWidth + 14
                                            radius: 11
                                            color: Theme.itemHover
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            Text {
                                                id: dateTxt
                                                anchors.centerIn: parent
                                                text: Qt.formatDateTime(root.currentTime, "ddd, d")
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.textSecondary
                                            }
                                        }
                                    }
                                }

                                // 2. Calendario Mensual
                                Rectangle {
                                    id: bentoCalendarCard
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 14
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    property int calYear: root.currentTime.getFullYear()
                                    property int calMonth: root.currentTime.getMonth()

                                    readonly property var monthNames: [
                                        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
                                        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
                                    ]

                                    readonly property var calDaysModel: {
                                        var yr = bentoCalendarCard.calYear;
                                        var mo = bentoCalendarCard.calMonth;
                                        var firstDay = new Date(yr, mo, 1).getDay(); // 0: Sun
                                        var daysInMonth = new Date(yr, mo + 1, 0).getDate();
                                        var daysInPrevMonth = new Date(yr, mo, 0).getDate();

                                        var list = [];
                                        for (var i = firstDay - 1; i >= 0; i--) {
                                            list.push({ day: daysInPrevMonth - i, currentMonth: false, isToday: false });
                                        }
                                        var today = new Date();
                                        var isCurrentYearMonth = (today.getFullYear() === yr && today.getMonth() === mo);
                                        for (var d = 1; d <= daysInMonth; d++) {
                                            var isToday = isCurrentYearMonth && (d === today.getDate());
                                            list.push({ day: d, currentMonth: true, isToday: isToday });
                                        }
                                        var rem = 42 - list.length;
                                        for (var n = 1; n <= rem; n++) {
                                            list.push({ day: n, currentMonth: false, isToday: false });
                                        }
                                        return list;
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 6

                                        // Month Header & Navigation
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4

                                            Text {
                                                text: bentoCalendarCard.monthNames[bentoCalendarCard.calMonth] + " " + bentoCalendarCard.calYear
                                                font.pixelSize: 12
                                                font.bold: true
                                                color: Theme.textPrimary
                                            }

                                            Item { Layout.fillWidth: true }

                                            Rectangle {
                                                implicitWidth: 20
                                                implicitHeight: 20
                                                radius: 10
                                                color: prevMonthArea.containsMouse ? Theme.itemHover : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    font.family: root.iconFont
                                                    font.pixelSize: 11
                                                    color: Theme.textSecondary
                                                    text: "󰅁"
                                                }

                                                MouseArea {
                                                    id: prevMonthArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (bentoCalendarCard.calMonth === 0) {
                                                            bentoCalendarCard.calMonth = 11;
                                                            bentoCalendarCard.calYear--;
                                                        } else {
                                                            bentoCalendarCard.calMonth--;
                                                        }
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                implicitWidth: 20
                                                implicitHeight: 20
                                                radius: 10
                                                color: nextMonthArea.containsMouse ? Theme.itemHover : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    font.family: root.iconFont
                                                    font.pixelSize: 11
                                                    color: Theme.textSecondary
                                                    text: "󰅂"
                                                }

                                                MouseArea {
                                                    id: nextMonthArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (bentoCalendarCard.calMonth === 11) {
                                                            bentoCalendarCard.calMonth = 0;
                                                            bentoCalendarCard.calYear++;
                                                        } else {
                                                            bentoCalendarCard.calMonth++;
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Weekdays Row (Sun Mon Tue Wed Thu Fri Sat)
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            Repeater {
                                                model: ["D", "L", "M", "M", "J", "V", "S"]
                                                delegate: Item {
                                                    Layout.fillWidth: true
                                                    implicitHeight: 16

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                        color: index === 0 ? Theme.accent : Theme.textMuted
                                                    }
                                                }
                                            }
                                        }

                                        // Days Grid (6 rows x 7 cols)
                                        GridLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            columns: 7
                                            columnSpacing: 0
                                            rowSpacing: 2

                                            Repeater {
                                                model: bentoCalendarCard.calDaysModel

                                                delegate: Item {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true

                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        implicitWidth: 20
                                                        implicitHeight: 20
                                                        radius: 10
                                                        color: modelData.isToday ? Theme.accent : (dayHover.containsMouse ? Theme.itemHover : "transparent")

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: modelData.day
                                                            font.pixelSize: 9
                                                            font.bold: modelData.isToday
                                                            color: modelData.isToday
                                                                ? Theme.textOnPrimary
                                                                : (modelData.currentMonth ? Theme.textPrimary : Theme.textMuted)
                                                            opacity: modelData.isToday ? 1.0 : (modelData.currentMonth ? 1.0 : 0.35)
                                                        }

                                                        HoverHandler {
                                                            id: dayHover
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 3. Barras de Gauges Verticales
                                Rectangle {
                                    Layout.preferredWidth: 88
                                    Layout.fillHeight: true
                                    radius: 14
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 6

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "Métricas"
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: Theme.textMuted
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 6

                                            // Gauge 1: CPU
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                spacing: 4

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: root.hwCpuUsage + "%"
                                                    font.pixelSize: 8
                                                    font.family: "JetBrains Mono"
                                                    color: root.hwCpuUsage > 80 ? Theme.error : Theme.textSecondary
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: 6
                                                    color: Theme.itemHover
                                                    border.color: Theme.islandSurfaceBorder
                                                    border.width: 1
                                                    clip: true

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: Math.max(4, parent.height * Math.min(1.0, root.hwCpuUsage / 100))
                                                        radius: 6
                                                        color: root.hwCpuUsage > 80 ? Theme.error : Theme.accent

                                                        Behavior on height {
                                                            NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    font.family: root.iconFont
                                                    font.pixelSize: 11
                                                    color: Theme.accent
                                                    text: "󰍛"
                                                }
                                            }

                                            // Gauge 2: RAM
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                spacing: 4

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: Math.round(root.hwMemPct * 100) + "%"
                                                    font.pixelSize: 8
                                                    font.family: "JetBrains Mono"
                                                    color: Theme.textSecondary
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: 6
                                                    color: Theme.itemHover
                                                    border.color: Theme.islandSurfaceBorder
                                                    border.width: 1
                                                    clip: true

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: Math.max(4, parent.height * Math.min(1.0, root.hwMemPct))
                                                        radius: 6
                                                        color: Theme.accent

                                                        Behavior on height {
                                                            NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    font.family: root.iconFont
                                                    font.pixelSize: 11
                                                    color: Theme.accent
                                                    text: "󰘚"
                                                }
                                            }

                                            // Gauge 3: Battery or Volume
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                spacing: 4

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: root.batteryPercent + "%"
                                                    font.pixelSize: 8
                                                    font.family: "JetBrains Mono"
                                                    color: Theme.textSecondary
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: 6
                                                    color: Theme.itemHover
                                                    border.color: Theme.islandSurfaceBorder
                                                    border.width: 1
                                                    clip: true

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: Math.max(4, parent.height * Math.min(1.0, root.batteryPercent / 100))
                                                        radius: 6
                                                        color: root.isCharging ? Theme.accent : (root.batteryPercent <= 20 ? Theme.error : Theme.accent)

                                                        Behavior on height {
                                                            NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    font.family: root.iconFont
                                                    font.pixelSize: 11
                                                    color: Theme.accent
                                                    text: root.getBatteryIcon(root.batteryPercent, root.isCharging)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── RIGHT COLUMN: Vinyl Player + Radial Progress + Bongo Cat ──
                        Rectangle {
                            Layout.preferredWidth: 265
                            Layout.fillHeight: true
                            radius: 14
                            color: Theme.surfaceContainer
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                // 1. Vinyl Record with Radial Progress
                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    implicitWidth: 140
                                    implicitHeight: 140

                                    // Radial progress canvas
                                    Canvas {
                                        id: radialProgressCanvas
                                        anchors.fill: parent
                                        antialiasing: true

                                        property real progress: (root.trackLength > 0) ? Math.max(0.0, Math.min(1.0, root.trackPosition / root.trackLength)) : 0.0
                                        property color trackColor: Theme.islandSurfaceBorder
                                        property color progressColor: Theme.accent

                                        onProgressChanged: requestPaint()
                                        onTrackColorChanged: requestPaint()
                                        onProgressColorChanged: requestPaint()

                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.reset();
                                            var centerX = width / 2;
                                            var centerY = height / 2;
                                            var radius = width / 2 - 4;
                                            var startAngle = -Math.PI / 2;
                                            var endAngle = startAngle + (2 * Math.PI * progress);

                                            // Track ring
                                            ctx.beginPath();
                                            ctx.arc(centerX, centerY, radius, 0, 2 * Math.PI, false);
                                            ctx.lineWidth = 4;
                                            ctx.strokeStyle = trackColor;
                                            ctx.stroke();

                                            // Progress arc
                                            if (progress > 0) {
                                                ctx.beginPath();
                                                ctx.arc(centerX, centerY, radius, startAngle, endAngle, false);
                                                ctx.lineWidth = 4;
                                                ctx.strokeStyle = progressColor;
                                                ctx.lineCap = "round";
                                                ctx.stroke();
                                            }
                                        }
                                    }

                                    // Vinyl disk container (rotates when playing)
                                    Rectangle {
                                        id: vinylDisk
                                        anchors.centerIn: parent
                                        implicitWidth: 124
                                        implicitHeight: 124
                                        radius: 62
                                        color: "#121216"
                                        border.color: "#24242c"
                                        border.width: 1.5

                                        RotationAnimation on rotation {
                                            from: 0
                                            to: 360
                                            duration: 8000
                                            loops: Animation.Infinite
                                            running: root.isMediaPlaying
                                        }

                                        // Concentric vinyl grooves
                                        Rectangle {
                                            anchors.centerIn: parent
                                            implicitWidth: 104
                                            implicitHeight: 104
                                            radius: 52
                                            color: "transparent"
                                            border.color: Qt.rgba(1, 1, 1, 0.05)
                                            border.width: 1
                                        }
                                        Rectangle {
                                            anchors.centerIn: parent
                                            implicitWidth: 84
                                            implicitHeight: 84
                                            radius: 42
                                            color: "transparent"
                                            border.color: Qt.rgba(1, 1, 1, 0.05)
                                            border.width: 1
                                        }

                                        // Album Art Center Label
                                        Rectangle {
                                            anchors.centerIn: parent
                                            implicitWidth: 54
                                            implicitHeight: 54
                                            radius: 27
                                            color: Theme.surface
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: (root.activePlayer && root.activePlayer.trackArtUrl) ? root.activePlayer.trackArtUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                smooth: true
                                                asynchronous: true
                                                visible: status === Image.Ready && source.toString().length > 0
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: !(root.activePlayer && root.activePlayer.trackArtUrl && root.activePlayer.trackArtUrl.length > 0)
                                                font.family: root.iconFont
                                                font.pixelSize: 18
                                                color: root.isMediaPlaying ? Theme.accent : Theme.textMuted
                                                text: "󰎆"
                                            }
                                        }

                                        // Center Spindle Hole
                                        Rectangle {
                                            anchors.centerIn: parent
                                            implicitWidth: 8
                                            implicitHeight: 8
                                            radius: 4
                                            color: Theme.surfaceContainer
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1
                                        }
                                    }
                                }

                                // 2. Metadata Column (Title, Artist, Album)
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.activePlayer ? (root.activePlayer.trackTitle || "Sin reproducción") : "Sin reproductor"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.textPrimary
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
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
                                        font.pixelSize: 10
                                        color: Theme.accent
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                    }

                                    // Time Row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Text {
                                            text: root.formatTime(root.trackPosition)
                                            font.pixelSize: 9
                                            font.family: "JetBrains Mono"
                                            color: Theme.textMuted
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: root.formatTime(root.trackLength)
                                            font.pixelSize: 9
                                            font.family: "JetBrains Mono"
                                            color: Theme.textMuted
                                        }
                                    }
                                }

                                // 3. Controls Row (⏮ ⏯ ⏭)
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 12

                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 28
                                        radius: 14
                                        color: bentoPrevMouse.containsMouse ? Theme.itemHover : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: root.iconFont
                                            font.pixelSize: 13
                                            color: Theme.textPrimary
                                            text: "󰒮"
                                        }

                                        MouseArea {
                                            id: bentoPrevMouse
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
                                            font.pixelSize: 15
                                            color: Theme.textOnPrimary
                                            text: root.isMediaPlaying ? "󰏤" : "󰐊"
                                        }

                                        MouseArea {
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
                                        color: bentoNextMouse.containsMouse ? Theme.itemHover : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: root.iconFont
                                            font.pixelSize: 13
                                            color: Theme.textPrimary
                                            text: "󰒭"
                                        }

                                        MouseArea {
                                            id: bentoNextMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (root.activePlayer) root.activePlayer.next()
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                // 4. Widget Decorativo Reactivo al pie (Bongo Cat)
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 68
                                    radius: 10
                                    color: Theme.itemHover
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1
                                    clip: true

                                    Item {
                                        anchors.centerIn: parent
                                        implicitWidth: 120
                                        implicitHeight: 52

                                        // Cat Face & Ears
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 4
                                            text: root.isMediaPlaying ? "(=^･ω･^=)" : "(=^-ω-^=)"
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: root.isMediaPlaying ? Theme.accent : Theme.textSecondary
                                        }

                                        // Bongos Base
                                        RowLayout {
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 6
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            spacing: 16

                                            Rectangle {
                                                implicitWidth: 28
                                                implicitHeight: 14
                                                radius: 7
                                                color: Theme.surfaceContainer
                                                border.color: Theme.islandSurfaceBorder
                                                border.width: 1
                                            }

                                            Rectangle {
                                                implicitWidth: 28
                                                implicitHeight: 14
                                                radius: 7
                                                color: Theme.surfaceContainer
                                                border.color: Theme.islandSurfaceBorder
                                                border.width: 1
                                            }
                                        }

                                        // Left Paw
                                        Rectangle {
                                            id: leftPaw
                                            x: 32
                                            y: 22
                                            width: 12
                                            height: 10
                                            radius: 5
                                            color: Theme.textPrimary
                                        }

                                        // Right Paw
                                        Rectangle {
                                            id: rightPaw
                                            x: 76
                                            y: 22
                                            width: 12
                                            height: 10
                                            radius: 5
                                            color: Theme.textPrimary
                                        }

                                        // Paw Tapping Animation when music plays
                                        SequentialAnimation {
                                            running: root.isMediaPlaying
                                            loops: Animation.Infinite

                                            ParallelAnimation {
                                                NumberAnimation { target: leftPaw; property: "y"; to: 28; duration: 120; easing.type: Easing.OutQuad }
                                                NumberAnimation { target: rightPaw; property: "y"; to: 20; duration: 120; easing.type: Easing.OutQuad }
                                            }
                                            ParallelAnimation {
                                                NumberAnimation { target: leftPaw; property: "y"; to: 20; duration: 120; easing.type: Easing.OutQuad }
                                                NumberAnimation { target: rightPaw; property: "y"; to: 28; duration: 120; easing.type: Easing.OutQuad }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════════
                // TAB 1: CALENDARIO (Interactive Month View & Local Reminders)
                // ══════════════════════════════════════════════════════════
                Item {
                    id: tab1View
                    anchors.fill: parent
                    visible: opacity > 0.001
                    opacity: (root.selectedDashboardTab === 1) ? 1.0 : 0.0
                    transform: Translate {
                        y: (root.selectedDashboardTab === 1) ? 0 : 6
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 14

                        // ── Left Column: Interactive Month Calendar ────────────
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 350
                            radius: 12
                            color: Theme.islandSurface
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            ColumnLayout {
                                id: calColLayout
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                property date viewDate: root.currentTime

                                // Interactive Month Header
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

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
                                            z: 10
                                            onClicked: {
                                                var d = new Date(calColLayout.viewDate);
                                                d.setMonth(d.getMonth() - 1);
                                                calColLayout.viewDate = d;
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: Qt.formatDateTime(calColLayout.viewDate, "MMMM yyyy").toUpperCase()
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
                                            z: 10
                                            onClicked: {
                                                var d = new Date(calColLayout.viewDate);
                                                d.setMonth(d.getMonth() + 1);
                                                calColLayout.viewDate = d;
                                            }
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: 42
                                        implicitHeight: 26
                                        radius: 8
                                        color: calTodayArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Hoy"
                                            color: Theme.accent
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: calTodayArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            z: 10
                                            onClicked: {
                                                calColLayout.viewDate = new Date();
                                                root.calendarSelectedDate = new Date();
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
                                            color: Theme.textSecondary
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }

                                // Calendar Month Days Grid (5 weeks view)
                                GridLayout {
                                    id: calGrid
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    columns: 7
                                    rowSpacing: 4
                                    columnSpacing: 2

                                    Repeater {
                                        model: 35
                                        delegate: Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 8

                                            readonly property int dayNumber: {
                                                var view = calColLayout.viewDate;
                                                var firstDay = new Date(view.getFullYear(), view.getMonth(), 1).getDay();
                                                var shift = (firstDay === 0) ? 6 : (firstDay - 1);
                                                var d = index - shift + 1;
                                                var daysInMonth = new Date(view.getFullYear(), view.getMonth() + 1, 0).getDate();
                                                return (d > 0 && d <= daysInMonth) ? d : 0;
                                            }

                                            readonly property bool isToday: {
                                                if (dayNumber <= 0) return false;
                                                var now = root.currentTime;
                                                var view = calColLayout.viewDate;
                                                return (dayNumber === now.getDate()) && (view.getMonth() === now.getMonth()) && (view.getFullYear() === now.getFullYear());
                                            }

                                            readonly property bool isSelected: {
                                                if (dayNumber <= 0) return false;
                                                var sel = root.calendarSelectedDate;
                                                var view = calColLayout.viewDate;
                                                return (dayNumber === sel.getDate()) && (view.getMonth() === sel.getMonth()) && (view.getFullYear() === sel.getFullYear());
                                            }

                                            readonly property bool hasEvents: {
                                                if (dayNumber <= 0) return false;
                                                var view = calColLayout.viewDate;
                                                var y = view.getFullYear();
                                                var m = ("0" + (view.getMonth() + 1)).slice(-2);
                                                var d = ("0" + dayNumber).slice(-2);
                                                var dateKey = y + "-" + m + "-" + d;
                                                for (var i = 0; i < root.calendarEvents.length; i++) {
                                                    if (root.calendarEvents[i] && root.calendarEvents[i].date === dateKey) return true;
                                                }
                                                return false;
                                            }

                                            color: isSelected ? Theme.itemSelected : (isToday ? Theme.accent : (dayCellMouse.containsMouse ? Theme.itemHover : "transparent"))
                                            border.color: isSelected ? Theme.accent : "transparent"
                                            border.width: 1

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 1

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    visible: parent.parent.dayNumber > 0
                                                    text: parent.parent.dayNumber.toString()
                                                    color: parent.parent.isToday ? Theme.textOnPrimary : (parent.parent.isSelected ? Theme.accent : Theme.textPrimary)
                                                    font.pixelSize: 12
                                                    font.bold: parent.parent.isToday || parent.parent.isSelected
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    visible: parent.parent.hasEvents
                                                    text: "●"
                                                    color: parent.parent.isToday ? Theme.textOnPrimary : Theme.accent
                                                    font.pixelSize: 6
                                                }
                                            }

                                            MouseArea {
                                                id: dayCellMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: parent.dayNumber > 0
                                                cursorShape: Qt.PointingHandCursor
                                                z: 10
                                                onClicked: {
                                                    var view = calColLayout.viewDate;
                                                    root.calendarSelectedDate = new Date(view.getFullYear(), view.getMonth(), parent.dayNumber);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Right Column: Reminders & Quick Event Creation ─────
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 360
                            radius: 12
                            color: Theme.islandSurface
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                // Header
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 16
                                        color: Theme.accent
                                        text: "󰃮"
                                    }

                                    Text {
                                        text: "Eventos: " + Qt.formatDateTime(root.calendarSelectedDate, "d 'de' MMMM")
                                        color: Theme.textPrimary
                                        font.pixelSize: 13
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                // Quick Reminder Input Row
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 38
                                    radius: 10
                                    color: Theme.itemHover
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        spacing: 6

                                        TextInput {
                                            id: newRemTitleInput
                                            Layout.fillWidth: true
                                            Layout.leftMargin: 6
                                            color: Theme.textPrimary
                                            font.pixelSize: 12
                                            selectByMouse: true

                                            Text {
                                                anchors.fill: parent
                                                visible: !newRemTitleInput.text && !newRemTitleInput.activeFocus
                                                text: "Nuevo recordatorio..."
                                                color: Theme.textSecondary
                                                font.pixelSize: 12
                                                verticalAlignment: Text.AlignVCenter
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 54
                                            implicitHeight: 28
                                            radius: 6
                                            color: Theme.islandSurface
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            TextInput {
                                                id: newRemTimeInput
                                                anchors.centerIn: parent
                                                color: Theme.textPrimary
                                                font.pixelSize: 11
                                                font.family: "JetBrains Mono"
                                                text: "12:00"
                                                selectByMouse: true
                                            }
                                        }

                                        // Add Button
                                        Rectangle {
                                            implicitWidth: 32
                                            implicitHeight: 28
                                            radius: 6
                                            color: addRemMouse.containsMouse ? Theme.itemSelected : Theme.accent

                                            Text {
                                                anchors.centerIn: parent
                                                font.family: root.iconFont
                                                font.pixelSize: 13
                                                color: Theme.textOnPrimary
                                                text: "󰐕"
                                            }

                                            MouseArea {
                                                id: addRemMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                z: 10
                                                onClicked: {
                                                    var sel = root.calendarSelectedDate;
                                                    var y = sel.getFullYear();
                                                    var m = ("0" + (sel.getMonth() + 1)).slice(-2);
                                                    var d = ("0" + sel.getDate()).slice(-2);
                                                    var dateKey = y + "-" + m + "-" + d;
                                                    root.addCalendarEvent(newRemTitleInput.text, newRemTimeInput.text, dateKey);
                                                    newRemTitleInput.text = "";
                                                }
                                            }
                                        }
                                    }
                                }

                                // Events List for the Selected Day
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true

                                    readonly property var dayEvents: {
                                        var sel = root.calendarSelectedDate;
                                        var y = sel.getFullYear();
                                        var m = ("0" + (sel.getMonth() + 1)).slice(-2);
                                        var d = ("0" + sel.getDate()).slice(-2);
                                        var dateKey = y + "-" + m + "-" + d;
                                        var list = [];
                                        for (var i = 0; i < root.calendarEvents.length; i++) {
                                            var ev = root.calendarEvents[i];
                                            if (ev && ev.date === dateKey) list.push(ev);
                                        }
                                        return list;
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: parent.dayEvents.length === 0
                                        text: "Sin eventos para este día.\nUsa el campo arriba para agendar uno."
                                        color: Theme.textSecondary
                                        font.pixelSize: 12
                                        horizontalAlignment: Text.AlignHCenter
                                    }

                                    ListView {
                                        id: eventList
                                        anchors.fill: parent
                                        spacing: 6
                                        clip: true
                                        model: parent.dayEvents

                                        delegate: Rectangle {
                                            width: eventList.width
                                            implicitHeight: 38
                                            radius: 10
                                            color: evMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                spacing: 8

                                                Rectangle {
                                                    implicitWidth: 46
                                                    implicitHeight: 22
                                                    radius: 6
                                                    color: Theme.itemSelected

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData.time || "12:00"
                                                        color: Theme.accent
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                        font.family: "JetBrains Mono"
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.title || ""
                                                    color: Theme.textPrimary
                                                    font.pixelSize: 12
                                                    elide: Text.ElideRight
                                                }

                                                Rectangle {
                                                    implicitWidth: 22
                                                    implicitHeight: 22
                                                    radius: 11
                                                    color: delEvMouse.containsMouse ? Theme.error : "transparent"

                                                    Text {
                                                        anchors.centerIn: parent
                                                        font.family: root.iconFont
                                                        font.pixelSize: 11
                                                        color: delEvMouse.containsMouse ? Theme.textOnPrimary : Theme.textSecondary
                                                        text: "󰅖"
                                                    }

                                                    MouseArea {
                                                        id: delEvMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        z: 10
                                                        onClicked: root.removeCalendarEvent(modelData.id)
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: evMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════════
                // TAB 2: RENDIMIENTO (Hardware Monitor & Power Profiles)
                // ══════════════════════════════════════════════════════════
                Item {
                    id: tab2View
                    anchors.fill: parent
                    visible: opacity > 0.001
                    opacity: (root.selectedDashboardTab === 2) ? 1.0 : 0.0
                    transform: Translate {
                        y: (root.selectedDashboardTab === 2) ? 0 : 6
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 14

                        // ── Left Column (350px): CPU, RAM & Swap, Storage ──────
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 350
                            radius: 14
                            color: Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.04) : Qt.rgba(0.0, 0.0, 0.0, 0.03)
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                // 1. CPU & Power Profiles Card
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: cpuCol.implicitHeight + 16
                                    radius: 12
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        id: cpuCol
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        // Header
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 16
                                                color: Theme.accent
                                                text: "󰍛"
                                            }
                                            Text {
                                                text: "CPU"
                                                color: Theme.textPrimary
                                                font.pixelSize: 13
                                                font.bold: true
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: root.hwCpuUsage + "%"
                                                color: Theme.accent
                                                font.pixelSize: 14
                                                font.bold: true
                                            }
                                            Text {
                                                text: "· " + root.hwCpuFreq + " · " + root.hwCpuTemp + "°C"
                                                color: Theme.textMuted
                                                font.pixelSize: 11
                                            }
                                        }

                                        // CPU Progress Bar
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 6
                                            radius: 3
                                            color: Theme.islandSurfaceBorder
                                            clip: true

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: parent.width * Math.max(0.0, Math.min(1.0, root.hwCpuUsage / 100.0))
                                                radius: 3
                                                color: Theme.accent

                                                Behavior on width {
                                                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                                }
                                            }
                                        }

                                        // Power Profiles Row
                                        RowLayout {
                                            visible: root.hasPowerProfiles
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                text: "Perfil:"
                                                color: Theme.textSecondary
                                                font.pixelSize: 10
                                                font.bold: true
                                            }

                                            Item { Layout.fillWidth: true }

                                            Repeater {
                                                model: [
                                                    { id: "power-saver", label: "Ahorro", icon: "󰌪" },
                                                    { id: "balanced", label: "Equilibrado", icon: "󰗑" },
                                                    { id: "performance", label: "Rendimiento", icon: "󰓅" }
                                                ]
                                                delegate: Rectangle {
                                                    implicitHeight: 24
                                                    implicitWidth: profRow.implicitWidth + 14
                                                    radius: 12
                                                    color: (root.hwProfile === modelData.id) ? Theme.accent : (pArea.containsMouse ? Theme.itemHover : Theme.surface)
                                                    border.color: Theme.islandSurfaceBorder
                                                    border.width: 1

                                                    RowLayout {
                                                        id: profRow
                                                        anchors.centerIn: parent
                                                        spacing: 4
                                                        Text {
                                                            font.family: root.iconFont
                                                            font.pixelSize: 11
                                                            text: modelData.icon
                                                            color: (root.hwProfile === modelData.id) ? Theme.textOnPrimary : Theme.textPrimary
                                                        }
                                                        Text {
                                                            text: modelData.label
                                                            font.pixelSize: 10
                                                            font.bold: root.hwProfile === modelData.id
                                                            color: (root.hwProfile === modelData.id) ? Theme.textOnPrimary : Theme.textPrimary
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: pArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.setPowerProfile(modelData.id)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 2. RAM & Swap Card
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: memCol.implicitHeight + 16
                                    radius: 12
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        id: memCol
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        // RAM Row
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 14
                                                color: Theme.accent
                                                text: "󰘚"
                                            }
                                            Text {
                                                text: "RAM"
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: root.formatBytes(root.hwMemUsed) + " / " + root.formatBytes(root.hwMemTotal) + " (" + Math.round(root.hwMemPct * 100) + "%)"
                                                color: Theme.textSecondary
                                                font.pixelSize: 11
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 6
                                            radius: 3
                                            color: Theme.islandSurfaceBorder
                                            clip: true

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: parent.width * Math.max(0.0, Math.min(1.0, root.hwMemPct))
                                                radius: 3
                                                color: Theme.accent

                                                Behavior on width {
                                                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                                }
                                            }
                                        }

                                        // Swap Row
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 14
                                                color: Theme.textMuted
                                                text: "󰓡"
                                            }
                                            Text {
                                                text: "Swap"
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: root.formatBytes(root.hwSwapUsed) + " / " + root.formatBytes(root.hwSwapTotal) + " (" + Math.round(root.hwSwapPct * 100) + "%)"
                                                color: Theme.textSecondary
                                                font.pixelSize: 11
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 6
                                            radius: 3
                                            color: Theme.islandSurfaceBorder
                                            clip: true

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: parent.width * Math.max(0.0, Math.min(1.0, root.hwSwapPct))
                                                radius: 3
                                                color: Theme.textMuted

                                                Behavior on width {
                                                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 3. Storage (Disks) Card
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 14
                                                color: Theme.accent
                                                text: "󰋊"
                                            }
                                            Text {
                                                text: "Almacenamiento"
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                        }

                                        Repeater {
                                            model: root.hwDisks
                                            delegate: ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 4

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Text {
                                                        text: modelData.mount
                                                        color: Theme.textPrimary
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                    Text {
                                                        text: root.formatBytes(modelData.used) + " / " + root.formatBytes(modelData.total) + " (" + modelData.pct + ")"
                                                        color: Theme.textSecondary
                                                        font.pixelSize: 10
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    implicitHeight: 5
                                                    radius: 2
                                                    color: Theme.islandSurfaceBorder
                                                    clip: true

                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.top: parent.top
                                                        anchors.bottom: parent.bottom
                                                        width: (modelData.total > 0) ? parent.width * Math.max(0.0, Math.min(1.0, modelData.used / modelData.total)) : 0
                                                        radius: 2
                                                        color: Theme.accent
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Right Column (360px): Network & Top Processes ──────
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

                                // 4. Real-time Network Traffic
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: netCol.implicitHeight + 16
                                    radius: 12
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        id: netCol
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 14
                                                color: Theme.accent
                                                text: "󰖩"
                                            }
                                            Text {
                                                text: "Tráfico de Red"
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "En tiempo real"
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 10

                                            // Download
                                            Rectangle {
                                                Layout.fillWidth: true
                                                implicitHeight: 44
                                                radius: 8
                                                color: Theme.surface
                                                border.color: Theme.islandSurfaceBorder
                                                border.width: 1

                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 8
                                                    Text {
                                                        font.family: root.iconFont
                                                        font.pixelSize: 16
                                                        color: Theme.accent
                                                        text: "󰇚"
                                                    }
                                                    ColumnLayout {
                                                        spacing: 1
                                                        Text {
                                                            text: root.formatRate(root.hwRxRate)
                                                            color: Theme.accent
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                        }
                                                        Text {
                                                            text: "Descarga"
                                                            color: Theme.textMuted
                                                            font.pixelSize: 9
                                                        }
                                                    }
                                                }
                                            }

                                            // Upload
                                            Rectangle {
                                                Layout.fillWidth: true
                                                implicitHeight: 44
                                                radius: 8
                                                color: Theme.surface
                                                border.color: Theme.islandSurfaceBorder
                                                border.width: 1

                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 8
                                                    Text {
                                                        font.family: root.iconFont
                                                        font.pixelSize: 16
                                                        color: Theme.textPrimary
                                                        text: "󰕒"
                                                    }
                                                    ColumnLayout {
                                                        spacing: 1
                                                        Text {
                                                            text: root.formatRate(root.hwTxRate)
                                                            color: Theme.textPrimary
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                        }
                                                        Text {
                                                            text: "Subida"
                                                            color: Theme.textMuted
                                                            font.pixelSize: 9
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 5. Top 4 Processes
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 6

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                font.family: root.iconFont
                                                font.pixelSize: 14
                                                color: Theme.accent
                                                text: "󰡊"
                                            }
                                            Text {
                                                text: "Top Procesos"
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "Mayor consumo"
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                            }
                                        }

                                        // Table Header
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                text: "PROCESO"
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                                font.bold: true
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                text: "%CPU"
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                                font.bold: true
                                                Layout.preferredWidth: 44
                                                horizontalAlignment: Text.AlignRight
                                            }
                                            Text {
                                                text: "%MEM"
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                                font.bold: true
                                                Layout.preferredWidth: 44
                                                horizontalAlignment: Text.AlignRight
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 1
                                            color: Theme.islandSurfaceBorder
                                        }

                                        // Processes List
                                        Repeater {
                                            model: root.hwProcs
                                            delegate: Rectangle {
                                                Layout.fillWidth: true
                                                implicitHeight: 28
                                                radius: 6
                                                color: procHoverArea.containsMouse ? Theme.itemHover : "transparent"

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 4
                                                    anchors.rightMargin: 4
                                                    spacing: 6

                                                    Text {
                                                        text: modelData.name
                                                        color: Theme.textPrimary
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        text: modelData.cpu + "%"
                                                        color: Theme.accent
                                                        font.pixelSize: 11
                                                        font.family: "JetBrains Mono"
                                                        Layout.preferredWidth: 44
                                                        horizontalAlignment: Text.AlignRight
                                                    }
                                                    Text {
                                                        text: modelData.mem + "%"
                                                        color: Theme.textSecondary
                                                        font.pixelSize: 11
                                                        font.family: "JetBrains Mono"
                                                        Layout.preferredWidth: 44
                                                        horizontalAlignment: Text.AlignRight
                                                    }
                                                }

                                                MouseArea {
                                                    id: procHoverArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                }
                                            }
                                        }

                                        Text {
                                            visible: root.hwProcs.length === 0
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "Cargando métricas..."
                                            color: Theme.textMuted
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════════
                // TAB 3: HERRAMIENTAS (Screenshots, Color Picker, Night Light, Clipboard Manager)
                // ══════════════════════════════════════════════════════════
                Item {
                    id: tab3View
                    anchors.fill: parent
                    visible: opacity > 0.001
                    opacity: (root.selectedDashboardTab === 3) ? 1.0 : 0.0
                    transform: Translate {
                        y: (root.selectedDashboardTab === 3) ? 0 : 6
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 14

                        // ── Left Column (320px): Action Tools ─────────────
                        ColumnLayout {
                            Layout.preferredWidth: 320
                            Layout.fillHeight: true
                            spacing: 12

                            // Tool 1: Screenshots Card
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 112
                                radius: 10
                                color: Theme.islandSurface
                                border.color: Theme.islandSurfaceBorder
                                border.width: 1

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    RowLayout {
                                        spacing: 8
                                        Text {
                                            font.family: root.iconFont
                                            font.pixelSize: 15
                                            color: Theme.accent
                                            text: "󰄀"
                                        }
                                        Text {
                                            text: "Captura de Pantalla"
                                            color: Theme.textPrimary
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                    }

                                    Text {
                                        text: "Guardar en Imágenes y copiar al portapapeles"
                                        color: Theme.textSecondary
                                        font.pixelSize: 11
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        // Area Snip Button
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 34
                                            radius: 10
                                            color: areaMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: 6
                                                Text {
                                                    font.family: root.iconFont
                                                    font.pixelSize: 13
                                                    color: Theme.accent
                                                    text: "󰒉"
                                                }
                                                Text {
                                                    text: "Área"
                                                    color: Theme.textPrimary
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: areaMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                z: 10
                                                onClicked: {
                                                    root.collapseToIdle();
                                                    Quickshell.execDetached([
                                                        "bash", "-c",
                                                        "sleep 0.2; if [ -x ~/.config/hypr/binds/screenshot.sh ]; then ~/.config/hypr/binds/screenshot.sh region; elif [ -x ~/Twili/src/hyprland/files/binds/screenshot.sh ]; then ~/Twili/src/hyprland/files/binds/screenshot.sh region; fi"
                                                    ]);
                                                }
                                            }
                                        }

                                        // Window Snip Button
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 34
                                            radius: 10
                                            color: winMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: 6
                                                Text {
                                                    font.family: root.iconFont
                                                    font.pixelSize: 13
                                                    color: Theme.accent
                                                    text: "󰖲"
                                                }
                                                Text {
                                                    text: "Ventana"
                                                    color: Theme.textPrimary
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: winMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                z: 10
                                                onClicked: {
                                                    root.collapseToIdle();
                                                    Quickshell.execDetached([
                                                        "bash", "-c",
                                                        "sleep 0.2; if [ -x ~/.config/hypr/binds/screenshot.sh ]; then ~/.config/hypr/binds/screenshot.sh window; elif [ -x ~/Twili/src/hyprland/files/binds/screenshot.sh ]; then ~/Twili/src/hyprland/files/binds/screenshot.sh window; fi"
                                                    ]);
                                                }
                                            }
                                        }

                                        // Full Screen Button
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 34
                                            radius: 10
                                            color: fullMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: 6
                                                Text {
                                                    font.family: root.iconFont
                                                    font.pixelSize: 13
                                                    color: Theme.accent
                                                    text: "󰍹"
                                                }
                                                Text {
                                                    text: "Completa"
                                                    color: Theme.textPrimary
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: fullMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                z: 10
                                                onClicked: {
                                                    root.collapseToIdle();
                                                    Quickshell.execDetached([
                                                        "bash", "-c",
                                                        "sleep 0.2; if [ -x ~/.config/hypr/binds/screenshot.sh ]; then ~/.config/hypr/binds/screenshot.sh full; elif [ -x ~/Twili/src/hyprland/files/binds/screenshot.sh ]; then ~/Twili/src/hyprland/files/binds/screenshot.sh full; fi"
                                                    ]);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Tool 2: Color Picker Card
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 76
                                radius: 10
                                color: pickerMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
                                border.color: Theme.islandSurfaceBorder
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 12

                                    Rectangle {
                                        implicitWidth: 40
                                        implicitHeight: 40
                                        radius: 10
                                        color: Theme.itemSelected

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: root.iconFont
                                            font.pixelSize: 18
                                            color: Theme.accent
                                            text: "󰈊"
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            text: "Selector de Color"
                                            color: Theme.textPrimary
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Text {
                                            text: "Copiar HEX con hyprpicker"
                                            color: Theme.textSecondary
                                            font.pixelSize: 11
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: 64
                                        implicitHeight: 28
                                        radius: 10
                                        color: Theme.itemHover
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Tomar"
                                            color: Theme.accent
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }

                                MouseArea {
                                    id: pickerMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    z: 10
                                    onClicked: {
                                        root.collapseToIdle();
                                        Quickshell.execDetached([
                                            "bash", "-c",
                                            "sleep 0.2; if command -v hyprpicker >/dev/null 2>&1; then col=$(hyprpicker -a) && [ -n \"$col\" ] && notify-send -a 'Twili' 'Color Picker' \"HEX copiado: $col\"; else notify-send -a 'Twili' 'Color Picker' 'hyprpicker no disponible'; fi"
                                        ]);
                                    }
                                }
                            }

                            // Tool 3: Night Light Card (Continuous Kelvin Slider)
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 104
                                radius: 10
                                color: root.nightLightActive ? Theme.itemSelected : Theme.islandSurface
                                border.color: Theme.islandSurfaceBorder
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 120 } }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    // Header: Icon + Title + Status + Quick Toggle
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Rectangle {
                                            implicitWidth: 32
                                            implicitHeight: 32
                                            radius: 8
                                            color: root.nightLightActive ? Theme.accent : Theme.itemHover

                                            Text {
                                                anchors.centerIn: parent
                                                font.family: root.iconFont
                                                font.pixelSize: 16
                                                color: root.nightLightActive ? Theme.textOnPrimary : Theme.accent
                                                text: "󰖔"
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: "Luz Nocturna"
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.bold: true
                                            }

                                            Text {
                                                text: root.getKelvinDesc(root.nightLightKelvin)
                                                color: root.nightLightActive ? Theme.accent : Theme.textSecondary
                                                font.pixelSize: 10
                                            }
                                        }

                                        // Quick ON/OFF button
                                        Rectangle {
                                            implicitWidth: 44
                                            implicitHeight: 24
                                            radius: 12
                                            color: root.nightLightActive ? Theme.accent : Theme.itemHover
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.nightLightActive ? "ON" : "OFF"
                                                color: root.nightLightActive ? Theme.textOnPrimary : Theme.textSecondary
                                                font.pixelSize: 10
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.toggleNightLight()
                                            }
                                        }
                                    }

                                    // Continuous Kelvin Slider (3000K - 6500K)
                                    Rectangle {
                                        id: kelvinSliderTrack
                                        Layout.fillWidth: true
                                        implicitHeight: 12
                                        radius: 6
                                        color: Theme.surfaceContainer

                                        // Warmth fill: starts warm on left (3000K) and reaches 6500K on right
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: Math.max(0, Math.min(parent.width, parent.width * ((root.nightLightKelvin - 3000) / 3500.0)))
                                            radius: 6
                                            color: root.nightLightActive ? Theme.accent : Theme.textMuted
                                        }

                                        // Slider thumb
                                        Rectangle {
                                            id: kelvinSliderThumb
                                            x: Math.max(0, Math.min(parent.width - width, parent.width * ((root.nightLightKelvin - 3000) / 3500.0) - (width / 2)))
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 16
                                            height: 16
                                            radius: 8
                                            color: Theme.textPrimary
                                            border.color: Theme.accent
                                            border.width: 1
                                        }

                                        MouseArea {
                                            id: kelvinMouse
                                            anchors.fill: parent
                                            anchors.margins: -6
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor

                                            function updateFromMouse(mx) {
                                                var ratio = Math.max(0.0, Math.min(1.0, (mx - 6) / kelvinSliderTrack.width));
                                                var k = Math.round(3000 + ratio * 3500);
                                                k = Math.round(k / 100) * 100;
                                                root.nightLightKelvin = Math.max(3000, Math.min(6500, k));
                                                root.nightLightActive = (root.nightLightKelvin < 6500);
                                            }

                                            onPositionChanged: mouse => {
                                                if (pressed) updateFromMouse(mouse.x);
                                            }
                                            onPressed: mouse => updateFromMouse(mouse.x)
                                            onReleased: mouse => {
                                                root.applyNightLightTemperature(root.nightLightKelvin);
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // ── Right Column: Clipboard Manager ───────────────
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: Theme.islandSurface
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                // Clipboard Header
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 15
                                        color: Theme.accent
                                        text: "󰅍"
                                    }

                                    Text {
                                        text: "Portapapeles"
                                        color: Theme.textPrimary
                                        font.pixelSize: 13
                                        font.bold: true
                                    }

                                    Rectangle {
                                        implicitWidth: countText.implicitWidth + 12
                                        implicitHeight: 20
                                        radius: 10
                                        color: Theme.itemHover
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1

                                        Text {
                                            id: countText
                                            anchors.centerIn: parent
                                            text: root.filteredClipboardItems.length
                                            color: Theme.accent
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Refresh button
                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 28
                                        radius: 10
                                        color: refClipMouse.containsMouse ? Theme.itemSelected : Theme.itemHover
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1

                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: root.iconFont
                                            font.pixelSize: 12
                                            color: Theme.textSecondary
                                            text: "󰑐"
                                        }

                                        MouseArea {
                                            id: refClipMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            z: 10
                                            onClicked: root.refreshClipboard()
                                        }
                                    }

                                    // Wipe button
                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 28
                                        radius: 10
                                        color: wipeClipMouse.containsMouse ? Theme.error : Theme.itemHover
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1

                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: root.iconFont
                                            font.pixelSize: 12
                                            color: wipeClipMouse.containsMouse ? Theme.textOnPrimary : Theme.error
                                            text: "󰆴"
                                        }

                                        MouseArea {
                                            id: wipeClipMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            z: 10
                                            onClicked: root.wipeClipboard()
                                        }
                                    }
                                }

                                // Search Field
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 32
                                    radius: 10
                                    color: Theme.itemHover
                                    border.color: clipInput.activeFocus ? Theme.accent : Theme.islandSurfaceBorder
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        Text {
                                            font.family: root.iconFont
                                            font.pixelSize: 13
                                            color: Theme.textSecondary
                                            text: "󰍉"
                                        }

                                        TextInput {
                                            id: clipInput
                                            Layout.fillWidth: true
                                            color: Theme.textPrimary
                                            font.pixelSize: 12
                                            selectByMouse: true
                                            onTextChanged: root.clipSearchQuery = text

                                            Text {
                                                anchors.fill: parent
                                                visible: !clipInput.text && !clipInput.activeFocus
                                                text: "Buscar en portapapeles..."
                                                color: Theme.textSecondary
                                                font.pixelSize: 12
                                                verticalAlignment: Text.AlignVCenter
                                            }
                                        }

                                        Text {
                                            visible: clipInput.text.length > 0
                                            font.family: root.iconFont
                                            font.pixelSize: 12
                                            color: Theme.textSecondary
                                            text: "󰅖"

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                z: 10
                                                onClicked: clipInput.text = ""
                                            }
                                        }
                                    }
                                }

                                // Items ListView
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true

                                    Text {
                                        anchors.centerIn: parent
                                        visible: root.filteredClipboardItems.length === 0
                                        text: root.clipboardItems.length === 0 ? "Historial vacío (ejecuta cliphist)" : "Sin coincidencias"
                                        color: Theme.textSecondary
                                        font.pixelSize: 12
                                    }

                                    ListView {
                                        id: clipListView
                                        anchors.fill: parent
                                        spacing: 4
                                        clip: true
                                        model: root.filteredClipboardItems

                                        delegate: Rectangle {
                                            width: clipListView.width
                                            implicitHeight: modelData.isImage ? 56 : 34
                                            radius: 10
                                            color: itemMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
                                            border.color: Theme.islandSurfaceBorder
                                            border.width: 1

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 10
                                                spacing: 8

                                                // Thumbnail preview for images
                                                Rectangle {
                                                    visible: modelData.isImage
                                                    Layout.preferredWidth: 40
                                                    Layout.preferredHeight: 40
                                                    radius: 6
                                                    color: Theme.surfaceContainer
                                                    clip: true

                                                    Image {
                                                        anchors.fill: parent
                                                        source: modelData.thumbUrl || ""
                                                        fillMode: Image.PreserveAspectFit
                                                        asynchronous: true
                                                    }
                                                }

                                                // Text Icon for plain text
                                                Text {
                                                    visible: !modelData.isImage
                                                    font.family: root.iconFont
                                                    font.pixelSize: 12
                                                    color: Theme.textSecondary
                                                    text: "󰅍"
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    RowLayout {
                                                        visible: modelData.isImage
                                                        spacing: 4

                                                        Text {
                                                            font.family: root.iconFont
                                                            font.pixelSize: 11
                                                            color: Theme.accent
                                                            text: "󰋩"
                                                        }

                                                        Text {
                                                            text: "Imagen"
                                                            color: Theme.accent
                                                            font.pixelSize: 11
                                                            font.bold: true
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.isImage
                                                            ? (modelData.text ? modelData.text.replace(/^\[\[\s*binary\s+data\s*/i, "").replace(/\s*\]\]$/, "") : "Captura")
                                                            : (modelData.text || "")
                                                        color: modelData.isImage ? Theme.textSecondary : Theme.textPrimary
                                                        font.pixelSize: 12
                                                        elide: Text.ElideRight
                                                        maximumLineCount: 1
                                                    }
                                                }

                                                Text {
                                                    visible: itemMouse.containsMouse
                                                    font.family: root.iconFont
                                                    font.pixelSize: 12
                                                    color: Theme.accent
                                                    text: "󰆏"
                                                }
                                            }

                                            MouseArea {
                                                id: itemMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                z: 10
                                                onClicked: root.copyClipItem(modelData.raw, modelData.isImage)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════════
                // TAB 4: HISTORIAL (Full Notifications Center)
                // ══════════════════════════════════════════════════════════
                Item {
                    id: tab4View
                    anchors.fill: parent
                    visible: opacity > 0.001
                    opacity: (root.selectedDashboardTab === 4) ? 1.0 : 0.0
                    transform: Translate {
                        y: (root.selectedDashboardTab === 4) ? 0 : 6
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        anchors.fill: parent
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
                                spacing: 8

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 16
                                    color: Theme.accent
                                    text: "󰂚"
                                }

                                Text {
                                    text: "Centro de Notificaciones (" + root.notificationsHistory.length + ")"
                                    color: Theme.textPrimary
                                    font.pixelSize: 13
                                    font.bold: true
                                }

                                Item { Layout.fillWidth: true }

                                // Clear All Button
                                Rectangle {
                                    visible: root.notificationsHistory.length > 0
                                    implicitWidth: 84
                                    implicitHeight: 26
                                    radius: 8
                                    color: clearArea.containsMouse ? Theme.itemSelected : Theme.surfaceContainer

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
                                            font.bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: clearArea
                                        anchors.fill: parent
                                        z: 10
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            mouse.accepted = true;
                                            root.clearAllNotifications();
                                        }
                                    }
                                }
                            }

                            // Notifications Scroll List
                            ListView {
                                id: notifList
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 8
                                model: root.notificationsHistory

                                delegate: Rectangle {
                                    required property var modelData
                                    width: notifList.width
                                    implicitHeight: notifRow.implicitHeight + 14
                                    radius: 10
                                    color: itemHoverArea.containsMouse ? Theme.itemHover : Theme.surfaceContainer
                                    border.color: Theme.islandSurfaceBorder
                                    border.width: 1

                                    MouseArea {
                                        id: itemHoverArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        z: 0
                                        propagateComposedEvents: true
                                    }

                                    RowLayout {
                                        id: notifRow
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 10
                                        z: 1

                                        // App Icon or Thumbnail
                                        Rectangle {
                                            implicitWidth: 32
                                            implicitHeight: 32
                                            radius: 16
                                            color: Theme.itemSelected
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: modelData.appIcon || modelData.image || ""
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                                visible: status === Image.Ready && source.toString().length > 0
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: !(modelData.appIcon && modelData.appIcon.length > 0)
                                                font.family: root.iconFont
                                                font.pixelSize: 16
                                                color: Theme.accent
                                                text: "󰂚"
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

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

                                                // Copy body button
                                                Rectangle {
                                                    implicitWidth: 22
                                                    implicitHeight: 22
                                                    radius: 11
                                                    color: copyHistArea.containsMouse ? Theme.itemHover : "transparent"

                                                    Text {
                                                        anchors.centerIn: parent
                                                        font.family: root.iconFont
                                                        font.pixelSize: 11
                                                        color: Theme.textSecondary
                                                        text: "󰅍"
                                                    }

                                                    MouseArea {
                                                        id: copyHistArea
                                                        anchors.fill: parent
                                                        z: 10
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: mouse => {
                                                            mouse.accepted = true;
                                                            Quickshell.execDetached(["wl-copy", modelData.body || modelData.summary || ""]);
                                                        }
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
                                                        z: 10
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: mouse => {
                                                            mouse.accepted = true;
                                                            root.removeNotification(modelData.id);
                                                        }
                                                    }
                                                }
                                            }

                                            Text {
                                                visible: (modelData.body || "").length > 0
                                                Layout.fillWidth: true
                                                text: modelData.body || ""
                                                color: Theme.textSecondary
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                maximumLineCount: 2
                                            }

                                            // Action Buttons in History
                                            RowLayout {
                                                visible: modelData.actions && modelData.actions.length > 0
                                                spacing: 6

                                                Repeater {
                                                    model: modelData.actions || []
                                                    delegate: Rectangle {
                                                        implicitHeight: 22
                                                        implicitWidth: histActText.implicitWidth + 12
                                                        radius: 6
                                                        color: histActMouse.containsMouse ? Theme.accent : Theme.surface
                                                        border.color: Theme.islandSurfaceBorder
                                                        border.width: 1

                                                        Text {
                                                            id: histActText
                                                            anchors.centerIn: parent
                                                            text: modelData.text
                                                            font.pixelSize: 10
                                                            font.bold: true
                                                            color: histActMouse.containsMouse ? Theme.textOnPrimary : Theme.textPrimary
                                                        }

                                                        MouseArea {
                                                            id: histActMouse
                                                            anchors.fill: parent
                                                            z: 10
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: mouse => {
                                                                mouse.accepted = true;
                                                                if (modelData.actionRef && typeof modelData.actionRef.invoke === "function") {
                                                                    modelData.actionRef.invoke();
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: root.notificationsHistory.length === 0
                                    anchors.centerIn: parent
                                    text: "󰂛 No hay notificaciones pendientes"
                                    color: Theme.textMuted
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
