import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../"
import "../../../../services"
import "rows"
import "rows/ScrollHelper.js" as ScrollHelper

// ============================================================
// Twili Shell - SystemConfigPage (Sistema)
// Language, storage & cleanup (with confirmation), wallpaper ingest,
// diagnostics, shell restart, and About / specs.
// ============================================================

Item {
    id: root

    property string doctorSummary: ""
    property string doctorDetails: ""
    property bool doctorOk: true
    property bool doctorRunning: false
    property double _doctorStartedAt: 0
    property var _pendingDoctorResult: null

    function _finishDoctor(summary: string, details: string, ok: bool): void {
        root._pendingDoctorResult = { summary: summary, details: details, ok: ok };
        var elapsed = Date.now() - root._doctorStartedAt;
        if (elapsed >= 600) {
            root._commitDoctorResult();
        } else {
            doctorMinTimer.interval = Math.max(1, 600 - elapsed);
            doctorMinTimer.restart();
        }
    }

    function _commitDoctorResult(): void {
        if (root._pendingDoctorResult) {
            root.doctorSummary = root._pendingDoctorResult.summary;
            root.doctorDetails = root._pendingDoctorResult.details;
            root.doctorOk = root._pendingDoctorResult.ok;
            root._pendingDoctorResult = null;
        }
        root.doctorRunning = false;
        if (root.doctorSummary !== "") {
            doctorScrollTimer.restart();
        }
    }

    // Wait one layout pass after doctorResultBox becomes visible so its y/height are final
    Timer {
        id: doctorScrollTimer
        interval: 30
        repeat: false
        onTriggered: ScrollHelper.ensureVisible(doctorResultBox, 20)
    }

    Timer {
        id: doctorMinTimer
        interval: 600
        repeat: false
        onTriggered: root._commitDoctorResult()
    }

    Component.onCompleted: ConfigService.refreshStorageStats()
    onVisibleChanged: if (visible) ConfigService.refreshStorageStats()

    Process {
        id: doctorProc
        command: ["twili", "doctor", "--json"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim();
                if (!raw) {
                    root._finishDoctor(
                        I18n.lang === "es" ? "Sin respuesta de twili doctor" : "No output from twili doctor",
                        "",
                        false
                    );
                    return;
                }
                try {
                    var d = JSON.parse(raw);
                    var checks = Array.isArray(d.checks) ? d.checks : [];
                    var total = d.total !== undefined ? d.total : checks.length;
                    var ok = d.ok !== undefined ? d.ok : checks.filter(function(c) { return c.is_ok; }).length;
                    var failed = checks.filter(function(c) { return !c.is_ok; });
                    if (failed.length === 0) {
                        root._finishDoctor(
                            I18n.lang === "es"
                                ? ("Todo en orden (" + ok + " de " + total + ")")
                                : ("All good (" + ok + " of " + total + ")"),
                            "",
                            true
                        );
                    } else {
                        root._finishDoctor(
                            I18n.lang === "es"
                                ? (failed.length + " comprobaciones con aviso (" + ok + " de " + total + ")")
                                : (failed.length + " checks need attention (" + ok + " of " + total + ")"),
                            failed.map(function(c) {
                                var line = (c.item || "") + ": " + (c.detail || "");
                                if (c.remediation) line += " — " + c.remediation;
                                return line;
                            }).join("\n"),
                            false
                        );
                    }
                } catch (e) {
                    root._finishDoctor(
                        I18n.lang === "es" ? "Error al leer diagnóstico" : "Failed to parse diagnostics",
                        "",
                        false
                    );
                }
            }
        }
        onExited: function(code) {
            if (root.doctorRunning && !root._pendingDoctorResult && !doctorMinTimer.running) {
                root._finishDoctor(
                    I18n.lang === "es" ? "Sin respuesta de twili doctor" : "No output from twili doctor",
                    "",
                    false
                );
            }
        }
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
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SelectRow {
                        objectName: "language"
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
                        font.pixelSize: Theme.fsLabel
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
                            Text { text: I18n.t("storage_root_label"); font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; color: Theme.textSecondary; Layout.fillWidth: true }
                            Text { text: ConfigService.diskRootUsage + " (" + ConfigService.diskRootPercent + " %)"; font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; font.bold: true; color: Theme.textPrimary }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: I18n.t("storage_home_label"); font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; color: Theme.textSecondary; Layout.fillWidth: true }
                            Text { text: ConfigService.diskHomeUsage + " (" + ConfigService.diskHomePercent + " %)"; font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; font.bold: true; color: Theme.textPrimary }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: I18n.lang === "es" ? "Estado de Twili" : "Twili state"; font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; color: Theme.textSecondary; Layout.fillWidth: true }
                            Text { text: ConfigService.twiliStateSize; font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; font.bold: true; color: Theme.textPrimary }
                        }
                    }

                    ButtonRow {
                        objectName: "wipe_clipboard"
                        label: I18n.t("clipboard_history_label")
                        description: ConfigService.clipboardCacheSize
                        buttonText: I18n.t("clipboard_wipe_btn")
                        danger: true
                        confirmRequired: true
                        doneText: I18n.t("clipboard_wiped")
                        onTriggered: {
                            ClipboardService.wipe();
                            ConfigService.wipeClipboard();
                        }
                    }

                    ButtonRow {
                        objectName: "clear_notifications"
                        label: I18n.t("notifications_history_label")
                        description: ConfigService.notificationsCount + (I18n.lang === "es" ? " guardadas" : " saved")
                        buttonText: I18n.t("notifications_clear_btn")
                        danger: true
                        confirmRequired: true
                        doneText: I18n.t("notifications_cleared")
                        onTriggered: {
                            NotificationService.dismissAll();
                            ConfigService.clearNotifications();
                        }
                    }

                    ButtonRow {
                        objectName: "purge_thumbnails"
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
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    ButtonRow {
                        objectName: "ingest_wallpapers"
                        label: I18n.t("wallpaper_ingest_title")
                        description: WallpaperService.ingestStatus || I18n.t("wallpaper_ingest_ready")
                        buttonText: WallpaperService.isIngesting ? I18n.t("wallpaper_ingest_processing") : (I18n.lang === "es" ? "Importar" : "Import")
                        busy: WallpaperService.isIngesting
                        onTriggered: WallpaperService.ingestWallpapers()
                    }

                    ButtonRow {
                        objectName: "rescan_wallpapers"
                        label: I18n.lang === "es" ? "Volver a analizar los fondos" : "Rescan wallpapers"
                        description: I18n.lang === "es" ? "Regenera el catálogo de fondos disponibles" : "Rebuilds the available wallpapers catalog"
                        buttonText: I18n.lang === "es" ? "Analizar" : "Scan"
                        doneText: I18n.lang === "es" ? "Iniciado" : "Started"
                        onTriggered: Quickshell.execDetached([
                            "bash", "-c",
                            "twili wallpaper scan && notify-send -a 'Twili' -t 1800 \"$1\" \"$2\"",
                            "_",
                            I18n.lang === "es" ? "Fondos" : "Wallpapers",
                            I18n.lang === "es" ? "Escaneo completado" : "Scan complete"
                        ])
                    }

                    ButtonRow {
                        objectName: "restart_audio"
                        label: I18n.lang === "es" ? "Reiniciar el audio" : "Restart audio"
                        description: I18n.lang === "es" ? "Reinicia PipeWire, WirePlumber y CAVA (corta el sonido un momento)" : "Restarts PipeWire, WirePlumber, and CAVA (briefly cuts sound)"
                        buttonText: I18n.lang === "es" ? "Reiniciar" : "Restart"
                        danger: true
                        confirmRequired: true
                        doneText: I18n.lang === "es" ? "Reiniciado" : "Restarted"
                        onTriggered: Quickshell.execDetached([
                            "bash", "-c",
                            "systemctl --user restart pipewire pipewire-pulse wireplumber && (pkill -x cava >/dev/null 2>&1 || true) && notify-send -a 'Twili' -t 1800 'Audio' \"$1\"",
                            "_",
                            I18n.lang === "es" ? "PipeWire y CAVA reiniciados" : "PipeWire and CAVA restarted"
                        ])
                    }

                    ButtonRow {
                        objectName: "update_twili"
                        label: I18n.lang === "es" ? "Actualizar Twili" : "Update Twili"
                        description: I18n.lang === "es"
                            ? "Descarga e instala la última versión publicada y reinicia la shell"
                            : "Downloads and installs the latest published version and restarts the shell"
                        buttonText: I18n.lang === "es" ? "Actualizar" : "Update"
                        confirmRequired: true
                        doneText: I18n.lang === "es" ? "Iniciado" : "Started"
                        onTriggered: Quickshell.execDetached([
                            "systemd-run", "--user", "--collect", "--",
                            "bash", "-c",
                            "if twili update; then notify-send -a 'Twili' -t 2200 'Twili' \"$1\"; else notify-send -a 'Twili' -u critical -t 4000 'Twili' \"$2\"; fi",
                            "_",
                            I18n.lang === "es" ? "Actualización completada" : "Update complete",
                            I18n.lang === "es" ? "Error al actualizar. Ejecuta twili update en una terminal para ver el error" : "Update failed. Run twili update in a terminal to see the error"
                        ])
                    }

                    ButtonRow {
                        objectName: "copy_logs"
                        label: I18n.lang === "es" ? "Copiar registros" : "Copy logs"
                        description: I18n.lang === "es" ? "Copia las últimas 35 líneas de la shell y del vigilante de fondos" : "Copies the last 35 lines from shell and wallpaper guard logs"
                        buttonText: I18n.lang === "es" ? "Copiar" : "Copy"
                        doneText: I18n.lang === "es" ? "Copiado" : "Copied"
                        onTriggered: Quickshell.execDetached([
                            "bash", "-c",
                            "journalctl --user -u twili-shell.service -u twili-wallpaper-guard.service -n 35 --no-pager | wl-copy && notify-send -a 'Twili' -t 1600 \"$1\" \"$2\"",
                            "_",
                            I18n.lang === "es" ? "Diagnóstico" : "Diagnostics",
                            I18n.lang === "es" ? "Logs copiados al portapapeles" : "Logs copied to clipboard"
                        ])
                    }

                    ButtonRow {
                        objectName: "diagnostics"
                        label: I18n.lang === "es" ? "Diagnóstico del sistema" : "System diagnostics"
                        description: I18n.lang === "es" ? "Comprueba servicios, rutas y dependencias de Twili" : "Checks Twili services, paths, and dependencies"
                        buttonText: root.doctorRunning ? (I18n.lang === "es" ? "Comprobando…" : "Checking…") : (I18n.lang === "es" ? "Ejecutar" : "Run")
                        busy: root.doctorRunning
                        onTriggered: {
                            root.doctorRunning = true;
                            root.doctorSummary = "";
                            root.doctorDetails = "";
                            root._pendingDoctorResult = null;
                            root._doctorStartedAt = Date.now();
                            doctorMinTimer.stop();
                            doctorProc.running = false;
                            doctorProc.running = true;
                        }
                    }

                    ColumnLayout {
                        id: doctorResultBox
                        objectName: "diagnostics_result"
                        visible: root.doctorSummary !== ""
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Layout.topMargin: 4
                        Layout.bottomMargin: 4
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: root.doctorOk ? "󰄬" : "󰀦"
                                font.family: Theme.iconFont
                                font.pixelSize: 15
                                color: root.doctorOk ? Theme.accent : Theme.error
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.doctorSummary
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsLabel
                                font.bold: true
                                color: root.doctorOk ? Theme.accent : Theme.error
                                wrapMode: Text.WordWrap
                            }
                        }

                        Text {
                            visible: root.doctorDetails !== ""
                            Layout.fillWidth: true
                            text: root.doctorDetails
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsCaption
                            color: Theme.textSecondary
                            wrapMode: Text.WordWrap
                        }
                    }

                    ButtonRow {
                        objectName: "restart_shell"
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
                        font.pixelSize: Theme.fsLabel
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
                                Text { text: modelData.k; font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; color: Theme.textSecondary }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.v; font.family: Theme.fontDisplay; font.pixelSize: Theme.fsCaption; font.bold: true; color: Theme.textPrimary; elide: Text.ElideRight; Layout.maximumWidth: 360 }
                            }
                        }
                    }

                    ButtonRow {
                        objectName: "about_specs"
                        label: I18n.t("specs_title")
                        buttonText: I18n.t("copy_specs_btn")
                        doneText: I18n.t("specs_copied")
                        onTriggered: ConfigService.copySystemSpecs()
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        text: I18n.lang === "es"
                            ? "Inspirado en Brain_Shell, end4-pC, Caelestia y Noctalia."
                            : "Inspired by Brain_Shell, end4-pC, Caelestia & Noctalia."
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
}
