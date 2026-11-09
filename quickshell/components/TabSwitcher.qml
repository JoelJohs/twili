import QtQuick
import ".."

// ============================================================
// Twili Shell - TabSwitcher (Brain_Shell Unified Tab Navigation)
// Supports horizontal (row) or vertical (column) orientations
// with animated selection indicator and mouse-wheel support.
// ============================================================

Item {
    id: root

    property var model: []
    property string currentPage: ""
    property string orientation: "horizontal" // "horizontal" | "vertical"

    signal pageChanged(string key)

    property string defaultPage: (model && model.length > 0) ? model[0].key : ""

    function reset() {
        if (defaultPage !== "") {
            root.pageChanged(defaultPage);
        }
    }

    width: orientation === "vertical" ? 40 : implicitWidth
    height: orientation === "horizontal" ? 44 : implicitHeight

    implicitWidth: orientation === "vertical" ? 40 : 0
    implicitHeight: orientation === "horizontal" ? 44 : 0

    property bool scrollBusy: false

    Timer {
        id: scrollCooldown
        interval: 250
        repeat: false
        onTriggered: root.scrollBusy = false
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (root.scrollBusy || !root.model || root.model.length === 0) return;
            root.scrollBusy = true;
            scrollCooldown.restart();
            var keys = root.model.map(m => m.key);
            var idx = keys.indexOf(root.currentPage);
            if (idx === -1) idx = 0;
            if (event.angleDelta.y < 0) {
                idx = (idx + 1) % keys.length;
            } else {
                idx = (idx - 1 + keys.length) % keys.length;
            }
            root.pageChanged(keys[idx]);
        }
    }

    // ── Layout: Vertical (Column) ─────────────────────────────
    Column {
        visible: root.orientation === "vertical"
        anchors.fill: parent
        spacing: 6

        Repeater {
            model: root.model
            delegate: Rectangle {
                id: vTabItem
                required property var modelData
                width: parent.width
                height: 38
                radius: Theme.cornerRadius - 6
                color: (root.currentPage === modelData.key)
                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                       : (vTabMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                border.color: (root.currentPage === modelData.key) ? Theme.accent : "transparent"
                border.width: 1

                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                    color: (root.currentPage === modelData.key) ? Theme.accent : Theme.text
                    opacity: (root.currentPage === modelData.key) ? 1.0 : (vTabMouse.containsMouse ? 0.95 : 0.72)
                    text: modelData.icon || ""
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                MouseArea {
                    id: vTabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.pageChanged(modelData.key);
                    }
                }
            }
        }
    }

    // ── Layout: Horizontal (Row) ──────────────────────────────
    Row {
        visible: root.orientation === "horizontal"
        anchors.fill: parent
        spacing: 6

        Repeater {
            model: root.model
            delegate: Rectangle {
                id: hTabItem
                required property var modelData
                width: (parent.width - (root.model.length - 1) * 6) / Math.max(1, root.model.length)
                height: parent.height
                radius: Theme.cornerRadius - 6
                color: (root.currentPage === modelData.key)
                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                       : (hTabMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                border.color: (root.currentPage === modelData.key) ? Theme.accent : "transparent"
                border.width: 1

                Behavior on color { ColorAnimation { duration: 120 } }

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        font.family: Theme.iconFont
                        font.pixelSize: 13
                        color: (root.currentPage === modelData.key) ? Theme.accent : Theme.text
                        opacity: (root.currentPage === modelData.key) ? 1.0 : (hTabMouse.containsMouse ? 0.95 : 0.72)
                        text: modelData.icon || ""
                    }

                    Text {
                        visible: modelData.label !== undefined && modelData.label !== ""
                        text: modelData.label || ""
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.bold: root.currentPage === modelData.key
                        color: (root.currentPage === modelData.key) ? Theme.accent : Theme.text
                        opacity: (root.currentPage === modelData.key) ? 1.0 : (hTabMouse.containsMouse ? 0.95 : 0.72)
                    }
                }

                MouseArea {
                    id: hTabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.pageChanged(modelData.key);
                    }
                }
            }
        }
    }
}
