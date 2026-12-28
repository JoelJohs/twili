import QtQuick
import QtQuick.Layouts
import "../.."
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
            duration: Theme.animNormal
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
        radius: Theme.radiusL
        clip: true
        color: Theme.surfaceContainer
        border.width: root.isSelected ? 2 : 1
        border.color: root.isSelected
            ? Theme.accent
            : (root.isExpanded
                ? Qt.tint(Theme.islandSurfaceBorder, Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45))
                : Theme.islandSurfaceBorder)

        Behavior on border.color {
            ColorAnimation { duration: Theme.animFast }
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
                color: Theme.surfaceLow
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
                        NumberAnimation { duration: Theme.animNormal }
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
            radius: height / 2
            color: Qt.rgba(0.0, 0.0, 0.0, 0.72)
            border.width: 0
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)

            Text {
                id: videoLabel
                anchors.centerIn: parent
                text: I18n.lang === "es" ? "▶ VÍDEO" : "▶ VIDEO"
                color: "#ffffff"
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                font.bold: true
            }
        }

        // ── Bottom Metadata Glass Pill (Floating Glass Card) ────────
        Rectangle {
            id: metaPill
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 10
            height: 56
            radius: Theme.radiusM
            clip: true
            visible: root.isExpanded
            opacity: root.isExpanded ? 1.0 : 0.0
            color: Qt.rgba(Theme.surfaceHigh.r, Theme.surfaceHigh.g, Theme.surfaceHigh.b, 0.85)
            border.width: 0
            border.color: Theme.cardBorder

            Behavior on opacity {
                NumberAnimation { duration: Theme.animNormal }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                spacing: 3

                // Wallpaper Name
                Text {
                    Layout.fillWidth: true
                    text: (root.modelData && root.modelData.name) ? root.modelData.name : ""
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsLabel
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                // Metadata row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Dominant Color Dot
                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: height / 2
                        color: (root.modelData && root.modelData.dominantColor) ? root.modelData.dominantColor : Theme.accent
                    }

                    // Type Badge
                    Text {
                        readonly property bool isVid: root.modelData && root.modelData.type === "video"
                        text: isVid ? "▶ VIDEO" : "󰋩 FOTO"
                        color: isVid ? Theme.accent : Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fsCaption
                        font.bold: isVid
                    }

                    // Mode suggested (Dark / Light)
                    Text {
                        text: {
                            var m = (root.modelData && root.modelData.suggestedMode) ? root.modelData.suggestedMode : "dark";
                            return m.charAt(0).toUpperCase() + m.slice(1);
                        }
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fsCaption
                    }

                    // Scheme
                    Text {
                        Layout.fillWidth: true
                        text: (root.modelData && root.modelData.suggestedScheme) ? root.modelData.suggestedScheme.replace("scheme-", "") : ""
                        color: Theme.accent
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fsCaption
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
