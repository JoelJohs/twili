import QtQuick
import QtQuick.Layouts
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

                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Text {
                    anchors.centerIn: parent
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                    color: (root.currentPage === modelData.key) ? Theme.accent : Theme.text
                    opacity: (root.currentPage === modelData.key) ? 1.0 : (vTabMouse.containsMouse ? 0.95 : 0.72)
                    text: modelData.icon || ""
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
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
        id: hRow
        visible: root.orientation === "horizontal"
        anchors.fill: parent
        spacing: 4

        readonly property int tabCount: root.model ? root.model.length : 0
        readonly property real totalContentW: {
            var sum = 0;
            for (var i = 0; i < hTabRepeater.count; i++) {
                var it = hTabRepeater.itemAt(i);
                if (it) sum += it.boldContentW;
            }
            return sum;
        }
        readonly property real extraPerTab: tabCount > 0
            ? Math.max(0, (width - Math.max(0, tabCount - 1) * spacing - totalContentW) / tabCount)
            : 0

        Repeater {
            id: hTabRepeater
            model: root.model
            delegate: Rectangle {
                id: hTabItem
                required property var modelData
                readonly property bool hasLabel: modelData.label !== undefined && modelData.label !== ""
                readonly property real boldContentW: iconTxt.implicitWidth + (hasLabel ? (4 + Math.ceil(boldMetrics.width)) : 0)

                width: boldContentW + hRow.extraPerTab
                height: parent.height
                radius: Theme.cornerRadius - 6
                color: (root.currentPage === modelData.key)
                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                       : (hTabMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                border.color: (root.currentPage === modelData.key) ? Theme.accent : "transparent"
                border.width: 1

                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                // Measure label in bold so switching tabs never shifts widths
                TextMetrics {
                    id: boldMetrics
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    font.bold: true
                    text: hTabItem.modelData.label || ""
                }

                Row {
                    id: tabContentRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        id: iconTxt
                        font.family: Theme.iconFont
                        font.pixelSize: 12
                        color: (root.currentPage === hTabItem.modelData.key) ? Theme.accent : Theme.text
                        opacity: (root.currentPage === hTabItem.modelData.key) ? 1.0 : (hTabMouse.containsMouse ? 0.95 : 0.72)
                        text: hTabItem.modelData.icon || ""
                    }

                    Text {
                        visible: hTabItem.hasLabel
                        text: hTabItem.modelData.label || ""
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        font.bold: root.currentPage === hTabItem.modelData.key
                        color: (root.currentPage === hTabItem.modelData.key) ? Theme.accent : Theme.text
                        opacity: (root.currentPage === hTabItem.modelData.key) ? 1.0 : (hTabMouse.containsMouse ? 0.95 : 0.72)
                    }
                }

                MouseArea {
                    id: hTabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.pageChanged(hTabItem.modelData.key);
                    }
                }
            }
        }
    }
}
