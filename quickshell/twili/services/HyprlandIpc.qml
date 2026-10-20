pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

QtObject {
    id: hypr

    property int activeWorkspaceId: 1
    property var occupiedWorkspaces: ({})
    property string activeMonitorName: "eDP-1"

    signal workspaceChanged(int workspaceId)
    signal monitorChanged(string monitorName)
    signal windowOpened(string windowInfo)
    signal windowClosed(string windowAddress)

    // Query active workspace
    property var _queryActive: Process {
        command: ["hyprctl", "activeworkspace", "-j"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    let parsed = JSON.parse(line);
                    if (parsed && parsed.id) {
                        hypr.activeWorkspaceId = parsed.id;
                    }
                } catch (e) {}
            }
        }
    }

    // Query all workspaces to know which ones are occupied
    property var _queryWorkspaces: Process {
        command: ["hyprctl", "workspaces", "-j"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    let list = JSON.parse(line);
                    if (Array.isArray(list)) {
                        let occ = {};
                        for (let i = 0; i < list.length; i++) {
                            let ws = list[i];
                            if (ws && ws.windows > 0) {
                                occ[ws.id] = true;
                            }
                        }
                        hypr.occupiedWorkspaces = occ;
                    }
                } catch (e) {}
            }
        }
    }

    function refresh() {
        _queryActive.running = false;
        _queryActive.running = true;
        _queryWorkspaces.running = false;
        _queryWorkspaces.running = true;
    }

    function switchToWorkspace(workspaceId) {
        if (!workspaceId) return;
        Hyprland.dispatch("workspace", "" + workspaceId);
        hypr.activeWorkspaceId = workspaceId;
    }

    function isOccupied(wsId) {
        return !!hypr.occupiedWorkspaces[wsId];
    }

    Component.onCompleted: {
        refresh();

        if (Hyprland.rawEvent) {
            Hyprland.rawEvent.connect((name, data) => {
                if (name === "workspace" || name === "workspacev2") {
                    let wsId = parseInt(data.split(",")[0]);
                    if (!isNaN(wsId)) {
                        hypr.activeWorkspaceId = wsId;
                        hypr.workspaceChanged(wsId);
                    }
                } else if (name === "focusedmon") {
                    let monName = data.split(",")[0];
                    hypr.activeMonitorName = monName;
                    hypr.monitorChanged(monName);
                } else if (name === "openwindow") {
                    hypr.windowOpened(data);
                    _queryWorkspaces.exec();
                } else if (name === "closewindow") {
                    hypr.windowClosed(data);
                    _queryWorkspaces.exec();
                } else if (name === "createworkspace" || name === "destroyworkspace") {
                    _queryWorkspaces.exec();
                }
            });
        }
    }
}
