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

    // ── Direct Sysfs Backlight FileViews (0 forks) ────────────
    property string backlightDevice: "amdgpu_bl1"

    property var _curFile: FileView {
        id: curBrightnessFile
        path: "/sys/class/backlight/" + root.backlightDevice + "/brightness"
        printErrors: false
        onLoaded: {
            var txt = curBrightnessFile.text().trim();
            if (!txt && root.backlightDevice === "amdgpu_bl1") {
                root.backlightDevice = "amdgpu_bl0";
            } else {
                root._parseBrightness();
            }
        }
    }

    property var _maxFile: FileView {
        id: maxBrightnessFile
        path: "/sys/class/backlight/" + root.backlightDevice + "/max_brightness"
        printErrors: false
        onLoaded: root._parseBrightness()
    }

    function _parseBrightness() {
        var cur = parseFloat(curBrightnessFile.text().trim());
        var max = parseFloat(maxBrightnessFile.text().trim());
        if (!isNaN(cur) && !isNaN(max) && max > 0) {
            root.brightness = Math.max(0.01, Math.min(1.0, cur / max));
        }
    }

    function refresh() {
        curBrightnessFile.reload();
        maxBrightnessFile.reload();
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
