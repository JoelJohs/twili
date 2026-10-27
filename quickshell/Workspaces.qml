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

    readonly property var activeWsObj: {
        if (!Hyprland.workspaces || !Hyprland.workspaces.values) return null;
        return Hyprland.workspaces.values.find(w => w.id === root.activeWorkspaceId);
    }

    readonly property string activeAppName: {
        if (activeWsObj && activeWsObj.windows === 0) return "desktop";

        var hyprTop = Hyprland.activeToplevel;
        if (hyprTop) {
            if (hyprTop.workspace && hyprTop.workspace.id !== root.activeWorkspaceId) {
                return "desktop";
            }
            var cls = hyprTop.lastIpcObject ? hyprTop.lastIpcObject.class : "";
            if (cls && cls.length > 0) return cls;
            if (hyprTop.title && hyprTop.title.length > 0) return hyprTop.title;
        }

        var waylandTop = ToplevelManager.activeToplevel;
        if (waylandTop && waylandTop.activated) {
            var app = waylandTop.appId;
            if (app && app.length > 0) return app;
            if (waylandTop.title && waylandTop.title.length > 0) return waylandTop.title;
        }

        return "desktop";
    }

    implicitWidth: wsContent.implicitWidth + 24
    implicitHeight: 28
    radius: 14

    color: wsMouse.containsMouse ? Theme.itemHover : Theme.islandSurface
    border.color: Theme.islandSurfaceBorder
    border.width: 1

    Behavior on implicitWidth {
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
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
