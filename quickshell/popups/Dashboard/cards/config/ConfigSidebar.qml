pragma ComponentBehavior: Bound
import QtQuick
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - ConfigSidebar (220 px)
// Brain_Shell Asymmetric Navigation Hub for Settings
// Matches the visual reference from image_0f8fe4.jpg
// ============================================================

Rectangle {
    id: root

    property int currentIndex: 0
    signal categorySelected(int index)

    width: 220
    height: parent.height
    radius: Theme.cornerRadius
    color: Theme.cardBackground
    border.color: Theme.islandSurfaceBorder
    border.width: 1

    readonly property var categories: [
        { id: "general", label: I18n.t("cfg_general"), icon: "󰒓" },
        { id: "visuals", label: I18n.t("cfg_visuals"), icon: "󰔎" },
        { id: "keybinds", label: I18n.t("cfg_keybinds"), icon: "󰌌" },
        { id: "power", label: I18n.t("cfg_power"), icon: "󰌨" },
        { id: "storage", label: I18n.t("cfg_storage"), icon: "󰗮" },
        { id: "misc", label: I18n.t("cfg_misc"), icon: "󰚢" },
        { id: "diagnostics", label: I18n.t("cfg_diagnostics"), icon: "󰒍" },
        { id: "about", label: I18n.t("cfg_about"), icon: "󰛩" }
    ]

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        Repeater {
            model: root.categories

            delegate: Rectangle {
                id: catItem
                required property var modelData
                required property int index

                width: parent.width
                height: 44
                radius: 12

                readonly property bool isSelected: root.currentIndex === catItem.index
                readonly property bool isHovered: mouseArea.containsMouse

                // Active state: Solid pill matching Brain_Shell reference
                color: isSelected
                    ? Theme.accent
                    : (isHovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10) : "transparent")

                Behavior on color { ColorAnimation { duration: 140 } }

                Row {
                    anchors {
                        left: parent.left
                        leftMargin: 14
                        right: parent.right
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: catItem.modelData.icon
                        font.family: Theme.iconFont
                        font.pixelSize: 16
                        color: catItem.isSelected ? Theme.textOnPrimary : Theme.text
                        opacity: catItem.isSelected ? 1.0 : (catItem.isHovered ? 0.95 : 0.75)
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: catItem.modelData.label
                        font.family: Theme.fontDisplay
                        font.pixelSize: 13
                        font.bold: catItem.isSelected
                        color: catItem.isSelected ? Theme.textOnPrimary : Theme.text
                        opacity: catItem.isSelected ? 1.0 : (catItem.isHovered ? 0.95 : 0.75)
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.categorySelected(catItem.index);
                    }
                }
            }
        }
    }
}
