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
    property bool centerRevealed: false
    property bool sideRevealed: false

    Timer {
        id: centerRevealTimer
        interval: 40
        repeat: false
        onTriggered: root.centerRevealed = true
    }

    Timer {
        id: sideRevealTimer
        interval: 80
        repeat: false
        onTriggered: root.sideRevealed = true
    }

    onActiveChanged: {
        if (root.active) {
            root.centerRevealed = false;
            root.sideRevealed = false;
            centerRevealTimer.restart();
            sideRevealTimer.restart();
        } else {
            centerRevealTimer.stop();
            sideRevealTimer.stop();
            root.centerRevealed = false;
            root.sideRevealed = false;
        }
    }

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
            opacity: root.sideRevealed ? 1.0 : 0.0
            transform: Translate {
                y: root.sideRevealed ? 0 : 8
                Behavior on y { NumberAnimation { duration: root.active ? 220 : 120; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { NumberAnimation { duration: root.active ? 220 : 120; easing.type: Easing.OutCubic } }

            ProfileCard {
                Layout.fillWidth: true
                Layout.preferredHeight: 92
            }

            CalendarCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }

        // ── COLUMNA 2 (Centro): Protagonista Único (Reloj Multimodo + Player MPRIS con CAVA) ──
        HomeHeroCard {
            active: root.active
            Layout.preferredWidth: 430
            Layout.fillWidth: true
            Layout.fillHeight: true
            opacity: root.centerRevealed ? 1.0 : 0.0
            transform: Translate {
                y: root.centerRevealed ? 0 : 8
                Behavior on y { NumberAnimation { duration: root.active ? 220 : 120; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { NumberAnimation { duration: root.active ? 220 : 120; easing.type: Easing.OutCubic } }
        }

        // ── COLUMNA 3 (Derecha): Controles Rápidos Bento (Brain_Shell QuickSettings) ──
        QuickSettingsCard {
            active: root.active
            Layout.preferredWidth: 225
            Layout.minimumWidth: 225
            Layout.maximumWidth: 225
            Layout.fillWidth: false
            Layout.fillHeight: true
            opacity: root.sideRevealed ? 1.0 : 0.0
            transform: Translate {
                y: root.sideRevealed ? 0 : 8
                Behavior on y { NumberAnimation { duration: root.active ? 220 : 120; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { NumberAnimation { duration: root.active ? 220 : 120; easing.type: Easing.OutCubic } }
        }
    }
}
