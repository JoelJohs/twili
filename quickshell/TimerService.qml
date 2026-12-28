pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell - TimerService (Single Source of Truth)
// Central background manager for:
// 1. Countdown Timer (with notification and audio alert)
// 2. Persistent Alarms in $XDG_STATE_HOME/twili/alarms.json
// 3. Precision Stopwatch (centiseconds)
// ============================================================

QtObject {
    id: root

    // ── COUNTDOWN TIMER ───────────────────────────────────────
    property int timerDuration: 300 // default 5 min (in seconds)
    property int timerRemaining: 300
    property bool isTimerRunning: false

    function startTimer(): void {
        if (root.timerRemaining <= 0) root.timerRemaining = root.timerDuration;
        root.isTimerRunning = true;
    }

    function pauseTimer(): void {
        root.isTimerRunning = false;
    }

    function resetTimer(): void {
        root.isTimerRunning = false;
        root.timerRemaining = root.timerDuration;
    }

    function setTimerDuration(seconds: int): void {
        root.timerDuration = Math.max(1, seconds);
        if (!root.isTimerRunning) {
            root.timerRemaining = root.timerDuration;
        }
    }

    readonly property string formattedTimerRemaining: {
        var m = Math.floor(root.timerRemaining / 60);
        var s = root.timerRemaining % 60;
        return (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s);
    }

    property var _timerTicker: Timer {
        interval: 1000
        repeat: true
        running: root.isTimerRunning
        onTriggered: {
            if (root.timerRemaining > 1) {
                root.timerRemaining--;
            } else {
                root.timerRemaining = 0;
                root.isTimerRunning = false;
                root.fireTimerAlert();
            }
        }
    }

    function fireTimerAlert(): void {
        var timerMsg = I18n.lang === "es" ? "Temporizador finalizado" : "Timer finished";
        alertProc.command = [
            "bash", "-c",
            "notify-send -a 'Twili' -u critical -i alarm-clock 'Twili Shell' \"$1\" 2>/dev/null; " +
            "paplay /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null || pw-play /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null || true",
            "_", timerMsg
        ];
        alertProc.running = true;
    }

    property var _alertProc: Process {
        id: alertProc
        command: ["true"]
        running: false
    }

    // ── STOPWATCH ─────────────────────────────────────────────
    property int stopwatchMs: 0
    property bool isStopwatchRunning: false

    function startStopwatch(): void {
        root.isStopwatchRunning = true;
    }

    function pauseStopwatch(): void {
        root.isStopwatchRunning = false;
    }

    function resetStopwatch(): void {
        root.isStopwatchRunning = false;
        root.stopwatchMs = 0;
    }

    readonly property string formattedStopwatch: {
        var totalSec = Math.floor(root.stopwatchMs / 1000);
        var cs = Math.floor((root.stopwatchMs % 1000) / 10);
        var m = Math.floor(totalSec / 60);
        var s = totalSec % 60;
        return (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s) + "." + (cs < 10 ? "0" + cs : cs);
    }

    property var _stopwatchTicker: Timer {
        interval: 20
        repeat: true
        running: root.isStopwatchRunning
        onTriggered: root.stopwatchMs += 20
    }

    // ── ALARMS & PERSISTENCE ──────────────────────────────────
    property var alarms: []
    property string _lastTriggeredMinute: ""

    readonly property string alarmsFilePath: {
        var stateDir = Quickshell.env("XDG_STATE_HOME");
        if (!stateDir || stateDir.length === 0) {
            stateDir = Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") || "") + "/.local/state");
        }
        return stateDir + "/twili/alarms.json";
    }

    Component.onCompleted: {
        root.loadAlarms();
    }

    function loadAlarms(): void {
        loadProc.running = true;
    }

    property var _loadProc: Process {
        id: loadProc
        command: [
            "bash", "-c",
            "FILE=\"" + root.alarmsFilePath + "\"; " +
            "if [ -f \"$FILE\" ]; then cat \"$FILE\"; else echo '[]'; fi"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text || "[]");
                    if (Array.isArray(parsed)) {
                        root.alarms = parsed;
                    }
                } catch (e) {
                    root.alarms = [];
                }
            }
        }
    }

    function saveAlarms(): void {
        var data = JSON.stringify(root.alarms);
        saveProc.command = [
            "bash", "-c",
            "mkdir -p \"$(dirname \"$2\")\" 2>/dev/null && printf '%s' \"$1\" > \"$2\"",
            "--", data, root.alarmsFilePath
        ];
        saveProc.running = true;
    }

    property var _saveProc: Process {
        id: saveProc
        command: ["true"]
        running: false
    }

    function toggleAlarm(id: string): void {
        var list = [];
        for (var i = 0; i < root.alarms.length; i++) {
            var item = root.alarms[i];
            if (item.id === id) {
                list.push({ id: item.id, time: item.time, label: item.label, enabled: !item.enabled });
            } else {
                list.push(item);
            }
        }
        root.alarms = list;
        root.saveAlarms();
    }

    function addAlarm(timeStr: string, labelStr: string): void {
        var newId = Date.now().toString();
        var item = {
            id: newId,
            time: timeStr,
            label: labelStr && labelStr.length > 0 ? labelStr : "Alarm",
            enabled: true
        };
        var list = root.alarms.slice();
        list.push(item);
        root.alarms = list;
        root.saveAlarms();
    }

    function removeAlarm(id: string): void {
        var list = [];
        for (var i = 0; i < root.alarms.length; i++) {
            if (root.alarms[i].id !== id) {
                list.push(root.alarms[i]);
            }
        }
        root.alarms = list;
        root.saveAlarms();
    }

    // Monitor for alarms triggering
    property var _alarmChecker: Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: {
            var now = new Date();
            var hh = now.getHours();
            var mm = now.getMinutes();
            var timeStr = (hh < 10 ? "0" + hh : hh) + ":" + (mm < 10 ? "0" + mm : mm);
            var stamp = now.toDateString() + " " + timeStr;

            if (root._lastTriggeredMinute === stamp) return;

            var matched = [];
            for (var i = 0; i < root.alarms.length; i++) {
                var alm = root.alarms[i];
                if (alm && alm.enabled && alm.time === timeStr) {
                    matched.push(alm.label || "Alarm");
                }
            }
            if (matched.length > 0) {
                root._lastTriggeredMinute = stamp;
                root.fireAlarmAlert(matched.join(", "));
            }
        }
    }

    function fireAlarmAlert(label: string): void {
        var alarmTitle = (I18n.lang === "es" ? "Alarma: " : "Alarm: ") + (label || (I18n.lang === "es" ? "Alarma" : "Alarm"));
        var alarmBody = I18n.lang === "es" ? "¡Es la hora!" : "It is time!";
        alertProc.command = [
            "bash", "-c",
            "notify-send -a 'Twili' -u critical -i alarm-clock \"$1\" \"$2\" 2>/dev/null; " +
            "paplay /usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga 2>/dev/null || pw-play /usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga 2>/dev/null || true",
            "--", alarmTitle, alarmBody
        ];
        alertProc.running = true;
    }
}
