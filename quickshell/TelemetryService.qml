pragma Singleton
import QtQuick
import Quickshell.Io

// ============================================================
// Twili Shell - TelemetryService (Single Source of Truth)
// Unified hardware telemetry running "twili stats --json".
// Feeds Bar central notch hover, Dashboard SystemView and DesktopWidgets.
// Hibernates (running: false) when no consumer is active.
// ============================================================

QtObject {
    id: root

    // ── Consumers Registration / Activity ────────────────────
    property bool notchHovered: false
    property bool dashboardActive: false
    property int desktopWidgets: 0 // one per screen showing the system card
    readonly property bool active: notchHovered || dashboardActive || desktopWidgets > 0

    // ── 60s Ring Buffers (recorded only while SystemView is open) ──
    property var cpuHistory: []
    property var ramHistory: []
    property var igpuHistory: []
    signal sampleRecorded()

    onDashboardActiveChanged: {
        root.cpuHistory = [];
        root.ramHistory = [];
        root.igpuHistory = [];
        root.sampleRecorded();
    }

    onActiveChanged: {
        if (!root.active) {
            root.prevCpuTotal = 0;
            root.prevCpuIdle = 0;
            root.prevNetTime = 0;
        }
    }

    // ── CPU Telemetry ─────────────────────────────────────────
    property real cpuUsage: 0.0
    property string cpuUsageStr: "—"
    property string cpuFreq: "0 GHz"
    property real prevCpuTotal: 0
    property real prevCpuIdle: 0

    // ── RAM Telemetry ─────────────────────────────────────────
    property real ramUsage: 0.0
    property string ramUsedStr: "—"
    property string ramTotalStr: "—"

    // ── iGPU Telemetry ────────────────────────────────────────
    property real igpuUsage: 0.0
    property string igpuFreq: "0 MHz"

    // ── Thermals & Asus Fans ──────────────────────────────────
    property int tempCpu: 0
    property string cpuTempStr: "—"
    property int tempIgpu: 0
    property int tempNvme: 0
    property int fan1Rpm: 0
    property int fan2Rpm: 0
    property string fanPolicy: "auto"

    // ── Network Rates & Active Interface ──────────────────────
    property string netIface: "wlan0"
    property real rxSpeedKbs: 0.0
    property real txSpeedKbs: 0.0
    property real prevRxBytes: 0
    property real prevTxBytes: 0
    property double prevNetTime: 0

    // ── Storage & Power Profile ───────────────────────────────
    property var diskList: []
    property string activeProfile: "balanced"

    // ── Single Streaming Subprocess Runner (Zero Shell Spawns) ──
    property var _statsProc: Process {
        id: statsProc
        command: ["twili", "stats", "--json", "--watch", "1"]
        running: root.active
        stdout: SplitParser {
            onRead: data => {
                var clean = data.trim();
                if (!clean) return;
                try {
                    const parsed = JSON.parse(clean);
                    root._parseStats(parsed);
                } catch (e) {}
            }
        }
    }

    function _parseStats(data) {
        if (!data) return;

        // CPU delta
        if (root.prevCpuTotal > 0 && data.cpu_total > root.prevCpuTotal) {
            const diffTotal = data.cpu_total - root.prevCpuTotal;
            const diffIdle = data.cpu_idle - root.prevCpuIdle;
            if (diffTotal > 0) {
                const pct = Math.max(0.0, Math.min(100.0, Math.round(((diffTotal - diffIdle) / diffTotal) * 100.0)));
                root.cpuUsage = pct;
                root.cpuUsageStr = pct + "%";
            }
        }
        root.prevCpuTotal = data.cpu_total;
        root.prevCpuIdle = data.cpu_idle;
        root.cpuFreq = data.freq || "0 GHz";

        // RAM
        if (data.mem_total > 0) {
            const usedKb = data.mem_used !== undefined ? data.mem_used : (data.mem_total - data.mem_avail);
            root.ramUsage = data.mem_pct !== undefined ? data.mem_pct : Math.round((usedKb / data.mem_total) * 100.0);
            root.ramUsedStr = (usedKb / 1048576.0).toFixed(1) + "G";
            root.ramTotalStr = (data.mem_total / 1048576.0).toFixed(1) + "G";
        }

        // iGPU
        root.igpuUsage = data.igpu_pct || 0;
        root.igpuFreq = data.igpu_freq || "0 MHz";

        // Thermals & Fans
        root.tempCpu = data.cpu_temp || 0;
        root.cpuTempStr = root.tempCpu > 0 ? (root.tempCpu + "°C") : "—";
        root.tempIgpu = data.igpu_temp || 0;
        root.tempNvme = data.nvme_temp || 0;
        root.fan1Rpm = data.fan1 || 0;
        root.fan2Rpm = data.fan2 || 0;

        // Network delta
        var now = Date.now();
        if (root.prevNetTime > 0 && now > root.prevNetTime) {
            const dtSec = (now - root.prevNetTime) / 1000.0;
            if (data.rx >= root.prevRxBytes) {
                root.rxSpeedKbs = Math.max(0.0, Math.round(((data.rx - root.prevRxBytes) / 1024.0) / dtSec));
            }
            if (data.tx >= root.prevTxBytes) {
                root.txSpeedKbs = Math.max(0.0, Math.round(((data.tx - root.prevTxBytes) / 1024.0) / dtSec));
            }
        }
        root.prevRxBytes = data.rx;
        root.prevTxBytes = data.tx;
        root.prevNetTime = now;
        root.netIface = data.iface || "wlan0";

        // Disks & Power Profile
        root.diskList = data.disks || [];
        root.activeProfile = data.profile || "balanced";

        // Record 60s history only while SystemView is open
        if (root.dashboardActive) {
            var ch = root.cpuHistory.slice();
            ch.push(root.cpuUsage);
            if (ch.length > 60) ch.shift();
            root.cpuHistory = ch;

            var rh = root.ramHistory.slice();
            rh.push(root.ramUsage);
            if (rh.length > 60) rh.shift();
            root.ramHistory = rh;

            var gh = root.igpuHistory.slice();
            gh.push(root.igpuUsage);
            if (gh.length > 60) gh.shift();
            root.igpuHistory = gh;

            root.sampleRecorded();
        }
    }
}
