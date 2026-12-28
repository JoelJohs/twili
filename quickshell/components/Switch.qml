import QtQuick
import ".."

// ============================================================
// Twili Shell - Switch Component
// Modern animated pill toggle switch for services and settings.
// ============================================================

Item {
    id: root

    property bool checked: false
    signal toggled(bool nextState)

    implicitWidth: 42
    implicitHeight: 24

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked
               ? Theme.active
               : Qt.rgba(Theme.outline.r, Theme.outline.g, Theme.outline.b, hov.hovered ? 0.34 : 0.22)
        border.color: root.checked
                      ? Theme.active
                      : Qt.rgba(Theme.outline.r, Theme.outline.g, Theme.outline.b, 0.55)
        border.width: 1
        opacity: root.enabled ? 1.0 : 0.4

        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

        // Thumb
        Rectangle {
            id: thumb
            width: parent.height - 6
            height: parent.height - 6
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? (track.width - width - 3) : 3
            color: root.checked
                   ? Theme.textOnPrimary
                   : (Theme.isDark ? Qt.lighter(Theme.outline, 1.4) : Qt.darker(Theme.outline, 1.3))

            Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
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
