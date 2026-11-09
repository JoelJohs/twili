import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// ============================================================
// Twili Shell - Modular Battery Popup (Dynamic Island Architecture)
// Connected directly to BatteryService (UPower / Care Mode 80%).
// Features:
// - Detailed health, charging state, and energy flow (Watts).
// - Time estimation: Faltante para carga máxima / Duración restante.
// - High-contrast visual toggle & button for Modo Cuidado (80%).
// - Clean typography with strictly isolated icon fonts (no square glyphs).
// ============================================================

Rectangle {
    id: root

    property bool isOpen: false
    signal closeRequested()

    width: 320
    implicitHeight: col.implicitHeight + 24
    color: "transparent"
    border.width: 0

    visible: isOpen

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // ── 1. Header (Click to collapse island) ────────────────
        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    text: "󰂄"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.accent
                }

                Text {
                    text: "Batería y Energía"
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

        // ── 2. Battery Main Status Card ─────────────────────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 68
            radius: 12
            color: BatteryService.isCharging ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12) : Theme.itemHover
            border.color: BatteryService.isCharging ? Theme.primary : Theme.islandSurfaceBorder
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                Text {
                    text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                    font.family: Theme.iconFont
                    font.pixelSize: 28
                    color: BatteryService.isCharging ? Theme.accent : (BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        spacing: 8
                        Text {
                            text: BatteryService.batteryPercent + "%"
                            font.family: Theme.fontMono
                            font.pixelSize: 18
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        // Badge de estado
                        Rectangle {
                            implicitHeight: 18
                            implicitWidth: badgeRow.implicitWidth + 10
                            radius: 9
                            color: BatteryService.isCharging ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.20) : Qt.rgba(1.0, 1.0, 1.0, 0.08)

                            RowLayout {
                                id: badgeRow
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    text: BatteryService.isCharging ? "󰂄" : "󰁹"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 10
                                    color: BatteryService.isCharging ? Theme.accent : Theme.textSecondary
                                }
                                Text {
                                    text: BatteryService.isCharging ? "Cargando" : (BatteryService.batteryPercent >= 99 ? "Completa" : "En Descarga")
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: BatteryService.isCharging ? Theme.accent : Theme.textSecondary
                                }
                            }
                        }
                    }

                    Text {
                        text: BatteryService.isCareMode ? "Límite fijado en 80% (Modo Cuidado)" : "Carga estándar hasta 100%"
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }
                }

                // Tasa de energía en Watts
                Text {
                    visible: BatteryService.changeRate !== 0
                    text: Math.abs(BatteryService.changeRate).toFixed(1) + " W"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }
        }

        // ── 3. Time Estimation Card (Faltante / Duración) ────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 50
            radius: 10
            color: Theme.itemHover
            border.color: Theme.islandSurfaceBorder
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Text {
                    text: "󱑂"
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                    color: Theme.accent
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: BatteryService.isCharging
                              ? (BatteryService.isCareMode ? "Faltante para límite de 80%:" : "Faltante para carga completa:")
                              : "Duración estimada restante:"
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }

                    Text {
                        text: BatteryService.isCharging
                              ? BatteryService.formatDuration(BatteryService.timeToFull)
                              : BatteryService.formatDuration(BatteryService.timeToEmpty)
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }
            }
        }

        // ── 4. Care Mode (80% Protection) Control Card ──────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: careCol.implicitHeight + 20
            radius: 12
            color: BatteryService.isCareMode ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.08) : Theme.itemHover
            border.color: BatteryService.isCareMode ? Theme.primary : Theme.islandSurfaceBorder
            border.width: 1

            ColumnLayout {
                id: careCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Header de sección con Badge
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰂄"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: Theme.accent
                    }

                    Text {
                        text: "Modo Cuidado (Límite 80%)"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    // Status Pill
                    Rectangle {
                        implicitHeight: 20
                        implicitWidth: careStatusText.implicitWidth + 18
                        radius: 10
                        color: BatteryService.isCareMode ? Theme.itemSelected : Qt.rgba(1.0, 1.0, 1.0, 0.06)
                        border.color: BatteryService.isCareMode ? Theme.accent : Theme.outline
                        border.width: 1

                        Text {
                            id: careStatusText
                            anchors.centerIn: parent
                            text: BatteryService.isCareMode ? "ACTIVO" : "INACTIVO"
                            font.pixelSize: 9
                            font.bold: true
                            color: BatteryService.isCareMode ? Theme.accent : Theme.textMuted
                        }
                    }
                }

                // Descripción
                Text {
                    Layout.fillWidth: true
                    text: BatteryService.isCareMode
                          ? "La carga se detiene automáticamente en 80% para evitar el desgaste químico y prolongar la vida de la batería."
                          : "La batería se cargará hasta el 100% de su capacidad total para máxima autonomía portátil."
                    font.pixelSize: 10
                    color: Theme.textSecondary
                    wrapMode: Text.WordWrap
                }

                // Botón interactivo de cambio de estado
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 8
                    color: careBtnMouse.containsMouse ? Theme.accent : Theme.surface
                    border.color: Theme.accent
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            text: BatteryService.isBusy ? "󰔟" : (BatteryService.isCareMode ? "󰁹" : "󰂄")
                            color: careBtnMouse.containsMouse ? Theme.textOnPrimary : Theme.accent
                        }

                        Text {
                            text: BatteryService.isBusy
                                  ? "Aplicando cambios..."
                                  : (BatteryService.isCareMode ? "Cargar al 100% (Desactivar límite)" : "Activar Modo Cuidado (Límite 80%)")
                            font.pixelSize: 11
                            font.bold: true
                            color: careBtnMouse.containsMouse ? Theme.textOnPrimary : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: careBtnMouse
                        anchors.fill: parent
                        hoverEnabled: !BatteryService.isBusy
                        cursorShape: BatteryService.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                        onClicked: {
                            if (!BatteryService.isBusy) {
                                BatteryService.toggleThreshold();
                            }
                        }
                    }
                }
            }
        }
    }
}
