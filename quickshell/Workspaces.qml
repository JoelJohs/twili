import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

// ============================================================
// Twili Shell Workspaces Widget
// Connected directly to Hyprland IPC via Quickshell.Hyprland.
// Zero polling timers — reactive to Hyprland workspace events.
// ============================================================

Rectangle {
    id: root

    property ShellScreen screen
    property var monitor: Hyprland.monitorFor(screen)
    property int activeWorkspaceId: (monitor && monitor.activeWorkspace) ? monitor.activeWorkspace.id : 1

    implicitWidth: layout.implicitWidth + 14
    implicitHeight: 28
    radius: 14

    color: Theme.islandSurface
    border.color: Theme.islandSurfaceBorder
    border.width: 1

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: 9

            delegate: Rectangle {
                id: wsButton
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isActive: wsId === root.activeWorkspaceId

                readonly property var wsObj: {
                    if (!Hyprland.workspaces || !Hyprland.workspaces.values) return null;
                    return Hyprland.workspaces.values.find(w => w.id === wsButton.wsId);
                }
                readonly property bool hasWindows: wsObj ? (wsObj.windows > 0) : false

                // Si un workspace > 5 está vacío y no está activo, se colapsa
                visible: (wsId <= 5) || isActive || hasWindows

                implicitWidth: isActive ? 24 : (hasWindows ? 8 : 4)
                implicitHeight: isActive ? 8 : (hasWindows ? 8 : 4)
                radius: isActive ? 4 : (hasWindows ? 4 : 2)

                color: isActive
                    ? Theme.accent
                    : (hasWindows ? Theme.textPrimary : Theme.islandSurfaceBorder)

                Layout.alignment: Qt.AlignVCenter

                Behavior on implicitWidth {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on implicitHeight {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on color {
                    ColorAnimation { duration: 150 }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Hyprland.dispatch("workspace " + wsButton.wsId);
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onWheel: event => {
            if (event.angleDelta.y < 0) {
                Hyprland.dispatch("workspace +1");
            } else if (event.angleDelta.y > 0) {
                Hyprland.dispatch("workspace -1");
            }
        }
    }
}
