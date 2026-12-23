pragma Singleton
import QtQuick
import "."

// ============================================================
// Twili Shell - Popups Singleton
// Centralized state manager for all slide-out drawers and OSDs
// ============================================================

QtObject {
    id: root

    // Única fuente de verdad del panel/modal activo:
    // "", "dashboard", "control", "notifications", "miniplayer", "session",
    // "quicksettings", "settings", "wallpaper", "overview", "display",
    // "capture", "glyph", "audio", "launcher", "workspace"
    property string active: ""
    property string activeScreen: ""

    signal dashboardRequested(string tab, bool toggleMode)
    signal toastRequested(string icon, string title, string message)

    // Estados derivados de solo lectura (sin duplicar estado mutable)
    readonly property bool audioOpen: active === "audio"
    readonly property bool networkOpen: active === "control"
    readonly property bool controlOpen: active === "control"
    readonly property bool batteryOpen: active === "control"
    readonly property bool notificationsOpen: active === "notifications"
    readonly property bool miniPlayerOpen: active === "miniplayer"
    readonly property bool sessionOpen: active === "session"
    readonly property bool dashboardOpen: active === "dashboard"
    readonly property bool wallpaperOpen: active === "wallpaper"
    readonly property bool quickOpen: active === "quicksettings"
    readonly property bool settingsOpen: active === "settings"
    readonly property bool clipboardOpen: active === "notifications"
    readonly property bool overviewOpen: active === "overview"
    readonly property bool displayOpen: active === "display"
    readonly property bool captureOpen: active === "capture"
    readonly property bool glyphOpen: active === "glyph"

    // Per-popup active page keys
    property string audioPage: "output"
    property string networkPage: "wifi"
    property string dashboardPage: "home"

    // Hover triggers
    property bool audioTriggerHovered: false
    property bool networkTriggerHovered: false
    property bool quickTriggerHovered: false

    // Universal timings
    property int slideDuration: Theme.animDuration
    property int hoverCloseDelay: Theme.animDuration + 200

    function open(name: string, screenName): void {
        activeScreen = screenName ? String(screenName) : "";
        active = name || "";
    }

    function toggle(name: string, screenName): void {
        var targetScreen = screenName ? String(screenName) : "";
        if (active === name && (!targetScreen || activeScreen === targetScreen)) {
            closeAll();
        } else {
            open(name, targetScreen);
        }
    }

    function close(name): void {
        if (!name || active === name) {
            closeAll();
        }
    }

    function openDashboard(tab: string, toggleMode: bool): void {
        dashboardRequested(tab || "", Boolean(toggleMode));
    }

    function closeAll(): void {
        active = "";
        activeScreen = "";
    }
}
