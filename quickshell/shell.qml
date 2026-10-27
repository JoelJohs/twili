import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell Root
// Entrypoint for Quickshell. Spawns Bar per connected screen.
// ============================================================

ShellRoot {
    id: root

    Variants {
        model: Quickshell.screens

        delegate: Bar {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    OSD {
        id: osdOverlay
    }

    Notifications {
        id: notificationOverlay
    }

    Launcher {
        id: launcherOverlay
    }

    QuickSettings {
        id: quickSettingsOverlay
        notificationsRef: notificationOverlay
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
