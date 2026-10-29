import QtQuick
import QtQuick.Layouts
import Quickshell

// ============================================================
// Twili Shell Clock Widget
// Single Timer updating time string once per second (or minute).
// ============================================================

Rectangle {
    id: root

    property date currentTime: new Date()
    property string timeFormat: "hh:mm"
    property string dateFormat: "ddd d MMM"

    implicitWidth: layout.implicitWidth + 24
    implicitHeight: 28
    radius: 14

    color: Theme.surface
    border.color: Theme.outlineVariant
    border.width: 1

    Timer {
        id: clockTimer
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 8

        Text {
            text: Qt.formatDateTime(root.currentTime, root.dateFormat)
            color: Theme.textOnSurfaceVariant
            font.pixelSize: 12
            font.bold: false
        }

        Text {
            text: "•"
            color: Theme.outline
            font.pixelSize: 10
        }

        Text {
            text: Qt.formatDateTime(root.currentTime, root.timeFormat)
            color: Theme.textOnSurface
            font.pixelSize: 12
            font.bold: true
        }

        // Micro-indicador sutil de No Molestar (DND)
        Text {
            visible: Theme.dndEnabled
            font.family: "Symbols Nerd Font"
            font.pixelSize: 11
            color: Theme.accent
            text: "󰂛"
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "quicksettings", "toggle"])
    }
}
