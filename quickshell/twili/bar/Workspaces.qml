import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"

RowLayout {
    id: root
    spacing: 4

    Repeater {
        model: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

        delegate: Rectangle {
            id: wsButton
            required property int modelData

            readonly property bool isActive: HyprlandIpc.activeWorkspaceId === modelData
            readonly property bool isOccupied: HyprlandIpc.isOccupied(modelData)
            readonly property bool isHovered: mouseArea.containsMouse

            implicitWidth: isActive ? 28 : 22
            implicitHeight: 22
            radius: 6

            // Dynamic color state
            color: {
                if (isActive) return Theme.primary;
                if (isHovered) return Theme.surface_variant;
                if (isOccupied) return Theme.surface_container_high;
                return "transparent";
            }

            border.color: {
                if (isActive) return Theme.primary;
                if (isOccupied) return Theme.outline_variant;
                return "transparent";
            }
            border.width: 1

            Behavior on implicitWidth {
                NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
            }
            Behavior on color {
                ColorAnimation { duration: 150 }
            }

            Text {
                anchors.centerIn: parent
                text: "" + wsButton.modelData
                color: {
                    if (wsButton.isActive) return Theme.on_primary;
                    if (wsButton.isOccupied) return Theme.on_surface;
                    return Theme.outline;
                }
                font.pixelSize: 11
                font.bold: wsButton.isActive || wsButton.isOccupied
            }

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: HyprlandIpc.switchToWorkspace(wsButton.modelData)
            }
        }
    }
}
