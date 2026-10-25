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
}
