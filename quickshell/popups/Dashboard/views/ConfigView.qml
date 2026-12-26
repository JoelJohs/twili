import QtQuick
import QtQuick.Layouts
import "../../../"
import "../cards/config"

// ============================================================
// Twili Shell - ConfigView (Registry + Lazy Loader by Page ID)
// ============================================================

Item {
    id: root

    property string activePageId: "general"

    readonly property var pages: [
        { id: "general",     icon: "󰒓", label: I18n.t("cfg_general"),     description: "", source: "../cards/config/GeneralPage.qml" },
        { id: "visuals",     icon: "󰔎", label: I18n.t("cfg_visuals"),     description: "", source: "../cards/config/VisualsPage.qml" },
        { id: "keybinds",    icon: "󰌌", label: I18n.t("cfg_keybinds"),    description: "", source: "../cards/config/KeybindsPage.qml" },
        { id: "power",       icon: "󰌨", label: I18n.t("cfg_power"),       description: "", source: "../cards/config/PowerIdlePage.qml" },
        { id: "storage",     icon: "󰗮", label: I18n.t("cfg_storage"),     description: "", source: "../cards/config/StorageMaintenancePage.qml" },
        { id: "misc",        icon: "󰚢", label: I18n.t("cfg_misc"),        description: "", source: "../cards/config/MiscPage.qml" },
        { id: "diagnostics", icon: "󰒍", label: I18n.t("cfg_diagnostics"), description: "", source: "../cards/config/DiagnosticsPage.qml" },
        { id: "about",       icon: "󰛩", label: I18n.t("cfg_about"),       description: "", source: "../cards/config/AboutPage.qml" }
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
