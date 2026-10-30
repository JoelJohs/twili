import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// ============================================================
// Twili Shell Workspaces Widget
// Displays active workspace and active app name:
// "Workspace {id} | {app}" (e.g. "Workspace 1 | kitty")
// Zero dots / markers. Wheel cycles workspaces (+1 / -1).
// Connected directly to Hyprland IPC & Wayland ToplevelManager.
// Zero polling timers — reactive to compositor events.
// ============================================================

Rectangle {
    id: root

    property ShellScreen screen
    property var monitor: Hyprland.monitorFor(screen)
    property int activeWorkspaceId: (monitor && monitor.activeWorkspace) ? monitor.activeWorkspace.id : 1

    readonly property int activeWsWindowCount: {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
        var cnt = 0;
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var top = Hyprland.toplevels.values[i];
            if (top && top.workspace && top.workspace.id === root.activeWorkspaceId) {
                cnt++;
            }
        }
        return cnt;
    }

    readonly property string activeAppName: {
        if (activeWsWindowCount === 0) return "desktop";

        var hyprTop = Hyprland.activeToplevel;
        if (hyprTop) {
            if (hyprTop.workspace && hyprTop.workspace.id !== root.activeWorkspaceId) {
                return "desktop";
            }
            var cls = hyprTop.lastIpcObject ? hyprTop.lastIpcObject.class : "";
            return Theme.cleanAppName(cls, hyprTop.title, "");
        }

        var waylandTop = ToplevelManager.activeToplevel;
        if (waylandTop && waylandTop.activated) {
            return Theme.cleanAppName("", waylandTop.title, waylandTop.appId);
        }

        return "desktop";
    }

    implicitWidth: wsContent.implicitWidth + 24
    implicitHeight: 32
    radius: 16

    color: wsMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
    border.color: Theme.islandSurfaceBorder
    border.width: 1

    Behavior on implicitWidth {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    RowLayout {
        id: wsContent
        anchors.centerIn: parent
        spacing: 6

        Text {
            text: "Workspace " + root.activeWorkspaceId
            font.pixelSize: 11
            font.bold: true
            color: Theme.accent
        }

        Text {
            text: "|"
            font.pixelSize: 11
            color: Theme.textMuted
        }

        Text {
            text: root.activeAppName
            font.pixelSize: 11
            font.bold: false
            color: Theme.textPrimary
            elide: Text.ElideRight
            Layout.maximumWidth: 160
        }
    }

    MouseArea {
        id: wsMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Quickshell.execDetached(["quickshell", "ipc", "call", "workspaceoverview", "toggle"]);
        }
        onWheel: event => {
            if (event.angleDelta.y < 0) {
                if (Hyprland.usingLua) {
                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r+1" })');
                } else {
                    Hyprland.dispatch("workspace +1");
                }
            } else if (event.angleDelta.y > 0) {
                if (Hyprland.usingLua) {
                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r-1" })');
                } else {
                    Hyprland.dispatch("workspace -1");
                }
            }
        }
    }
}
