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

    implicitWidth: layout.implicitWidth + 12
    implicitHeight: 28
    radius: 14

    color: Theme.surface
    border.color: Theme.outlineVariant
    border.width: 1

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: [1, 2, 3, 4, 5]

            delegate: Rectangle {
                id: wsButton
                required property int modelData

                readonly property bool isActive: modelData === root.activeWorkspaceId
                property bool isHovered: false

                implicitWidth: isActive ? 28 : 22
                implicitHeight: 20
                radius: 10

                color: isActive ? Theme.primary : (isHovered ? Theme.surfaceContainer : "transparent")

                Behavior on implicitWidth {
                    NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                }
                Behavior on color {
                    ColorAnimation { duration: 150 }
                }

                Text {
                    anchors.centerIn: parent
                    text: wsButton.modelData.toString()
                    color: wsButton.isActive ? Theme.textOnPrimary : Theme.textOnSurfaceVariant
                    font.pixelSize: 11
                    font.bold: wsButton.isActive
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: wsButton.isHovered = true
                    onExited: wsButton.isHovered = false
                    onClicked: {
                        Hyprland.dispatch("workspace " + wsButton.modelData);
                    }
                }
            }
        }
    }
}
