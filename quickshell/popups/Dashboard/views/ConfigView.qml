import QtQuick
import QtQuick.Layouts
import "../../../"
import "../cards/config"

// ============================================================
// Twili Shell - ConfigView (7-Page Registry + Lazy Loader by ID)
// ============================================================

Item {
    id: root

    property string activePageId: "appearance"

    readonly property var pages: [
        { id: "appearance", icon: "󰏘", label: I18n.t("cfg_page_appearance"), description: I18n.t("cfg_page_appearance_desc"), source: "../cards/config/AppearancePage.qml" },
        { id: "windows",    icon: "󱂬", label: I18n.t("cfg_page_windows"),    description: I18n.t("cfg_page_windows_desc"),    source: "../cards/config/WindowsPage.qml" },
        { id: "display",    icon: "󰍹", label: I18n.t("cfg_page_display"),    description: I18n.t("cfg_page_display_desc"),    source: "../cards/config/DisplayPage.qml" },
        { id: "energy",     icon: "󰌪", label: I18n.t("cfg_page_energy"),     description: I18n.t("cfg_page_energy_desc"),     source: "../cards/config/EnergyPage.qml" },
        { id: "lockboot",   icon: "󰌾", label: I18n.t("cfg_page_lockboot"),   description: I18n.t("cfg_page_lockboot_desc"),   source: "../cards/config/LockBootPage.qml" },
        { id: "keybinds",   icon: "󰌌", label: I18n.t("cfg_page_keybinds"),   description: I18n.t("cfg_page_keybinds_desc"),   source: "../cards/config/KeybindsPage.qml" },
        { id: "system",     icon: "󰒓", label: I18n.t("cfg_page_system"),     description: I18n.t("cfg_page_system_desc"),     source: "../cards/config/SystemConfigPage.qml" }
    ]

    readonly property string activePageSource: {
        for (var i = 0; i < root.pages.length; i++) {
            if (root.pages[i].id === root.activePageId) return root.pages[i].source;
        }
        return root.pages.length > 0 ? root.pages[0].source : "";
    }

    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 4
        spacing: 12

        ConfigSidebar {
            id: sidebar
            Layout.preferredWidth: 210
            Layout.minimumWidth: 210
            Layout.maximumWidth: 210
            Layout.fillHeight: true
            pages: root.pages
            currentPageId: root.activePageId
            onPageSelected: function(pageId) {
                root.activePageId = pageId;
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            // Only the active page is loaded; stays loaded across Dashboard tab switches
            Loader {
                id: pageLoader
                anchors.fill: parent
                source: root.activePageSource
            }
        }
    }
}
