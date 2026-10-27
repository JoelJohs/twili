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
                id: wsPill
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isActive: wsId === root.activeWorkspaceId

                readonly property var wsObj: {
                    if (!Hyprland.workspaces || !Hyprland.workspaces.values) return null;
                    return Hyprland.workspaces.values.find(w => w.id === wsPill.wsId);
                }
                readonly property bool hasWindows: wsObj ? (wsObj.windows > 0) : false

                // Workspaces 1-5 fijos; 6-9 se muestran solo si estan activos o tienen ventanas
                visible: (wsId <= 5) || isActive || hasWindows

                implicitWidth: isActive ? 32 : (hasWindows ? 26 : 22)
                implicitHeight: 24
                radius: 8

                color: isActive
                    ? Theme.accent
                    : (wsBtnMouse.containsMouse
                        ? Theme.itemHover
                        : (hasWindows ? Theme.itemHover : "transparent"))

                border.color: isActive ? Theme.accent : Theme.islandSurfaceBorder
                border.width: 1

                Layout.alignment: Qt.AlignVCenter

                Behavior on implicitWidth {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on color {
                    ColorAnimation { duration: 150 }
                }

                Text {
                    anchors.centerIn: parent
                    text: wsButton.wsId.toString()
                    font.pixelSize: 11
                    font.bold: wsButton.isActive
                    color: wsButton.isActive
                        ? Theme.textOnPrimary
                        : (wsButton.hasWindows ? Theme.textPrimary : Theme.textMuted)
                }

                MouseArea {
                    id: wsBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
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
