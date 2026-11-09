import QtQuick
import QtQuick.Layouts
import "../../../../"

// ============================================================
// Twili Shell - Config Placeholder Page
// Clean temporary container for upcoming stories.
// ============================================================

Rectangle {
    id: root

    property string pageTitle: ""
    property string pageIcon: "󰒓"
    property string upcomingStory: ""
    property string description: ""

    radius: 12
    color: Theme.cardBackground
    border.color: Theme.islandSurfaceBorder
    border.width: 1

    Column {
        anchors.centerIn: parent
        spacing: 12
        width: Math.min(parent.width - 40, 480)

        Rectangle {
            width: 64
            height: 64
            radius: 20
            anchors.horizontalCenter: parent.horizontalCenter
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
            border.color: Theme.accent
            border.width: 1

            Text {
                anchors.centerIn: parent
                font.family: Theme.iconFont
                font.pixelSize: 32
                color: Theme.accent
                text: root.pageIcon
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pageTitle
            font.family: Theme.fontDisplay
            font.pixelSize: 18
            font.bold: true
            color: Theme.textPrimary
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.description
            font.family: Theme.fontDisplay
            font.pixelSize: 12
            color: Theme.textMuted
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            width: parent.width
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: badgeRow.implicitWidth + 24
            height: 28
            radius: 14
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
            border.color: Theme.accent
            border.width: 1

            Row {
                id: badgeRow
                anchors.centerIn: parent
                spacing: 6
                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 12
                    color: Theme.accent
                    text: "󰑮"
                }
                Text {
                    text: root.upcomingStory
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.accent
                }
            }
        }
    }
}
