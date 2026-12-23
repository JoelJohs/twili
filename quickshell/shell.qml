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
    }

    DynamicIsland {
        id: dynamicIslandOverlay
    }

    Launcher {
        id: launcherOverlay
    }

    QuickSettings {
        id: quickSettingsOverlay
    }

    SettingsWindow {
        id: settingsOverlay
    }

    SessionModal {
        id: sessionMenuOverlay
    }

    GlyphPicker {
        id: glyphPickerOverlay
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
