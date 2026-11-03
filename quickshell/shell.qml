import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell Root
// Entrypoint for Quickshell.
// Orchestrates:
// - Píldoras Modulares y MorphOverlay (Bar.qml per screen: WlrLayer.Top, exclusionMode: ExclusionMode.Normal, exclusiveZone: 44, mask: Region, implicitHeight: isSurfaceExpanded ? 540 : 44)
// - Dynamic Island Central (DynamicIsland.qml)
// - Application Launcher (Launcher.qml)
// - Quick Settings / Control Center (QuickSettings.qml)
// - Background AC / Battery Brightness Watcher
// ============================================================

ShellRoot {
    id: root

    Variants {
        model: Quickshell.screens

        delegate: Bar {
            required property ShellScreen modelData
            screen: modelData
            workspaceOverviewRef: workspaceOverviewOverlay
            quickSettingsRef: quickSettingsOverlay
            sessionMenuRef: sessionMenuOverlay
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: AudioVisualizer {
            required property ShellScreen modelData
            screen: modelData
        }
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

    SessionMenu {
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

    // ── Automatic AC / Battery Brightness Watcher ─────────────
    Process {
        id: brightnessWatcher
        command: [
            (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/hypr/binds/brightness.sh",
            "watch"
        ]
        running: true
    }
}
