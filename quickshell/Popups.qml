pragma Singleton
import QtQuick
import "."

// ============================================================
// Twili Shell - Popups Singleton
// Centralized state manager for all slide-out drawers and OSDs
// ============================================================

QtObject {
    id: root

    // Per-popup open states
    property bool audioOpen: false
    property bool networkOpen: false
    property bool batteryOpen: false
    property bool notificationsOpen: false
    property bool notificationToastOpen: false
    property bool archMenuOpen: false
    property bool dashboardOpen: false
    property bool wallpaperOpen: false
    property bool quickOpen: false
    property bool clipboardOpen: false
    property bool overviewOpen: false
    property bool displayOpen: false
    property bool captureOpen: false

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

    function closeAll(): void {
        audioOpen = false;
        networkOpen = false;
        batteryOpen = false;
        notificationsOpen = false;
        notificationToastOpen = false;
        dashboardOpen = false;
        wallpaperOpen = false;
        quickOpen = false;
        clipboardOpen = false;
        overviewOpen = false;
        displayOpen = false;
        captureOpen = false;
    }
}
