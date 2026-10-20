import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: root

    // Anchoring and layout
    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: ShellMetrics.frameThickness
        left: ShellMetrics.frameThickness
        right: ShellMetrics.frameThickness
    }

    implicitHeight: ShellMetrics.barHeight
    exclusiveZone: ShellMetrics.barHeight + ShellMetrics.frameThickness
    aboveWindows: true
    focusable: false
    color: "transparent"

    // Visual bar container
    Rectangle {
        id: barBackground
        anchors.fill: parent
        radius: ShellMetrics.barRadius
        color: Theme.surface
        border.color: Theme.outline_variant
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ShellMetrics.padding
            anchors.rightMargin: ShellMetrics.padding

            // ── Left Section: Modular future menu slot + Workspaces ──
            RowLayout {
                id: leftSection
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                spacing: ShellMetrics.spacing

                // Future menu slot (empty container ready for spec 006 without redesign)
                Item {
                    id: menuSlot
                    implicitWidth: 0
                    implicitHeight: 0
                    visible: false
                }

                Workspaces {
                    id: workspaces
                }
            }

            // ── Spacer Left ──────────────────────────────────────────
            Item {
                Layout.fillWidth: true
            }

            // ── Center Section: System Clock ─────────────────────────
            Clock {
                id: clock
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
            }

            // ── Spacer Right ─────────────────────────────────────────
            Item {
                Layout.fillWidth: true
            }

            // ── Right Section: Status Tray (WiFi, Battery, Volume) ───
            StatusTray {
                id: statusTray
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                onVolumeTriggered: {
                    console.log("[TopBar] Volume clicked");
                }
            }
        }
    }
}
