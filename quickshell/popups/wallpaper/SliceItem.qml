import QtQuick
import QtQuick.Layouts
import "../../services"

// ============================================================
// Twili Shell - SliceItem (Oblique 13° Accordion Wallpaper Delegate)
// Pure vertex-transformed parallelogram slice (Zero-FBO architecture).
// Smooth accordion expansion on hover without GPU memory bloat.
// ============================================================

Item {
    id: root

    required property var modelData
    property bool isSelected: false

    signal clicked()
    signal doubleClicked()

    readonly property bool isHovered: mouseArea.containsMouse
    readonly property bool isExpanded: isHovered || isSelected

    width: isExpanded ? 320 : 115
    height: 280

    Layout.preferredWidth: width
    Layout.preferredHeight: height
    Layout.fillHeight: true

    Behavior on width {
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    // ── Oblique 13° Shear Transformation (Pure Hardware Vertex Pipeline) ──
    transform: Matrix4x4 {
        property real angleRad: 13 * Math.PI / 180
        matrix: Qt.matrix4x4(
            1, -Math.tan(angleRad), 0, 0,
            0,  1,                  0, 0,
            0,  0,                  1, 0,
            0,  0,                  0, 1
        )
    }

    // ── Slanted Card Container with Rounded Clipping ─────────
    Rectangle {
        id: cardBody
        anchors.fill: parent
        radius: 12
        clip: true
        color: "#16161d"
        border.width: root.isSelected ? 2 : 1
        border.color: root.isSelected
            ? Theme.primary
            : (root.isHovered ? Qt.rgba(1.0, 1.0, 1.0, 0.28) : Theme.islandSurfaceBorder)

        Behavior on border.color {
            ColorAnimation { duration: 160 }
        }

        // ── Counter-Transformed Inner Container (Keeps Image Undistorted) ──
        Item {
            anchors.centerIn: parent
            width: cardBody.width + 90
            height: cardBody.height

            transform: Matrix4x4 {
                property real angleRad: 13 * Math.PI / 180
                matrix: Qt.matrix4x4(
                    1,  Math.tan(angleRad), 0, 0,
                    0,  1,                 0, 0,
                    0,  0,                 1, 0,
                    0,  0,                 0, 1
                )
            }

            Rectangle {
                anchors.fill: parent
                color: "#131318"
            }

            Image {
                id: thumbImg
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                source: (root.modelData && root.modelData.thumb) ? ("file://" + root.modelData.thumb) : ""

                // Dimmed overlay when not hovered or selected
                Rectangle {
                    anchors.fill: parent
                    color: "#000000"
                    opacity: root.isExpanded ? 0.05 : 0.35
                    Behavior on opacity {
                        NumberAnimation { duration: 200 }
                    }
                }
            }
        }

        // ── Top Badge (Video Indicator) ──────────────────────
        Rectangle {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 10
            anchors.rightMargin: 12
            visible: root.modelData && root.modelData.type === "video"
            height: 22
            width: videoLabel.implicitWidth + 14
            radius: 11
            color: Qt.rgba(0.0, 0.0, 0.0, 0.72)
            border.width: 1
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)

            Text {
                id: videoLabel
                anchors.centerIn: parent
                text: "▶ VIDEO"
                color: "#ffffff"
                font.family: Theme.fontDisplay
                font.pixelSize: 10
                font.bold: true
            }
        }

        // ── Bottom Metadata Drawer (Revealed on Hover/Expand) ─
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 64
            visible: root.isExpanded
            opacity: root.isExpanded ? 1.0 : 0.0
            color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.88)

            Behavior on opacity {
                NumberAnimation { duration: 180 }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4

                // Wallpaper Name
                Text {
                    Layout.fillWidth: true
                    text: (root.modelData && root.modelData.name) ? root.modelData.name : ""
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }

                // Scheme & Mode Badges
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Dominant Color Dot
                    Rectangle {
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        radius: 4
                        color: (root.modelData && root.modelData.dominantColor) ? root.modelData.dominantColor : Theme.primary
                    }

                    // Mode Badge
                    Text {
                        text: (root.modelData && root.modelData.suggestedMode) ? root.modelData.suggestedMode.toUpperCase() : "DARK"
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }

                    // Scheme Badge
                    Text {
                        Layout.fillWidth: true
                        text: (root.modelData && root.modelData.suggestedScheme) ? root.modelData.suggestedScheme.replace("scheme-", "") : ""
                        color: Theme.primary
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // ── Mouse & Interaction Area ─────────────────────────────
    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onWheel: wheel => {
            wheel.accepted = false;
        }

        onClicked: {
            root.clicked();
        }

        onDoubleClicked: {
            root.doubleClicked();
        }
    }
}
