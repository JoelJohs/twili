// qmllint disable uncreatable-type
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "."
import "services"

// ============================================================
// Twili Shell - DesktopWaves (41.3)
// Single filled smooth audio wave at the bottom of an empty workspace
// using the existing 16-bar CavaService (never spawns a second cava).
// The PanelWindow only exists while audio is active AND the screen's
// visible workspace has zero windows (plus AC power, no gamer mode,
// no reduce motion, unlocked). Otherwise the window is destroyed so
// blur.xray does zero work.
// ============================================================

Item {
    id: root
    objectName: "desktop_waves_host"

    property ShellScreen screen: null

    readonly property bool onBatteryDischarging: ShellState.hasBattery && !BatteryService.isCharging

    readonly property bool workspaceEmpty: {
        if (!root.screen || !Hyprland.workspaces || !Hyprland.toplevels) return false;
        var mon = Hyprland.monitorFor(root.screen);
        var wsId = (mon && mon.activeWorkspace) ? mon.activeWorkspace.id : -1;
        if (wsId <= 0) return false;
        var tops = Hyprland.toplevels.values || [];
        for (var i = 0; i < tops.length; i++) {
            var top = tops[i];
            if (!top) continue;
            var ipc = top.lastIpcObject || {};
            if (ipc.hidden) continue;
            var ws = top.workspace || ipc.workspace;
            if (ws && ws.id === wsId) return false;
        }
        return true;
    }

    readonly property bool shouldExist: ConfigService.desktopWavesEnabled
        && CavaService.isAudioActive
        && root.workspaceEmpty
        && !ConfigService.gamerModeActive
        && !ShellState.screenLocked
        && !Theme.reduceMotion
        && !root.onBatteryDischarging

    Loader {
        id: waveWindowLoader
        objectName: "desktop_waves_loader"
        active: root.shouldExist

        sourceComponent: Component {
            PanelWindow {
                id: waveWin
                screen: root.screen
                WlrLayershell.namespace: "twili:desktop-waves"
                WlrLayershell.layer: WlrLayer.Bottom
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore

                anchors {
                    left: true
                    right: true
                    bottom: true
                }

                implicitHeight: 120
                color: "transparent"
                mask: Region {}

                Canvas {
                    id: waveCanvas
                    objectName: "desktop_waves_canvas"
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative

                    readonly property var vals: CavaService.values
                    readonly property color fillAccent: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                    onValsChanged: requestPaint()
                    onFillAccentChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        var w = width;
                        var h = height;
                        ctx.clearRect(0, 0, w, h);
                        if (w <= 0 || h <= 0) return;

                        var v = vals || [];
                        var n = v.length;
                        if (n < 2) return;

                        var step = w / (n - 1);
                        var maxAmp = h - 8;

                        ctx.beginPath();
                        ctx.moveTo(0, h);

                        var firstY = h - Math.max(0, Math.min(100, Number(v[0]) || 0)) / 100.0 * maxAmp;
                        ctx.lineTo(0, firstY);

                        for (var i = 0; i < n - 1; i++) {
                            var x0 = i * step;
                            var y0 = h - Math.max(0, Math.min(100, Number(v[i]) || 0)) / 100.0 * maxAmp;
                            var x1 = (i + 1) * step;
                            var y1 = h - Math.max(0, Math.min(100, Number(v[i + 1]) || 0)) / 100.0 * maxAmp;
                            var mx = (x0 + x1) * 0.5;
                            var my = (y0 + y1) * 0.5;
                            ctx.quadraticCurveTo(x0, y0, mx, my);
                        }

                        var lastY = h - Math.max(0, Math.min(100, Number(v[n - 1]) || 0)) / 100.0 * maxAmp;
                        ctx.lineTo(w, lastY);
                        ctx.lineTo(w, h);
                        ctx.closePath();

                        ctx.fillStyle = fillAccent;
                        ctx.fill();
                    }
                }
            }
        }
    }
}
