pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

QtObject {
    id: root

    readonly property bool hasBattery: (UPower.displayDevice !== null && UPower.displayDevice !== undefined && UPower.displayDevice.isLaptopBattery)
    readonly property bool isCharging: !UPower.onBattery
    readonly property int batteryPercent: Math.round((UPower.displayDevice?.percentage ?? 1.0) * 100)
    readonly property int timeToFull: UPower.displayDevice?.timeToFull ?? 0
    readonly property int timeToEmpty: UPower.displayDevice?.timeToEmpty ?? 0
    readonly property real changeRate: UPower.displayDevice?.changeRate ?? 0

    // Umbrales: hardware (verdad física) y preferencia persistida
    property int hardwareThreshold: 100
    property int persistedThreshold: 100
    readonly property int activeThreshold: hardwareThreshold
    readonly property bool isCareMode: activeThreshold === 80
    readonly property bool isBusy: thresholdProc.running

    function getBatteryIcon(pct, charging) {
        if (charging) return "󰂄";
        if (pct >= 90) return "󰁹";
        if (pct >= 70) return "󰂀";
        if (pct >= 50) return "󰁾";
        if (pct >= 30) return "󰁼";
        if (pct >= 15) return "󰁺";
        return "󰂃";
    }

    function formatDuration(sec) {
        if (!sec || sec <= 0) return "Estimando...";
        if (sec < 60) return "< 1 min";
        var totalMinutes = Math.round(sec / 60);
        if (totalMinutes < 60) return totalMinutes + " min";
        var h = Math.floor(totalMinutes / 60);
        var m = totalMinutes % 60;
        return h + " h " + (m < 10 ? "0" : "") + m + " min";
    }

    // ── Notificaciones reactivas y Chime estilo KDE Plasma ───
    property bool _notifiedLow20: false
    property bool _notifiedCritical10: false
    property bool _notifiedFull: false
    property bool _lastIsCharging: root.isCharging

    function playSound(soundName) {
        Quickshell.execDetached([
            "sh", "-c",
            "canberra-gtk-play -i " + soundName + " 2>/dev/null || pw-play /usr/share/sounds/freedesktop/stereo/" + soundName + ".oga 2>/dev/null || true"
        ]);
    }

    onBatteryPercentChanged: {
        if (!root.hasBattery) return;

        if (root.isCharging) {
            _notifiedLow20 = false;
            _notifiedCritical10 = false;

            if (root.isCareMode && root.batteryPercent >= 80 && !_notifiedFull) {
                _notifiedFull = true;
                root.playSound("complete");
                Quickshell.execDetached([
                    "quickshell", "ipc", "call", "dynamicisland", "toast",
                    "󰂄",
                    "Modo Cuidado Alcanzado (80%)",
                    "La batería ha llegado al límite fijado para proteger su vida útil."
                ]);
            } else if (!root.isCareMode && root.batteryPercent >= 100 && !_notifiedFull) {
                _notifiedFull = true;
                root.playSound("complete");
                Quickshell.execDetached([
                    "quickshell", "ipc", "call", "dynamicisland", "toast",
                    "󰁹",
                    "Batería Completa (100%)",
                    "Carga finalizada al 100%."
                ]);
            }
        } else {
            _notifiedFull = false;

            if (root.batteryPercent <= 10 && !_notifiedCritical10) {
                _notifiedCritical10 = true;
                root.playSound("dialog-warning");
                Quickshell.execDetached([
                    "quickshell", "ipc", "call", "dynamicisland", "toast",
                    "󰂃",
                    "Batería Crítica (10%)",
                    "Queda muy poca energía. Conecta el cargador inmediatamente."
                ]);
            } else if (root.batteryPercent <= 20 && !_notifiedLow20 && !_notifiedCritical10) {
                _notifiedLow20 = true;
                root.playSound("dialog-warning");
                Quickshell.execDetached([
                    "quickshell", "ipc", "call", "dynamicisland", "toast",
                    "󰁺",
                    "Batería Baja (20%)",
                    "Nivel de batería al 20%. Conecta el equipo al cargador."
                ]);
            }
        }
    }

    onIsChargingChanged: {
        if (!root.hasBattery) return;
        if (root.isCharging !== root._lastIsCharging) {
            root._lastIsCharging = root.isCharging;
            if (root.isCharging) {
                root.playSound("device-added");
            } else {
                root.playSound("device-removed");
            }
        }
    }

    // ── Vigilante reactivo del archivo persistido ─────────────
    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/battery_threshold.json"

    property var _stateWatcher: FileView {
        id: stateWatcher
        path: root.statePath
        watchChanges: true
        onLoaded: root.parseState(stateWatcher.text())
        onFileChanged: root.parseState(stateWatcher.text())
    }

    function parseState(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            const data = JSON.parse(raw);
            if (data && typeof data.threshold === "number") {
                root.persistedThreshold = data.threshold;
            }
        } catch (e) {}
    }

    // ── Lectura directa de sysfs (Fuente canónica de verdad) ─
    property var _sysfsCheck: Process {
        id: sysfsCheck
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -n1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const clean = parseInt(data.trim());
                if (clean === 80 || clean === 100) {
                    root.hardwareThreshold = clean;
                }
            }
        }
    }

    // ── Temporizador de seguridad (Timeout de 30s) ───────────
    property var _guardTimer: Timer {
        id: guardTimer
        interval: 30000
        repeat: false
        onTriggered: {
            if (thresholdProc.running) {
                thresholdProc.running = false;
                Quickshell.execDetached([
                    "quickshell", "ipc", "call", "dynamicisland", "toast",
                    "󰂃",
                    "Tiempo Agotado",
                    "La solicitud de cambio de umbral tardó demasiado."
                ]);
            }
        }
    }

    // ── Ejecución asíncrona de cambio de umbral ───────────────
    property int _pendingTarget: 0

    function toggleThreshold(): void {
        const next = root.isCareMode ? 100 : 80;
        root.setThreshold(next);
    }

    function setThreshold(val: int): void {
        if (root.isBusy) return;
        if (val !== 80 && val !== 100) return;
        root._pendingTarget = val;
        guardTimer.restart();
        thresholdProc.command = ["twili", "battery", "threshold", val.toString()];
        thresholdProc.running = true;
    }

    property var _thresholdProc: Process {
        id: thresholdProc
        running: false
        onExited: exitCode => {
            guardTimer.stop();
            if (exitCode === 0) {
                const target = root._pendingTarget;
                // Re-verificar hardware real inmediatamente tras el éxito
                sysfsCheck.running = false;
                sysfsCheck.running = true;
                root.hardwareThreshold = target;

                const isCare = (target === 80);
                Quickshell.execDetached([
                    "quickshell", "ipc", "call", "dynamicisland", "toast",
                    isCare ? "󰂄" : "󰁹",
                    isCare ? "Modo Cuidado Activado" : "Carga Completa",
                    isCare ? "Límite fijado en 80% para proteger la batería." : "Límite fijado en 100% de carga."
                ]);
            } else {
                Quickshell.execDetached([
                    "quickshell", "ipc", "call", "dynamicisland", "toast",
                    "󰂃",
                    "Error de Batería",
                    "No se pudo cambiar el umbral de carga o se canceló la autorización."
                ]);
            }
        }
    }
}
