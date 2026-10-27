import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell Root
// Entrypoint for Quickshell.
// Orchestrates:
// - Tríptico de Píldoras (Bar.qml per screen)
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
        }
    }

    WorkspaceOverview {
        id: workspaceOverviewOverlay
        dynamicIslandRef: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        launcherRef: launcherOverlay
    }

    DynamicIsland {
        id: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        launcherRef: launcherOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
    }

    Launcher {
        id: launcherOverlay
        dynamicIslandRef: dynamicIslandOverlay
        quickSettingsRef: quickSettingsOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
    }

    QuickSettings {
        id: quickSettingsOverlay
        dynamicIslandRef: dynamicIslandOverlay
        launcherRef: launcherOverlay
        notificationsRef: dynamicIslandOverlay
        workspaceOverviewRef: workspaceOverviewOverlay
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
