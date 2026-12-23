//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import "popups"
import "services"

// ============================================================
// Twili Shell Root
// Entrypoint for Quickshell.
// Orchestrates:
// - Píldoras Modulares y MorphOverlay (Bar.qml per screen: WlrLayer.Top, exclusionMode: ExclusionMode.Normal, exclusiveZone: 34, mask: Region, implicitHeight: isSurfaceExpanded ? 540 : 44)
// - Dynamic Island Central (DynamicIsland.qml)
// - Application Launcher (Launcher.qml)
// - Quick Settings / Control Center (QuickSettings.qml)
// - Background AC / Battery Brightness Watcher
// ============================================================

ShellRoot {
    id: root

    IpcHandler {
        target: "focus"

        function toggle(): void {
            ConfigService.toggleFocusMode();
        }

        function on(): void {
            ConfigService.focusModeActive = true;
        }

        function off(): void {
            ConfigService.focusModeActive = false;
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            lockScreenOverlay.lock();
        }

        function unlock(): void {
            lockScreenOverlay.unlock();
        }
    }

    IpcHandler {
        target: "capture"

        function toggle(): void {
            captureModalOverlay.toggle();
        }

        function open(): void {
            captureModalOverlay.open();
        }

        function close(): void {
            captureModalOverlay.close();
        }

        function stopRecording(): void {
            CaptureService.stopRecording();
        }

        function syncRecord(): void {
            CaptureService.syncRecord();
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Bar {
            required property ShellScreen modelData
            screen: modelData
            workspaceOverviewRef: workspaceOverviewOverlay
            quickSettingsRef: quickSettingsOverlay
            sessionMenuRef: sessionMenuOverlay
            dashboardRef: dashboardOverlay
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: ScreenBorder {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Dashboard {
        id: dashboardOverlay
        keybindCheatSheetRef: keybindCheatSheetOverlay
    }

    KeybindCheatSheet {
        id: keybindCheatSheetOverlay
    }

    AudioPopup {
        id: audioPopupOverlay
    }

    WallpaperDrawer {
        id: wallpaperDrawerOverlay
    }

    OverviewModal {
        id: overviewModalOverlay
    }

    DisplayModal {
        id: displayModalOverlay
    }

    CaptureModal {
        id: captureModalOverlay
    }

    WorkspaceOverview {
        id: workspaceOverviewOverlay
        dynamicIslandRef: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        launcherRef: launcherOverlay
        settingsRef: settingsOverlay
    }

    DynamicIsland {
        id: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        launcherRef: launcherOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
        settingsRef: settingsOverlay
    }

    Launcher {
        id: launcherOverlay
        dynamicIslandRef: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
        settingsRef: settingsOverlay
    }

    QuickSettings {
        id: quickSettingsOverlay
        dynamicIslandRef: dynamicIslandOverlay
        launcherRef: launcherOverlay
        notificationsRef: dynamicIslandOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
        settingsRef: settingsOverlay
    }

    SettingsWindow {
        id: settingsOverlay
        dynamicIslandRef: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        launcherRef: launcherOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
    }

    SessionModal {
        id: sessionMenuOverlay
        dynamicIslandRef: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        launcherRef: launcherOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
        settingsRef: settingsOverlay
    }

    GlyphPicker {
        id: glyphPickerOverlay
        dynamicIslandRef: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        launcherRef: launcherOverlay
    }

    LockScreen {
        id: lockScreenOverlay
    }

    // ── Clipboard History Store Watchers (wl-paste -> cliphist)
    Process {
        command: ["wl-paste", "--watch", "cliphist", "store"]
        running: true
    }

    Process {
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
        running: true
    }
}
