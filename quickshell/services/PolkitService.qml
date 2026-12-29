pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Polkit
import ".."

// ============================================================
// Twili Shell - PolkitService (41.1)
// Native Quickshell PolkitAgent singleton.
// Security: no IPC handlers, no password properties, no logging of secrets.
// If another agent (e.g. KDE) is already registered, isRegistered is false
// and the shell stays completely silent.
// ============================================================
Singleton {
    id: root

    property var _agent: PolkitAgent {
        id: polkitAgent
        path: "/org/twili/PolkitAgent"
    }

    readonly property bool isRegistered: polkitAgent.isRegistered
    readonly property var flow: polkitAgent.flow
    readonly property bool active: polkitAgent.isActive && polkitAgent.flow !== null && !ShellState.screenLocked

    onActiveChanged: {
        if (root.active) {
            Popups.closeAll();
        }
    }

    // Priority guard: no other popup may cover an active authorization prompt
    Connections {
        target: Popups
        function onActiveChanged() {
            if (root.active && Popups.active !== "") {
                Popups.closeAll();
            }
        }
    }
}
