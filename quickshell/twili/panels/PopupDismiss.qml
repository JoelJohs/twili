import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    property var screen: null
    property bool active: false

    signal dismissRequested()

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    visible: active
    color: "transparent"
    aboveWindows: false
    focusable: active

    MouseArea {
        anchors.fill: parent
        onClicked: root.dismissRequested()
    }

    Item {
        anchors.fill: parent
        focus: root.active
        Keys.onEscapePressed: root.dismissRequested()
    }
}
