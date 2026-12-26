import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../"
import "../../../../services"
import "rows"

// ============================================================
// Twili Shell - SystemConfigPage (Sistema)
// Language, storage & cleanup (with confirmation), wallpaper ingest,
// diagnostics, shell restart, and About / specs.
// ============================================================

Item {
    id: root

    property string doctorSummary: ""
    property bool doctorRunning: false

    Component.onCompleted: ConfigService.refreshStorageStats()
    onVisibleChanged: if (visible) ConfigService.refreshStorageStats()

    Process {
        id: doctorProc
        command: ["twili", "doctor"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.doctorRunning = false;
                var lines = text.trim().split("\n").filter(function(l) { return l.trim().length > 0; });
                root.doctorSummary = lines.length > 0 ? lines.slice(-3).join(" · ") : (I18n.lang === "es" ? "Sin incidencias" : "No issues found");
            }
        }
        onExited: root.doctorRunning = false
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: 12

            // ── 1. Language ──────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: langCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: langCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.t("language")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accent
                    }

                    SelectRow {
                        label: I18n.lang === "es" ? "Idioma de la interfaz" : "Interface language"
                        currentValue: ConfigService.language
                        options: [
                            { value: "es", label: I18n.t("lang_es") },
                            { value: "en", label: I18n.t("lang_en") }
                        ]
                        onSelected: function(v) { ConfigService.language = v; }
                    }
                }
            }

            // ── 2. Storage & Cleanup ─────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: storCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: storCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 4

                    Text {
                        Layout.leftMargin: 10
                        text: I18n.lang === "es" ? "Espacio y limpieza" : "Storage & cleanup"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accent
                    }

                    // Disk summary
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: I18n.t("storage_root_label"); font.family: Theme.fontDisplay; font.pixelSize: 11; color: Theme.textSecondary; Layout.fillWidth: true }
                            Text { text: ConfigService.diskRootUsage + " (" + ConfigService.diskRootPercent + " %)"; font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: I18n.t("storage_home_label"); font.family: Theme.fontDisplay; font.pixelSize: 11; color: Theme.textSecondary; Layout.fillWidth: true }
                            Text { text: ConfigService.diskHomeUsage + " (" + ConfigService.diskHomePercent + " %)"; font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: I18n.lang === "es" ? "Estado de Twili" : "Twili state"; font.family: Theme.fontDisplay; font.pixelSize: 11; color: Theme.textSecondary; Layout.fillWidth: true }
                            Text { text: ConfigService.twiliStateSize; font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                        }
                    }

                    ButtonRow {
                        label: I18n.t("clipboard_history_label")
                        description: ConfigService.clipboardCacheSize
                        buttonText: I18n.t("clipboard_wipe_btn")
                        danger: true
                        confirmRequired: true
                        doneText: I18n.t("clipboard_wiped")
                        onTriggered: ConfigService.wipeClipboard()
                    }

                    ButtonRow {
                        label: I18n.t("notifications_history_label")
                        description: ConfigService.notificationsCount + (I18n.lang === "es" ? " guardadas" : " saved")
                        buttonText: I18n.t("notifications_clear_btn")
                        danger: true
                        confirmRequired: true
                        doneText: I18n.t("notifications_cleared")
                        onTriggered: ConfigService.clearNotifications()
                    }

                    ButtonRow {
                        label: I18n.t("thumbnails_cache_label")
                        description: ConfigService.thumbnailCacheSize
                        buttonText: I18n.t("thumbnails_purge_btn")
                        danger: true
                        confirmRequired: true
                        doneText: I18n.t("thumbnails_purged")
                        onTriggered: ConfigService.purgeThumbnails()
                    }
                }
            }

            // ── 3. Wallpapers, Diagnostics & Shell Restart ───────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: maintCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: maintCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Mantenimiento" : "Maintenance"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accent
                    }

                    ButtonRow {
                        label: I18n.t("wallpaper_ingest_title")
                        description: WallpaperService.ingestStatus || I18n.t("wallpaper_ingest_ready")
                        buttonText: WallpaperService.isIngesting ? I18n.t("wallpaper_ingest_processing") : (I18n.lang === "es" ? "Importar" : "Import")
                        busy: WallpaperService.isIngesting
                        onTriggered: WallpaperService.ingestWallpapers()
                    }

                    ButtonRow {
                        label: I18n.lang === "es" ? "Diagnóstico del sistema" : "System diagnostics"
                        description: root.doctorSummary !== "" ? root.doctorSummary : (I18n.lang === "es" ? "Comprueba servicios, rutas y dependencias de Twili" : "Checks Twili services, paths, and dependencies")
                        buttonText: root.doctorRunning ? (I18n.lang === "es" ? "Comprobando…" : "Checking…") : (I18n.lang === "es" ? "Ejecutar" : "Run")
                        busy: root.doctorRunning
                        onTriggered: {
                            root.doctorRunning = true;
                            doctorProc.running = false;
                            doctorProc.running = true;
                        }
                    }

                    ButtonRow {
                        label: I18n.t("shell_restart_label")
                        description: I18n.t("shell_restart_desc")
                        buttonText: I18n.lang === "es" ? "Reiniciar" : "Restart"
                        confirmRequired: true
                        onTriggered: ConfigService.restartShell()
                    }
                }
            }

            // ── 4. About Twili ───────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: aboutCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: aboutCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 6

                    Text {
                        Layout.leftMargin: 10
                        text: I18n.t("cfg_about")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accent
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        spacing: 3

                        Repeater {
                            model: [
                                { k: I18n.t("twili_version"), v: ConfigService.twiliVersion + " (" + ConfigService.qtQuickshellVersion + ")" },
                                { k: I18n.t("spec_os"),         v: ConfigService.systemDistro + " · " + ConfigService.linuxKernel },
                                { k: I18n.t("spec_compositor"), v: "Hyprland " + ConfigService.hyprlandVersion },
                                { k: I18n.t("spec_cpu"),        v: ConfigService.systemCpu },
                                { k: I18n.t("spec_gpu"),        v: ConfigService.systemGpu },
                                { k: I18n.t("spec_ram"),        v: ConfigService.systemRam }
                            ]

                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 8
                                Text { text: modelData.k; font.family: Theme.fontDisplay; font.pixelSize: 11; color: Theme.textSecondary }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.v; font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary; elide: Text.ElideRight; Layout.maximumWidth: 360 }
                            }
                        }
                    }

                    ButtonRow {
                        label: I18n.t("specs_title")
                        buttonText: I18n.t("copy_specs_btn")
                        doneText: I18n.t("specs_copied")
                        onTriggered: ConfigService.copySystemSpecs()
                    }
                }
            }
        }
    }
}
