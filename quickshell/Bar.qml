import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// ============================================================
// Twili Shell Bar Window
// Layer-shell panel anchored to the top of the screen.
// Features:
// - Fixed height of 36px with exclusiveZone: 36 (offsets windows)
// - Transparent container with input mask restricted only to
//   interactive pills (Workspaces and Clock), allowing click-through.
// - Zero polling timers.
// ============================================================

PanelWindow {
    id: root

    required property ShellScreen screen

    WlrLayershell.namespace: "twili:bar"
    WlrLayershell.layer: WlrLayer.Top

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 36
    exclusiveZone: 36
    color: "transparent"

    mask: Region {
        item: wsWidget
        Region {
            item: clockWidget
        }
    }

    Item {
        id: barArea
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: 4
        anchors.bottomMargin: 4

        Workspaces {
            id: wsWidget
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            screen: root.screen
        }

        Clock {
            id: clockWidget
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
