import QtQuick
import ".."

// ============================================================
// Twili Shell - Switch Component
// Modern animated pill toggle switch for services and settings.
// ============================================================

Item {
    id: root

    property bool checked: false
    property bool enabled: true
    signal toggled(bool nextState)

    implicitWidth: 42
    implicitHeight: 24

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked
               ? Theme.active
               : (hov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.10))
        border.color: root.checked
                      ? Theme.active
                      : Qt.rgba(1, 1, 1, 0.20)
        border.width: 1
        opacity: root.enabled ? 1.0 : 0.4

        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }

        // Thumb
        Rectangle {
            id: thumb
            width: parent.height - 6
            height: parent.height - 6
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? (track.width - width - 3) : 3
            color: root.checked ? Theme.background : Qt.rgba(1, 1, 1, 0.85)

            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 140 } }
        }
    }

    HoverHandler {
        id: hov
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.toggled(!root.checked);
        }
    }
}
