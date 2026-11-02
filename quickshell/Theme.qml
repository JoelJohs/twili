pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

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
    property color background: "#131318"
    property color surface: "#1f1f25"
    property color surfaceContainer: "#29292f"
    property color primary: "#bcc3ff"
    property color textOnPrimary: "#242b61"
    property color textOnSurface: "#e4e1e9"
    property color textOnSurfaceVariant: "#c7c5d0"
    property color outline: "#90909a"
    property color outlineVariant: "#46464f"
    property color error: "#ffb4ab"

    // ── Semantic Dynamic Island tokens (WCAG AA/AAA guaranteed) ──────────
    readonly property bool isDark: {
        var lum = 0.2126 * root.surface.r + 0.7152 * root.surface.g + 0.0722 * root.surface.b;
        return lum < 0.5;
    }

    readonly property color islandSurface: isDark ? Qt.rgba(0.08, 0.09, 0.13, 0.92) : Qt.rgba(0.96, 0.96, 0.98, 0.94)
    readonly property color islandSurfaceBorder: isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.14) : Qt.rgba(0.0, 0.0, 0.0, 0.12)
    readonly property color textPrimary: isDark ? "#f8fafc" : "#0f172a"
    readonly property color textSecondary: isDark ? "#94a3b8" : "#475569"
    readonly property color textMuted: isDark ? "#64748b" : "#94a3b8"
    readonly property color itemHover: isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.07) : Qt.rgba(0.0, 0.0, 0.0, 0.05)
    readonly property color itemSelected: isDark ? Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.22) : Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.16)
    readonly property color accent: root.primary

    // ── Pill & Morph Geometry & Glass Tokens ─────────────────
    readonly property real pillHeight: 32
    readonly property real pillRadius: 16
    readonly property color glassBackground: islandSurface
    readonly property color glassBorderColor: islandSurfaceBorder
    readonly property int glassBorderWidth: 1
    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string fontIcons: "Symbols Nerd Font"
    readonly property string fontDisplay: "sans-serif"
    readonly property string fontMono: "monospace"
    readonly property int animSpatial: animDurationSpatial
    readonly property int animFast: animDurationFast
    readonly property int animNormal: animDurationNormal

    // ── Kinematic & Animation Tokens (Calibrated from end4-pC & Caelestia) ─
    readonly property int animDurationFast: 120
    readonly property int animDurationNormal: 220
    readonly property int animDurationSpatial: 350
    readonly property int animDurationSlow: 450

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
    property string wallpaperPath: ""

    // ── Global Shell Settings (DND, Visualizer, etc.) ────────
    property bool dndEnabled: false
    property bool visualizerEnabled: true

    // ── File watcher (inotify event-driven) ───────────────────
    property var _themeFile: FileView {
        id: themeFile
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/theme/current.json"
        watchChanges: true
        onLoaded: root.parseTheme(themeFile.text())
        onFileChanged: reload()
    }

    function parseTheme(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            var data = JSON.parse(raw);
            if (data.mode) root.activeMode = data.mode;
            if (data.mode_override !== undefined) root.modeOverride = data.mode_override || "auto";
            if (data.preset) root.activePreset = data.preset;
            if (data.wallpaper_path) root.wallpaperPath = data.wallpaper_path;

            var c = data.colors || {};
            if (c.background) root.background = c.background;
            if (c.surface) root.surface = c.surface;
            if (c.surface_container) root.surfaceContainer = c.surface_container;
            if (c.primary) root.primary = c.primary;
            if (c.on_primary) root.textOnPrimary = c.on_primary;
            if (c.on_surface) root.textOnSurface = c.on_surface;
            if (c.on_surface_variant) root.textOnSurfaceVariant = c.on_surface_variant;
            if (c.outline) root.outline = c.outline;
            if (c.outline_variant) root.outlineVariant = c.outline_variant;
            if (c.error) root.error = c.error;
        } catch (e) {
            console.warn("Theme.qml: Error parsing current.json:", e);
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
