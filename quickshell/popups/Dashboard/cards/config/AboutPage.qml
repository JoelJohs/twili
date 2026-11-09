pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - AboutPage (ConfigView Tab 5: Acerca de Twili)
// Features:
// - Card 1: Brand Hero (Twili Core, v1.0.0 badge, Liquid Glass status, summary).
// - Card 2: Environment & Hardware Specs (Fastfetch Bento grid, copy button).
// - Card 3: Ecosystem Credits & Inspiration (Brain_Shell, end4-pC, Caelestia, Noctalia, stack).
// ============================================================

Item {
    id: root

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainCol.implicitHeight + 28
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: mainCol
            width: parent.width
            spacing: 14

            // ══════════════════════════════════════════════════════
            // SECCIÓN 0: CABECERA
            // ══════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 2

                Text {
                    text: I18n.t("cfg_about")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    text: I18n.t("cfg_about_subtitle")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 1: HERO DE MARCA Y VERSIÓN (TWILI CORE)
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: heroCol.implicitHeight + 32
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: heroCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        // Glowing Twili Icon Box
                        Rectangle {
                            Layout.preferredWidth: 64
                            Layout.preferredHeight: 64
                            radius: 16
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            border.color: Theme.accent
                            border.width: 2

                            Text {
                                anchors.centerIn: parent
                                font.family: Theme.iconFont
                                font.pixelSize: 32
                                color: Theme.accent
                                text: "󰄛"
                            }
                        }

                        // Brand & Version Details
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Twili Shell"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 20
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                // Physical Version Badge
                                Rectangle {
                                    Layout.preferredHeight: 22
                                    Layout.preferredWidth: versionTxt.implicitWidth + 14
                                    radius: 6
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                    border.color: Theme.accent
                                    border.width: 1

                                    Text {
                                        id: versionTxt
                                        anchors.centerIn: parent
                                        text: ConfigService.twiliVersion
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.accent
                                    }
                                }

                                // Active Liquid Glass Badge
                                Rectangle {
                                    Layout.preferredHeight: 22
                                    Layout.preferredWidth: liquidTxt.implicitWidth + 14
                                    radius: 6
                                    color: Theme.shellLiquidEnabled
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                        : Qt.rgba(1, 1, 1, 0.08)
                                    border.color: Theme.shellLiquidEnabled ? Theme.accent : Theme.cardBorder
                                    border.width: 1

                                    RowLayout {
                                        id: liquidTxt
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Text {
                                            font.family: Theme.iconFont
                                            font.pixelSize: 10
                                            color: Theme.shellLiquidEnabled ? Theme.accent : Theme.textSecondary
                                            text: "󰄬"
                                        }

                                        Text {
                                            text: I18n.t("liquid_active_badge")
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: Theme.shellLiquidEnabled ? Theme.textPrimary : Theme.textSecondary
                                        }
                                    }
                                }
                            }

                            Text {
                                text: I18n.t("hero_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.textSecondary
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 2: ESPECIFICACIONES DEL ENTORNO Y HARDWARE
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: specsCardCol.implicitHeight + 28
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: specsCardCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    // Header with Copy button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 7
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                            border.color: Theme.accent
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                font.family: Theme.iconFont
                                font.pixelSize: 13
                                color: Theme.accent
                                text: "󰍹"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("specs_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: I18n.t("specs_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        // Copy Specs Button
                        Rectangle {
                            id: copySpecsBtn
                            property bool copied: false
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: copySpecsTxt.implicitWidth + 20
                            radius: 6
                            color: copySpecsHover.containsMouse
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            border.color: Theme.accent
                            border.width: 1

                            RowLayout {
                                id: copySpecsTxt
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 11
                                    color: Theme.accent
                                    text: copySpecsBtn.copied ? "󰄬" : "󰆏"
                                }

                                Text {
                                    text: copySpecsBtn.copied ? I18n.t("specs_copied") : I18n.t("copy_specs_btn")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: copySpecsHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.copySystemSpecs();
                                    copySpecsBtn.copied = true;
                                    copyTimer.restart();
                                }
                            }

                            Timer {
                                id: copyTimer
                                interval: 2500
                                repeat: false
                                onTriggered: copySpecsBtn.copied = false
                            }
                        }
                    }

                    // 2-Column Fastfetch Bento Grid
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 10

                        readonly property var specsList: [
                            { icon: "󰘚", label: I18n.t("spec_cpu"), value: ConfigService.systemCpu },
                            { icon: "󰢮", label: I18n.t("spec_gpu"), value: ConfigService.systemGpu },
                            { icon: "󰍛", label: I18n.t("spec_ram"), value: ConfigService.systemRam },
                            { icon: "󰋊", label: I18n.t("spec_storage"), value: ConfigService.systemStorageFree },
                            { icon: "󰍹", label: I18n.t("spec_compositor"), value: "Hyprland " + ConfigService.hyprlandVersion },
                            { icon: "󰣇", label: I18n.t("spec_os"), value: ConfigService.systemDistro + " (" + ConfigService.linuxKernel + ")" },
                            { icon: "󰌢", label: I18n.t("spec_host"), value: ConfigService.systemHost },
                            { icon: "󰅩", label: I18n.t("spec_framework"), value: ConfigService.qtQuickshellVersion }
                        ]

                        Repeater {
                            model: parent.specsList

                            delegate: Rectangle {
                                id: specDelegate
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                radius: 8
                                color: Qt.rgba(1, 1, 1, 0.04)
                                border.color: Qt.rgba(Theme.cardBorder.r, Theme.cardBorder.g, Theme.cardBorder.b, 0.3)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Text {
                                        font.family: Theme.iconFont
                                        font.pixelSize: 15
                                        color: Theme.accent
                                        text: specDelegate.modelData.icon
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: specDelegate.modelData.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
                                            color: Theme.textSecondary
                                        }

                                        Text {
                                            text: specDelegate.modelData.value
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 3: CRÉDITOS DEL ECOSISTEMA E INSPIRACIÓN
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: creditsCardCol.implicitHeight + 28
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: creditsCardCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 7
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                            border.color: Theme.accent
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                font.family: Theme.iconFont
                                font.pixelSize: 13
                                color: Theme.accent
                                text: "󰈙"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("credits_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: I18n.t("credits_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }
                    }

                    // Shell References Grid
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        readonly property var creditsList: [
                            {
                                name: "Brain_Shell",
                                icon: "󰄛",
                                contribution: I18n.lang === "es"
                                    ? "Arquitectura base de muescas orgánicas, OSDs laterales interactivos y diseño Bento."
                                    : "Core architecture for organic notches, lateral OSDs, and Bento layout."
                            },
                            {
                                name: "end4-pC (illogical-impulse)",
                                icon: "󰒲",
                                contribution: I18n.lang === "es"
                                    ? "Pipeline de decoraciones Hyprland, gestión de reposo hypridle y sincronización FileView."
                                    : "Hyprland decoration pipeline, hypridle power management, and FileView adapters."
                            },
                            {
                                name: "Caelestia & Noctalia",
                                icon: "󰅍",
                                contribution: I18n.lang === "es"
                                    ? "Modularidad de centros de control, diseño translúcido y telemetría de sistema."
                                    : "Modular control centers, translucent surface design, and system telemetry."
                            }
                        ]

                        Repeater {
                            model: parent.creditsList

                            delegate: Rectangle {
                                id: creditDelegate
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                radius: 8
                                color: Qt.rgba(1, 1, 1, 0.04)
                                border.color: Qt.rgba(Theme.cardBorder.r, Theme.cardBorder.g, Theme.cardBorder.b, 0.3)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26
                                        radius: 6
                                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: Theme.iconFont
                                            font.pixelSize: 13
                                            color: Theme.accent
                                            text: creditDelegate.modelData.icon
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: creditDelegate.modelData.name
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }

                                        Text {
                                            text: creditDelegate.modelData.contribution
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
                                            color: Theme.textSecondary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Divider
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.cardBorder
                        opacity: 0.6
                    }

                    // Tech Stack Pill Badges
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: I18n.t("base_stack") + ":"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.textSecondary
                        }

                        Item { Layout.fillWidth: true }

                        Row {
                            spacing: 5

                            readonly property var stackPills: ["Quickshell", "Hyprland", "Matugen", "PipeWire", "WirePlumber", "NetworkManager"]

                            Repeater {
                                model: parent.stackPills

                                delegate: Rectangle {
                                    id: pillDelegate
                                    required property var modelData
                                    height: 20
                                    implicitWidth: pillTxt.implicitWidth + 12
                                    radius: 5
                                    color: Qt.rgba(1, 1, 1, 0.05)
                                    border.color: Theme.cardBorder
                                    border.width: 1

                                    Text {
                                        id: pillTxt
                                        anchors.centerIn: parent
                                        text: pillDelegate.modelData
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        color: Theme.textPrimary
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
