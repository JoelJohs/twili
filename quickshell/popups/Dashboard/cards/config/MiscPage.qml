pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - MiscPage (ConfigView Tab 5: Miscelánea)
// Dedicated hub for unassigned / miscellaneous system tools
// and raw wallpaper ingestion & optimization.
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
                    text: I18n.t("cfg_misc")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    text: I18n.t("cfg_misc_subtitle")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 1: INGESTA Y OPTIMIZACIÓN DE FONDOS (RAW)
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: cardCol.implicitHeight + 28
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: cardCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    // Card Header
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
                                text: "󰸉"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("wallpaper_ingest_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: I18n.t("wallpaper_ingest_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                Layout.fillWidth: true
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

                    // Ingest Action Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: WallpaperService.isIngesting
                                    ? I18n.t("wallpaper_ingest_processing")
                                    : (WallpaperService.ingestStatus !== "" ? WallpaperService.ingestStatus : I18n.t("wallpaper_ingest_ready"))
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: WallpaperService.isIngesting ? Theme.accent : Theme.textPrimary
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Text {
                                text: "~/Pictures/raw/ 󰁔 ~/Pictures/Wallpapers/ (H.264 / 1080p VA-API)"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textMuted
                            }
                        }

                        Rectangle {
                            id: ingestBtn
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: ingestTxt.implicitWidth + 24
                            radius: 8
                            opacity: WallpaperService.isIngesting ? 0.6 : 1.0
                            color: ingestHover.containsMouse && !WallpaperService.isIngesting
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
                                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                            border.color: Theme.accent
                            border.width: 1

                            RowLayout {
                                id: ingestTxt
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.accent
                                    text: WallpaperService.isIngesting ? "󰑮" : "󰄀"
                                    RotationAnimation on rotation {
                                        running: WallpaperService.isIngesting
                                        loops: Animation.Infinite
                                        from: 0
                                        to: 360
                                        duration: 1000
                                    }
                                }

                                Text {
                                    text: WallpaperService.isIngesting
                                        ? I18n.t("wallpaper_ingest_processing")
                                        : I18n.t("wallpaper_ingest_btn")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: ingestHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: WallpaperService.isIngesting ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: {
                                    if (!WallpaperService.isIngesting) {
                                        WallpaperService.ingestWallpapers();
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
