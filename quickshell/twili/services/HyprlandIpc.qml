pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "./hyprland_monitor_state.js" as MonitorState

QtObject {
    id: hypr

    property int activeWorkspaceId: 1
    property var occupiedWorkspaces: ({})
    property string activeMonitorName: "eDP-1"
    property var hasFullscreenByMonitor: ({})
    property bool hasFullscreen: false

    signal workspaceChanged(int workspaceId)
    signal monitorChanged(string monitorName)
    signal windowOpened(string windowInfo)
    signal windowClosed(string windowAddress)
    signal fullscreenChanged(bool hasFullscreen)
    signal monitorFullscreenChanged(string monitorName, bool hasFullscreen)

    function isFullscreenFor(screenName) {
        if (!screenName) return hypr.hasFullscreen;
        return !!hypr.hasFullscreenByMonitor[screenName];
    }

    function setFullscreenForMonitor(monName, isFs) {
        if (!monName) return;
        let cur = !!hypr.hasFullscreenByMonitor[monName];
        if (cur !== isFs) {
            let updated = Object.assign({}, hypr.hasFullscreenByMonitor);
            updated[monName] = isFs;
            hypr.hasFullscreenByMonitor = updated;
            if (monName === hypr.activeMonitorName) {
                hypr.hasFullscreen = isFs;
            }
            hypr.fullscreenChanged(isFs);
            hypr.monitorFullscreenChanged(monName, isFs);
        }
    }

    // Query active workspace
    property var _queryActive: Process {
        command: ["hyprctl", "activeworkspace", "-j"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    let parsed = JSON.parse(line);
                    if (parsed) {
                        if (parsed.id) hypr.activeWorkspaceId = parsed.id;
                        if (parsed.monitor && parsed.hasfullscreen !== undefined) {
                            hypr.setFullscreenForMonitor(parsed.monitor, !!parsed.hasfullscreen);
                        } else if (parsed.hasfullscreen !== undefined) {
                            hypr.setFullscreenForMonitor(hypr.activeMonitorName, !!parsed.hasfullscreen);
                        }
                    }
                } catch (e) {}
            }
        }
    }

    // Query all workspaces to know which ones are occupied and fullscreen state
    property var _queryWorkspaces: Process {
        command: ["hyprctl", "workspaces", "-j"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    let list = JSON.parse(line);
                    if (Array.isArray(list)) {
                        let occ = {};
                        let fsMon = {};
                        for (let i = 0; i < list.length; i++) {
                            let ws = list[i];
                            if (ws) {
                                if (ws.windows > 0) occ[ws.id] = true;
                                if (ws.hasfullscreen && ws.monitor) {
                                    fsMon[ws.monitor] = true;
                                }
                            }
                        }
                        hypr.occupiedWorkspaces = occ;
                        let allMons = Object.keys(hypr.hasFullscreenByMonitor).concat(Object.keys(fsMon));
                        let seen = {};
                        for (let k = 0; k < allMons.length; k++) {
                            let mon = allMons[k];
                            if (!seen[mon]) {
                                seen[mon] = true;
                                hypr.setFullscreenForMonitor(mon, !!fsMon[mon]);
                            }
                        }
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
                    _queryActive.exec();
                } else if (name === "focusedmon") {
                    let monName = data.split(",")[0];
                    hypr.activeMonitorName = monName;
                    hypr.hasFullscreen = hypr.isFullscreenFor(monName);
                    hypr.monitorChanged(monName);
                    _queryActive.exec();
                } else if (name === "fullscreen") {
                    let isFs = (data.trim() === "1" || data.trim() === "true");
                    hypr.setFullscreenForMonitor(hypr.activeMonitorName, isFs);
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
