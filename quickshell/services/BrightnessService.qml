pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell - BrightnessService (Single Source of Truth)
// Centralized reactive hardware backlight management.
// Keeps Dynamic Island, QuickControl, Dashboard, and Fn keys
// synchronized with actual kernel sysfs & brightnessctl.
// ============================================================

QtObject {
    id: root

    property real brightness: 0.80
    readonly property int brightnessPercent: Math.max(1, Math.min(100, Math.round(brightness * 100)))

    readonly property string icon: {
        if (brightnessPercent > 70) return "󰃠";
        if (brightnessPercent > 30) return "󰃟";
        return "󰃞";
    }

    // ── Direct Sysfs / brightnessctl Parser ──────────────────
    property var _readProc: Process {
        id: readProc
        command: ["bash", "-c", "brightnessctl -m 2>/dev/null | head -n1"]
        running: false
        stdout: SplitParser {
            onRead: line => {
                var parts = line.trim().split(",");
                if (parts.length >= 4) {
                    var pct = parseInt(parts[3].replace("%", ""));
                    if (!isNaN(pct) && pct > 0) {
                        root.brightness = Math.max(0.01, Math.min(1.0, pct / 100.0));
                    }
                }
            }
        }
    }

    function refresh() {
        if (!readProc.running) {
            readProc.running = true;
        }
    }

    function setBrightness(pct) {
        var num = typeof pct === "number" ? pct : parseFloat(pct);
        if (isNaN(num)) return;
        if (num <= 1.0 && num > 0) num = num * 100;
        var clamped = Math.max(1, Math.min(100, Math.round(num)));
        root.brightness = clamped / 100.0;
        Quickshell.execDetached(["brightnessctl", "set", clamped + "%"]);
    }

    function updateFromOsd(val) {
        var num = typeof val === "number" ? val : parseFloat(val);
        if (isNaN(num)) return;
        var clamped = Math.max(1, Math.min(100, Math.round(num)));
        root.brightness = clamped / 100.0;
    }

    // Polling timer to catch external events (Fn keys, AC/battery change)
    property var _pollTimer: Timer {
        interval: 1500
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: {
        root.refresh();
    }
}
