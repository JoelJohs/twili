import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../../"
import "../../../services"
import "../cards"

// ============================================================
// Twili Shell - Bento HomeView (900x520 Bento Grid Layout)
// Comprises:
// - Left (215 px): ProfileCard & CalendarCard
// - Center (~430 px): DigitalClockCard Multimode & PlayerCard with CAVA
// - Right (225 px): Reserved QuickSettings & Controls container
// ============================================================

Item {
    id: root

    property bool active: false

    RowLayout {
        anchors.fill: parent
        spacing: 10

        // ── COLUMNA 1 (Izquierda): Perfil + Calendario ──
        ColumnLayout {
            Layout.preferredWidth: 215
            Layout.minimumWidth: 215
            Layout.maximumWidth: 215
            Layout.fillWidth: false
            Layout.fillHeight: true
            spacing: 10

            ProfileCard {
                Layout.fillWidth: true
                Layout.preferredHeight: 155
            }

            CalendarCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }

        // ── COLUMNA 2 (Centro): Reloj Multimodo + Player MPRIS con CAVA ──
        ColumnLayout {
            Layout.preferredWidth: 430
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            DigitalClockCard {
                Layout.fillWidth: true
                Layout.preferredHeight: 210
            }

            PlayerCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }

        // ── COLUMNA 3 (Derecha): Controles Rápidos Bento (Brain_Shell QuickSettings) ──
        QuickSettingsCard {
            active: root.active
            Layout.preferredWidth: 225
            Layout.minimumWidth: 225
            Layout.maximumWidth: 225
            Layout.fillWidth: false
            Layout.fillHeight: true
        }
    }
}
