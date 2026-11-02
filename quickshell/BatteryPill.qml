import QtQuick
import QtQuick.Layouts
import Quickshell

// ============================================================
// Twili Shell Battery Pill (Píldora Atómica de Energía)
// - Muestra nivel de batería, estado de carga y modo cuidado.
// - Click izquierdo: Conmuta entre 80% (Modo Cuidado) y 100%.
// - Click derecho: Abre QuickSettings o panel de energía.
// ============================================================

Rectangle {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"
    property var quickSettingsRef: null

    implicitHeight: 32
    implicitWidth: contentRow.implicitWidth + 20
    radius: 16

    color: mouseArea.containsMouse ? Theme.itemHover : Theme.islandSurface
    border.color: Theme.islandSurfaceBorder
    border.width: 1

    opacity: BatteryService.isBusy ? 0.6 : 1.0
    scale: mouseArea.pressed ? 0.95 : 1.0

    Behavior on opacity {
        NumberAnimation { duration: 150 }
    }
    Behavior on scale {
        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
    }
    Behavior on color {
        ColorAnimation { duration: 150 }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        // Icono de batería
        Text {
            font.family: root.iconFont
            font.pixelSize: 14
            color: BatteryService.isCharging ? Theme.accent : (BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary)
            text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
        }

        // Porcentaje
        Text {
            text: BatteryService.batteryPercent + "%"
            font.pixelSize: 11
            font.bold: true
            color: BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary
        }

        // Indicador discreto de Modo Cuidado (80% activo)
        Rectangle {
            visible: BatteryService.isCareMode
            implicitWidth: 6
            implicitHeight: 6
            radius: 3
            color: Theme.accent
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        enabled: !BatteryService.isBusy
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: BatteryService.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor

        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                BatteryService.toggleThreshold();
            } else if (mouse.button === Qt.RightButton) {
                if (root.quickSettingsRef && typeof root.quickSettingsRef.toggle === "function") {
                    root.quickSettingsRef.toggle();
                } else {
                    Quickshell.execDetached(["quickshell", "ipc", "call", "quicksettings", "toggle"]);
                }
            }
        }
    }
}
