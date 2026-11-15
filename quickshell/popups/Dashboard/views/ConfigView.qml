import QtQuick
import "../cards/config"

// ============================================================
// Twili Shell - Bento ConfigView (Asymmetric 220/660 px Hub)
// Dimensions: 900 x 520 px (Left Sidebar: 220 px, Right Pane: 660 px)
// Features:
// - Left Sidebar: Category navigation with Theme.accent indicator
// - Right Content: Dynamic switching between General, Visuals,
//   Keybinds, Power, Storage, and About subpages.
// ============================================================

Item {
    id: root

    property int activeCategoryIndex: 0

    Row {
        anchors.fill: parent
        anchors.topMargin: 4
        spacing: 12

        // ══════════════════════════════════════════════════════════
        // COLUMNA IZQUIERDA: ConfigSidebar (220 px)
        // ══════════════════════════════════════════════════════════
        ConfigSidebar {
            id: sidebar
            currentIndex: root.activeCategoryIndex
            onCategorySelected: function(idx) {
                root.activeCategoryIndex = idx;
            }
        }

        // ══════════════════════════════════════════════════════════
        // COLUMNA DERECHA: Área de Contenido Modular (660 px)
        // ══════════════════════════════════════════════════════════
        Item {
            width: parent.width - sidebar.width - parent.spacing
            height: parent.height
            clip: true

            // 0: General
            GeneralPage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 0
            }

            // 1: Estilo y Apariencia
            VisualsPage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 1
            }

            // 2: Atajos de Teclado
            KeybindsPage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 2
            }

            // 3: Pantalla y Energía
            PowerIdlePage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 3
            }

            // 4: Datos y Sistema
            StorageMaintenancePage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 4
            }

            // 5: Miscelánea / Misc
            MiscPage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 5
            }

            // 6: Diagnóstico y Mantenimiento
            DiagnosticsPage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 6
            }

            // 7: Acerca de Twili
            AboutPage {
                anchors.fill: parent
                visible: root.activeCategoryIndex === 7
            }
        }
    }
}
