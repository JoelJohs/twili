import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// ============================================================
// Twili Shell - Modular Battery Popup
// Connected directly to BatteryService (UPower / Care Mode).
// No 'X' button: Dismissed via outside click, pill re-click, or Esc.
// ============================================================

Rectangle {
    id: root

    property bool isOpen: false
    signal closeRequested()

    width: 280
    implicitHeight: col.implicitHeight + 24
    color: "transparent"
    border.width: 0

    visible: isOpen

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // Header (Click to collapse island)
        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    text: "󰂄  Batería y Energía"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeRequested()
            }
        }

        // Battery Status Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 64
            radius: 10
            color: BatteryService.isCharging ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12) : Theme.itemHover
            border.color: BatteryService.isCharging ? Theme.primary : Theme.outline
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Text {
                    text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                    font.family: Theme.fontIcons
                    font.pixelSize: 24
                    color: BatteryService.isCharging ? Theme.primary : (BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: BatteryService.batteryPercent + "% " + (BatteryService.isCharging ? "• Cargando" : "• Batería")
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: BatteryService.isCareMode ? "Límite 80% activo" : "Carga completa (100%)"
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }
                }
            }
        }

        // Care Mode Toggle Row
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 48
            radius: 10
            color: BatteryService.isCareMode ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.08) : Theme.itemHover

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Modo Cuidado (80%)"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: "Prolonga la vida útil de la batería"
                        font.pixelSize: 9
                        color: Theme.textSecondary
                    }
                }

                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 18
                    radius: 9
                    color: BatteryService.isCareMode ? Theme.primary : Theme.outline

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: BatteryService.isCareMode ? 16 : 2
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.background
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: BatteryService.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                        enabled: !BatteryService.isBusy
                        onClicked: BatteryService.toggleThreshold()
                    }
                }
            }
        }
    }
}
