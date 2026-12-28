pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "services"

// ============================================================
// Twili Shell Theme Singleton
// Watches $XDG_STATE_HOME/twili/theme/current.json via inotify
// (FileView) without any polling timers.
// ============================================================

QtObject {
    id: root

    // ── Default fallback palette (Material M3 dark) ──────────
    // Note: Property names MUST NOT start with 'on' (e.g. onPrimary)
    // because QML reserves 'on<Name>' for signal handlers.
    // First theme load snaps immediately; subsequent changes animate smoothly over 400ms.
    property bool _themeLoaded: false
    property color _targetSurface: "#151218"

    property color background: "#131318"
    Behavior on background { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    // HCT Surface Elevation Hierarchy
    property color surface: "#151218"
    Behavior on surface { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceDim: "#151218"
    Behavior on surfaceDim { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceBright: "#3b383e"
    Behavior on surfaceBright { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceLowest: "#0f0d13"
    Behavior on surfaceLowest { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceLow: "#1d1a20"
    Behavior on surfaceLow { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceContainer: "#211e24"
    Behavior on surfaceContainer { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceHigh: "#2c292f"
    Behavior on surfaceHigh { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceHighest: "#36333a"
    Behavior on surfaceHighest { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color surfaceVariant: "#49454f"
    Behavior on surfaceVariant { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }

    property color primary: "#bcc3ff"
    Behavior on primary { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color textOnPrimary: "#242b61"
    Behavior on textOnPrimary { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color textOnSurface: "#e4e1e9"
    Behavior on textOnSurface { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color textOnSurfaceVariant: "#c7c5d0"
    Behavior on textOnSurfaceVariant { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color outline: "#90909a"
    Behavior on outline { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color outlineVariant: "#46464f"
    Behavior on outlineVariant { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }
    property color error: "#ffb4ab"
    Behavior on error { enabled: root._themeLoaded; ColorAnimation { duration: root.animColorTransition; easing.type: Easing.OutCubic } }

    // ── Liquid Crystal Decoupled Engines (Shell vs Terminal) ──
    // 1. Twili Shell Engine (Canvas, Notch Geometry & Scrim)
    property bool shellLiquidEnabled: true
    property real shellLiquidOpacity: 0.75   // Range 0.45 to 1.00 (Default: 75% - Calibrated Liquid Glass)
    property real shellCrystalIntensity: 0.22 // Range 0.04 to 0.35; 1px specular crystal border highlight

    // 2. Terminal Engine (Kitty Translucency - All other apps 100% solid)
    property bool terminalLiquidEnabled: true
    property real terminalLiquidOpacity: 0.88 // Range 0.70 to 1.00 (Default: 88% - Legible)

    // Backward compatibility aliases
    property alias windowsLiquidEnabled: root.terminalLiquidEnabled
    property alias windowActiveOpacity: root.terminalLiquidOpacity
    property alias windowInactiveOpacity: root.terminalLiquidOpacity
    property real windowBlurVibrancy: 0.60
    property alias glassEnabled: root.shellLiquidEnabled
    property alias acrylicOpacity: root.shellLiquidOpacity
    property alias crystalIntensity: root.shellCrystalIntensity

    // ── Semantic Dynamic Island tokens (WCAG AA/AAA guaranteed) ──────────
    // Derived from un-animated _targetSurface so isDark flips once per mode change
    readonly property bool isDark: {
        var lum = 0.2126 * root._targetSurface.r + 0.7152 * root._targetSurface.g + 0.0722 * root._targetSurface.b;
        return lum < 0.5;
    }

    onIsDarkChanged: root.applyTerminalLiquid()

    // Re-apply Kitty opacity right after hyprctl reload restores static window_rules.lua values
    property var _hyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event && event.name === "configreloaded") {
                root.applyTerminalLiquid();
            }
        }
    }

    property real wallpaperLuma: -1.0 // 0..1 from current.json (37.4); <0 means unavailable

    readonly property real darkLumaMinOpacity: {
        if (!root.isDark || root.wallpaperLuma < 0 || root.wallpaperLuma <= 0.35) return 0.0;
        if (root.wallpaperLuma >= 0.70) return 0.90;
        var t = (root.wallpaperLuma - 0.35) / (0.70 - 0.35);
        return 0.75 + t * (0.90 - 0.75);
    }

    readonly property real effectiveShellOpacity: {
        if (!root.shellLiquidEnabled) return 1.0;
        return root.isDark
            ? Math.max(root.darkLumaMinOpacity, root.shellLiquidOpacity)
            : Math.max(0.92, root.shellLiquidOpacity);
    }

    readonly property bool darkLumaOpacityBoostActive:
        root.isDark && root.shellLiquidEnabled && root.darkLumaMinOpacity > root.shellLiquidOpacity + 0.005

    readonly property color islandSurface: {
        var base = root.surfaceContainer;
        return Qt.rgba(base.r, base.g, base.b, root.effectiveShellOpacity);
    }

    readonly property color islandSurfaceBorder: {
        if (!root.shellLiquidEnabled) {
            return isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.08) : Qt.rgba(0.0, 0.0, 0.0, 0.08);
        }
        // White crystal edge in light mode so glass reads as frosted glass; surface tint separates on white
        return isDark
            ? Qt.rgba(1.0, 1.0, 1.0, root.shellCrystalIntensity)
            : Qt.rgba(1.0, 1.0, 1.0, Math.min(0.88, 0.45 + root.shellCrystalIntensity));
    }

    readonly property color textPrimary: root.textOnSurface
    readonly property color textSecondary: root.textOnSurfaceVariant
    readonly property color textMuted: root.isDark
        ? Qt.rgba(root.textOnSurfaceVariant.r, root.textOnSurfaceVariant.g, root.textOnSurfaceVariant.b, 0.85)
        : root.textOnSurfaceVariant
    readonly property color itemHover: isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.07) : Qt.rgba(0.0, 0.0, 0.0, 0.05)
    readonly property color itemSelected: isDark ? Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.22) : Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.16)
    readonly property color accent: root.primary

    // Brain_Shell semantic palette compatibility aliases
    readonly property color active: root.primary
    readonly property color text: root.textPrimary
    readonly property color subtext: root.textSecondary
    readonly property color border: root.islandSurfaceBorder
    readonly property color buttonActiveText: root.textOnPrimary
    readonly property color cardBorderHover: root.accent
    readonly property int animDuration: animDurationNormal
    readonly property int networkPopupWidth: 420
    readonly property int notificationsWidth: 400
    readonly property int notificationToastWidth: 333

    // ── Pill & Morph Geometry & Glass Tokens ─────────────────
    readonly property real pillHeight: 32
    readonly property real pillRadius: 16
    readonly property color glassBackground: islandSurface
    readonly property color glassBorderColor: islandSurfaceBorder
    readonly property int glassBorderWidth: 1

    // ── Brain_Shell Chassis & Metrics Tokens ─────────────────
    readonly property int notchHeight: 40
    readonly property int exclusionGap: 34
    readonly property int notchPadding: 16
    readonly property int notchHorizontalPadding: 20
    readonly property int notchVerticalPadding: 10
    readonly property int spacing: 10
    readonly property int cornerRadius: 17
    readonly property int radiusS: 6
    readonly property int radiusM: 10
    readonly property int radiusL: 14
    readonly property int notchRadius: 15
    readonly property int borderWidth: 6
    readonly property real borderStroke: 1.0

    readonly property int lNotchMinWidth: 180
    readonly property int lNotchMaxWidth: 360
    readonly property int cNotchMinWidth: 300
    readonly property int cNotchMaxWidth: 360
    readonly property int rNotchMinWidth: 180
    readonly property int rNotchMaxWidth: 360

    readonly property int dashboardWidth: 900
    readonly property int dashboardHeight: 520

    // Brain_Shell Glass & Surface roles mapped to Matugen
    readonly property color barBackground: islandSurface
    readonly property color barBorderColor: islandSurfaceBorder
    readonly property color cardBackground: {
        var base = root.surfaceHigh;
        if (!root.shellLiquidEnabled) {
            return isDark ? Qt.rgba(base.r, base.g, base.b, 0.95) : Qt.rgba(base.r, base.g, base.b, 0.98);
        }
        return isDark
            ? Qt.rgba(base.r + (1.0 - base.r) * 0.06, base.g + (1.0 - base.g) * 0.06, base.b + (1.0 - base.b) * 0.06, 0.64)
            : Qt.rgba(base.r * 0.95, base.g * 0.95, base.b * 0.95, 0.78);
    }
    readonly property color cardBorder: {
        if (!root.glassEnabled) {
            return isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.08) : Qt.rgba(0.0, 0.0, 0.0, 0.08);
        }
        return isDark ? Qt.rgba(1.0, 1.0, 1.0, root.crystalIntensity * 0.65) : Qt.rgba(0.0, 0.0, 0.0, root.crystalIntensity * 0.5);
    }
    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string fontIcons: "Symbols Nerd Font"
    readonly property string fontDisplay: ConfigService.uiFontFamily || "sans-serif"
    readonly property string fontMono: ConfigService.monoFontFamily || "monospace"

    // ── Typography Scale Tokens (4.1) ────────────────────────
    readonly property int fsCaption: 11
    readonly property int fsLabel: 12
    readonly property int fsBody: 13
    readonly property int fsTitle: 15
    readonly property int fsHeading: 20
    readonly property int animSpatial: animDurationSpatial
    readonly property int animFast: animDurationFast
    readonly property int animNormal: animDurationNormal

    // ── Kinematic & Animation Tokens (Calibrated from end4-pC & Caelestia) ─
    readonly property bool reduceMotion: ConfigService.reduceMotion
    readonly property int animDurationFast: reduceMotion ? 0 : 120
    readonly property int animDurationNormal: reduceMotion ? 0 : 220
    readonly property int animDurationSpatial: reduceMotion ? 0 : 350
    readonly property int animDurationSlow: reduceMotion ? 0 : 450
    readonly property int animColorTransition: reduceMotion ? 0 : 400

    // Bezier Curves (Cubic Bezier Spline control points for Easing.BezierSpline)
    readonly property var curveFastSpatial: [0.42, 1.67, 0.21, 0.90, 1.0, 1.0]
    readonly property var curveDefaultSpatial: [0.38, 1.21, 0.22, 1.00, 1.0, 1.0]
    readonly property var curveSlowSpatial: [0.39, 1.29, 0.35, 0.98, 1.0, 1.0]
    readonly property var curveEffects: [0.34, 0.80, 0.34, 1.00, 1.0, 1.0]
    readonly property var curveAccel: [0.30, 0.00, 0.80, 0.15, 1.0, 1.0]
    readonly property var curveDecel: [0.05, 0.70, 0.10, 1.00, 1.0, 1.0]

    // ── Active Theme State & Metadata ────────────────────────
    property string activeMode: "dark"
    property string modeOverride: "auto"
    property string activePreset: "auto"
    property string activeStyle: "auto"
    property string wallpaperPath: ""
    property var paletteModesMap: ({})

    readonly property bool isFixedPaletteActive: root.activePreset !== "" && root.activePreset !== "auto"
    readonly property var activePaletteModes: {
        if (!root.isFixedPaletteActive) return ["dark", "light"];
        var m = root.paletteModesMap[root.activePreset];
        return Array.isArray(m) && m.length > 0 ? m : ["dark", "light"];
    }
    readonly property string singlePaletteMode: (root.isFixedPaletteActive && root.activePaletteModes.length === 1)
        ? root.activePaletteModes[0]
        : ""

    function supportsColorMode(mode) {
        if (!root.isFixedPaletteActive) return true;
        var modes = root.activePaletteModes;
        if (modes.length === 1) {
            return mode === modes[0];
        }
        return mode === "dark" || mode === "light" || mode === "auto";
    }

    function updatePaletteModes(arr) {
        if (!Array.isArray(arr)) return;
        var map = {};
        for (var i = 0; i < arr.length; i++) {
            var p = arr[i];
            if (p && p.id && Array.isArray(p.modes)) map[p.id] = p.modes;
        }
        root.paletteModesMap = map;
    }

    onActivePresetChanged: {
        if (root.isFixedPaletteActive && !root.paletteModesMap[root.activePreset]) {
            paletteModesProc.running = false;
            paletteModesProc.running = true;
        }
    }

    property var _paletteModesProc: Process {
        id: paletteModesProc
        command: ["twili", "theme", "palettes", "--json"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim();
                if (!raw) return;
                try { root.updatePaletteModes(JSON.parse(raw)); } catch (e) {}
            }
        }
    }

    // ── Shared Sharp Wallpaper Source (HomeHeroCard & AppsView) ──
    readonly property string _homeDir: Quickshell.env("HOME") || ""
    readonly property string _cacheDir: Quickshell.env("XDG_CACHE_HOME") || (_homeDir ? (_homeDir + "/.cache") : "")
    property string sharpWallpaperSource: _computeSharpWallpaperPath()

    function _computeSharpWallpaperPath() {
        var p = root.wallpaperPath || "";
        if (p !== "" && !/\.(mp4|webm|mkv|gif)$/i.test(p)) return "file://" + p;
        return root._cacheDir ? ("file://" + root._cacheDir + "/twili/lock_wallpaper.png") : "";
    }

    function reloadSharpWallpaper() {
        root.sharpWallpaperSource = "";
        Qt.callLater(function() {
            root.sharpWallpaperSource = root._computeSharpWallpaperPath();
        });
    }

    onWallpaperPathChanged: root.reloadSharpWallpaper()

    // ── Global Shell Settings ────────────────────────────────
    property bool screenLocked: false

    // ── File watcher (inotify event-driven) ───────────────────
    property var _themeFile: FileView {
        id: themeFile
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/theme/current.json"
        watchChanges: true
        onLoaded: {
            root.parseTheme(themeFile.text());
        }
        onFileChanged: reload()
    }

    function parseTheme(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            var data = JSON.parse(raw);
            if (data.mode) root.activeMode = data.mode;
            if (data.mode_override !== undefined) root.modeOverride = data.mode_override || "auto";
            if (data.preset) root.activePreset = data.preset;
            root.activeStyle = (data.style && data.style.length > 0) ? data.style : "auto";
            if (data.wallpaper_path) root.wallpaperPath = data.wallpaper_path;

            var c = data.colors || {};
            if (typeof data.wallpaper_luma === "number" && isFinite(data.wallpaper_luma)) {
                root.wallpaperLuma = Math.max(0.0, Math.min(1.0, data.wallpaper_luma));
            } else {
                root.wallpaperLuma = -1.0;
            }
            if (c.surface) root._targetSurface = c.surface;
            if (c.background && root.background != Qt.color(c.background)) root.background = c.background;
            if (c.surface && root.surface != Qt.color(c.surface)) root.surface = c.surface;
            if (c.surface_dim && root.surfaceDim != Qt.color(c.surface_dim)) root.surfaceDim = c.surface_dim;
            if (c.surface_bright && root.surfaceBright != Qt.color(c.surface_bright)) root.surfaceBright = c.surface_bright;
            if (c.surface_container_lowest && root.surfaceLowest != Qt.color(c.surface_container_lowest)) root.surfaceLowest = c.surface_container_lowest;
            if (c.surface_container_low && root.surfaceLow != Qt.color(c.surface_container_low)) root.surfaceLow = c.surface_container_low;
            if (c.surface_container && root.surfaceContainer != Qt.color(c.surface_container)) root.surfaceContainer = c.surface_container;
            if (c.surface_container_high && root.surfaceHigh != Qt.color(c.surface_container_high)) root.surfaceHigh = c.surface_container_high;
            if (c.surface_container_highest && root.surfaceHighest != Qt.color(c.surface_container_highest)) root.surfaceHighest = c.surface_container_highest;
            if (c.surface_variant && root.surfaceVariant != Qt.color(c.surface_variant)) root.surfaceVariant = c.surface_variant;
            if (c.primary && root.primary != Qt.color(c.primary)) root.primary = c.primary;
            if (c.on_primary && root.textOnPrimary != Qt.color(c.on_primary)) root.textOnPrimary = c.on_primary;
            if (c.on_surface && root.textOnSurface != Qt.color(c.on_surface)) root.textOnSurface = c.on_surface;
            if (c.on_surface_variant && root.textOnSurfaceVariant != Qt.color(c.on_surface_variant)) root.textOnSurfaceVariant = c.on_surface_variant;
            if (c.outline && root.outline != Qt.color(c.outline)) root.outline = c.outline;
            if (c.outline_variant && root.outlineVariant != Qt.color(c.outline_variant)) root.outlineVariant = c.outline_variant;
            if (c.error && root.error != Qt.color(c.error)) root.error = c.error;

            if (!root._themeLoaded) {
                root._themeLoaded = true;
                root.applyTerminalLiquid();
            }
        } catch (e) {
            console.warn("Theme.qml: Error parsing current.json:", e);
        }
    }

    // ── Glass / Acrylic / Crystal Mutators & Persistence ─────
    // ── Liquid Crystal Decoupled Mutators & Persistence ─────
    function setShellLiquidEnabled(enabled) {
        root.shellLiquidEnabled = Boolean(enabled);
        root.saveLiquidSettings();
    }

    function setShellLiquidOpacity(val) {
        root.shellLiquidOpacity = Math.max(0.45, Math.min(1.00, Math.round(val * 100) / 100));
        root.saveLiquidSettings();
    }

    function setShellCrystalIntensity(val) {
        root.shellCrystalIntensity = Math.max(0.04, Math.min(0.35, Math.round(val * 100) / 100));
        root.saveLiquidSettings();
    }

    function applyTerminalLiquid() {
        // 1. All regular applications remain solid 100% opaque
        var globalCmd = "hl.config({ decoration = { active_opacity = 1.0, inactive_opacity = 1.0, blur = { enabled = true, vibrancy = 0.60 } } })";
        Quickshell.execDetached(["hyprctl", "repl", globalCmd]);

        // 2. Window rule targeting specifically Kitty terminal (>= 0.92 active/inactive in light mode)
        var activeOp = 1.0;
        var inactiveOp = 1.0;
        if (root.terminalLiquidEnabled) {
            if (root.isDark) {
                activeOp = root.terminalLiquidOpacity;
                inactiveOp = Math.max(0.60, Math.round((root.terminalLiquidOpacity - 0.08) * 100) / 100);
            } else {
                activeOp = Math.max(0.92, root.terminalLiquidOpacity);
                inactiveOp = activeOp;
            }
        }
        var ruleCmd = "hl.window_rule({ match = { class = '^(kitty)$' }, opacity = '" + activeOp.toFixed(2) + " " + inactiveOp.toFixed(2) + "' })";
        Quickshell.execDetached(["hyprctl", "repl", ruleCmd]);
    }

    function setTerminalLiquidEnabled(enabled) {
        root.terminalLiquidEnabled = Boolean(enabled);
        root.applyTerminalLiquid();
        root.saveLiquidSettings();
    }

    function setTerminalLiquidOpacity(val) {
        root.terminalLiquidOpacity = Math.max(0.70, Math.min(1.00, Math.round(val * 100) / 100));
        root.applyTerminalLiquid();
        root.saveLiquidSettings();
    }

    // Compatibility aliases
    function applyWindowsLiquid() { applyTerminalLiquid(); }
    function setWindowsLiquidEnabled(enabled) { setTerminalLiquidEnabled(enabled); }
    function setWindowActiveOpacity(val) { setTerminalLiquidOpacity(val); }
    function setWindowInactiveOpacity(val) { setTerminalLiquidOpacity(val); }
    function setWindowBlurVibrancy(val) { applyTerminalLiquid(); }
    function setGlassEnabled(enabled) { setShellLiquidEnabled(enabled); }
    function setAcrylicOpacity(val) { setShellLiquidOpacity(val); }
    function setCrystalIntensity(val) { setShellCrystalIntensity(val); }

    readonly property string liquidConfigPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/liquid_settings.json"

    property var _liquidConfigFile: FileView {
        id: liquidConfigFile
        path: root.liquidConfigPath
        printErrors: false
        watchChanges: true
        onLoaded: root.parseLiquidConfig(liquidConfigFile.text())
        onFileChanged: {
            reload();
            root.parseLiquidConfig(liquidConfigFile.text());
        }
    }

    function parseLiquidConfig(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            var data = JSON.parse(raw);
            if (data.shell) {
                if (data.shell.enabled !== undefined) root.shellLiquidEnabled = Boolean(data.shell.enabled);
                if (data.shell.opacity !== undefined) root.shellLiquidOpacity = Number(data.shell.opacity);
                if (data.shell.crystal !== undefined) root.shellCrystalIntensity = Number(data.shell.crystal);
            }
            var termData = data.terminal || data.windows;
            if (termData) {
                if (termData.enabled !== undefined) root.terminalLiquidEnabled = Boolean(termData.enabled);
                if (termData.opacity !== undefined) root.terminalLiquidOpacity = Number(termData.opacity);
                else if (termData.active_opacity !== undefined) root.terminalLiquidOpacity = Number(termData.active_opacity);
            }
            root.applyTerminalLiquid();
        } catch (e) {
            console.warn("Theme.qml: Error parsing liquid_settings.json:", e);
        }
    }

    property string _pendingLiquidJson: ""

    property var _saveLiquidProcess: Process {
        id: saveLiquidProcess
        command: [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"",
            "--",
            root.liquidConfigPath
        ]
        stdinEnabled: true
        running: false
        onRunningChanged: {
            if (running) {
                write(root._pendingLiquidJson);
                stdinEnabled = false;
            }
        }
    }

    function saveLiquidSettings() {
        var data = {
            "shell": {
                "enabled": root.shellLiquidEnabled,
                "opacity": root.shellLiquidOpacity,
                "crystal": root.shellCrystalIntensity
            },
            "terminal": {
                "enabled": root.terminalLiquidEnabled,
                "opacity": root.terminalLiquidOpacity
            }
        };
        root._pendingLiquidJson = JSON.stringify(data, null, 2);
        saveLiquidProcess.running = false;
        saveLiquidProcess.stdinEnabled = true;
        saveLiquidProcess.running = true;
    }

    Component.onCompleted: {
        root.applyWindowsLiquid();
        if (!liquidConfigFile.text()) {
            root.saveLiquidSettings();
        }
    }

    function cleanAppName(rawClass, rawTitle, rawAppId) {
        var cls = (rawClass || "").trim();
        var title = (rawTitle || "").trim();
        var appId = (rawAppId || "").trim();

        // 1. Caso especial: Wine / Proton / Lutris runners
        if (cls === "steam_app_default" || cls.indexOf("steam_app_") === 0 || cls === "wine" || cls.toLowerCase().indexOf("wine") !== -1) {
            if (title.length > 0) {
                // Si el título contiene " - ElAmigos" o sufijos comunes, limpiarlo
                var cleanT = title.replace(/\s*-\s*ElAmigos.*$/i, "").trim();
                // Si empieza por "Instalar - " o "Setup - ", extraer el nombre del juego
                cleanT = cleanT.replace(/^(Instalar|Setup|Installing)\s*-\s*/i, "").trim();
                if (cleanT.length > 0) return cleanT;
            }
            return "Juego / Runner";
        }

        // 2. Clases inversas tipo org.gnome.Nautilus, net.lutris.Lutris
        var candidate = cls || appId;
        if (candidate.indexOf(".") !== -1) {
            var parts = candidate.split(".");
            var lastPart = parts[parts.length - 1];
            if (lastPart && lastPart.length > 0) {
                candidate = lastPart;
            }
        }

        // 3. Si sigue vacío, usar el título
        if (!candidate || candidate.length === 0 || candidate.toLowerCase() === "app") {
            if (title.length > 0) {
                var dashIdx = title.lastIndexOf(" — ");
                if (dashIdx === -1) dashIdx = title.lastIndexOf(" - ");
                if (dashIdx !== -1) {
                    var right = title.substring(dashIdx + 3).trim();
                    if (right.length > 0) return right;
                }
                return title;
            }
            return "app";
        }

        // 4. Mapeos conocidos para presentación limpia
        var map = {
            "kitty": "kitty",
            "zen": "Zen Browser",
            "zen-alpha": "Zen Browser",
            "zen-beta": "Zen Browser",
            "firefox": "Firefox",
            "code": "VS Code",
            "codium": "VSCodium",
            "lutris": "Lutris",
            "Lutris": "Lutris",
            "steam": "Steam",
            "spotify": "Spotify",
            "discord": "Discord",
            "vesktop": "Vesktop",
            "telegramdesktop": "Telegram",
            "org.telegram.desktop": "Telegram",
            "thunar": "Thunar",
            "dolphin": "Dolphin",
            "pavucontrol": "Volumen"
        };

        if (map[candidate]) return map[candidate];
        if (map[candidate.toLowerCase()]) return map[candidate.toLowerCase()];

        // Capitalizar primera letra si viene en minúsculas puras
        if (/^[a-z]/.test(candidate)) {
            return candidate.charAt(0).toUpperCase() + candidate.slice(1);
        }

        return candidate;
    }
}
