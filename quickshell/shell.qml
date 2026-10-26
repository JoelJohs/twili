import QtQuick
import Quickshell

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
}
