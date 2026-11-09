import QtQuick
import QtQuick.Controls
import ".."

// ============================================================
// Twili Shell - PopupPage (Brain_Shell Reusable Scrollable Page)
// Consistent vertical padding and smooth scrollbar for popup tabs.
// ============================================================

Item {
    id: root

    default property alias content: contentCol.data

    property int padH: 6
    property int padV: 8

    clip: true

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + root.padV * 2
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ScrollBar.vertical: ScrollBar {
            policy: (contentCol.implicitHeight + root.padV * 2 > flick.height)
                        ? ScrollBar.AlwaysOn
                        : ScrollBar.AlwaysOff
            contentItem: Rectangle {
                implicitWidth: 3
                implicitHeight: 40
                radius: 1.5
                color: Qt.rgba(1, 1, 1, 0.25)
            }
            background: Item {}
        }

        Column {
            id: contentCol
            x: root.padH
            y: root.padV
            width: parent.width - root.padH * 2
            spacing: 6
        }
    }
}
