import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// True while the workspace visible on `screen` has no windows (clock, waves and desktop widgets).
QtObject {
    id: root

    property ShellScreen screen: null

    onEmptyChanged: if (!empty) Theme.applyAppLiquid()

    readonly property bool empty: {
        if (!root.screen || !Hyprland.workspaces || !Hyprland.toplevels) return false;
        var mon = Hyprland.monitorFor(root.screen);
        var wsId = (mon && mon.activeWorkspace) ? mon.activeWorkspace.id : -1;
        if (wsId <= 0) return false;
        var tops = Hyprland.toplevels.values || [];
        for (var i = 0; i < tops.length; i++) {
            var top = tops[i];
            if (!top) continue;
            var ipc = top.lastIpcObject || {};
            if (ipc.hidden) continue;
            var ws = top.workspace || ipc.workspace;
            if (ws && ws.id === wsId) return false;
        }
        return true;
    }
}
