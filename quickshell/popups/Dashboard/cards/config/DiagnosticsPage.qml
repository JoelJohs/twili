pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../services"

// ============================================================
// Twili Shell - DiagnosticsPage (ConfigView Tab 6)
// Strictly on-demand system health, logs, and maintenance.
// Zero background polling; no FBOs.
// ============================================================

Item {
    id: root

    property int syncedDotfiles: 0
    property int pendingDotfiles: 0
    property var serviceItems: []
    property var optionalTools: []
    property string logsText: ""
    property string actionFeedback: ""
    property bool confirmResetPending: false

    onVisibleChanged: {
        if (visible) {
            root.refreshAll();
        }
    }

    function refreshAll(): void {
        root.actionFeedback = "";
        root.logsText = "";
        root.serviceItems = [];
        root.optionalTools = [];

        deltaProc.running = false;
        deltaProc.running = true;

        servicesProc.running = false;
        servicesProc.running = true;

        toolsProc.running = false;
        toolsProc.running = true;

        logsProc.running = false;
        logsProc.running = true;
    }

    Timer {
        id: resetConfirmTimer
        interval: 4000
        repeat: false
        onTriggered: root.confirmResetPending = false
    }

    Process {
        id: deltaProc
        command: ["twili", "delta", "--json"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                const raw = data.trim();
                if (!raw.startsWith("{")) return;
                try {
                    const d = JSON.parse(raw);
                    root.syncedDotfiles = d.synced_dotfiles || 0;
                    root.pendingDotfiles = (d.missing_dotfiles || 0) + (d.divergent_dotfiles || 0);
                } catch (e) {}
            }
        }
    }

    Process {
        id: servicesProc
        command: [
            "bash", "-c",
            "for s in twili-shell.service twili-wallpaper-guard.service skwd-daemon.service; do st=$(systemctl --user is-active \"$s\" 2>/dev/null || echo inactive); echo \"$s|$st\"; done"
        ]
        running: false
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split("|");
                if (parts.length !== 2) return;
                const next = root.serviceItems.slice();
                next.push({ name: parts[0], ok: parts[1] === "active", state: parts[1] });
                root.serviceItems = next;
            }
        }
    }

    Process {
        id: toolsProc
        command: [
            "bash", "-c",
            "for pair in 'wf-recorder:wf-recorder' 'tesseract:tesseract tesseract-data-spa' 'swappy:swappy' 'playerctl:playerctl'; do bin=${pair%%:*}; pkg=${pair#*:}; if command -v \"$bin\" >/dev/null 2>&1; then echo \"$bin|1|ok\"; else echo \"$bin|0|sudo pacman -S $pkg\"; fi; done"
        ]
        running: false
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split("|");
                if (parts.length !== 3) return;
                const next = root.optionalTools.slice();
                next.push({ name: parts[0], ok: parts[1] === "1", installCmd: parts[2] });
                root.optionalTools = next;
            }
        }
    }

    Process {
        id: logsProc
        command: [
            "journalctl", "--user",
            "-u", "twili-shell.service",
            "-u", "twili-wallpaper-guard.service",
            "-n", "35", "--no-pager"
        ]
        running: false
        stdout: SplitParser {
            onRead: data => {
                root.logsText += (root.logsText.length > 0 ? "\n" : "") + data;
            }
        }
    }

    Process {
        id: maintProc
        running: false
        onRunningChanged: {
            if (!running && root.actionFeedback.length > 0) {
                root.refreshAll();
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainCol.implicitHeight + 28
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: mainCol
            width: parent.width
            spacing: 12

            // Cabecera + Botón Actualizar
            RowLayout {
                width: parent.width
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: I18n.t("cfg_diagnostics")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        text: I18n.t("cfg_diagnostics_subtitle")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    Layout.preferredWidth: refreshRow.implicitWidth + 20
                    Layout.preferredHeight: 30
                    radius: 8
                    color: refreshMouse.containsMouse ? Theme.accent : Theme.surfaceHigh
                    border.color: refreshMouse.containsMouse ? Theme.accent : Theme.cardBorder
                    border.width: 1

                    RowLayout {
                        id: refreshRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰑐"
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            color: refreshMouse.containsMouse ? Theme.textOnPrimary : Theme.textPrimary
                        }

                        Text {
                            text: "Actualizar"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: refreshMouse.containsMouse ? Theme.textOnPrimary : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refreshAll()
                    }
                }
            }

            // Tarjeta 1: Salud del Sistema (Dotfiles, Servicios, Herramientas)
            Rectangle {
                width: parent.width
                height: healthCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.surfaceHigh
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: healthCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    // Dotfiles / Symlinks
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Dotfiles / Symlinks"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            Layout.preferredWidth: dotLbl.implicitWidth + 16
                            Layout.preferredHeight: 22
                            radius: 6
                            color: root.pendingDotfiles === 0 ? Theme.surfaceLow : Theme.error

                            Text {
                                id: dotLbl
                                anchors.centerIn: parent
                                text: root.syncedDotfiles + " enlazados · " + root.pendingDotfiles + " pendientes"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: root.pendingDotfiles === 0 ? Theme.textPrimary : Theme.textOnPrimary
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.cardBorder
                    }

                    // Servicios Systemd
                    Text {
                        text: "Servicios Systemd (Usuario)"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.textSecondary
                    }

                    Repeater {
                        model: root.serviceItems
                        delegate: RowLayout {
                            id: svcRow
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: svcRow.modelData.name
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textPrimary
                                Layout.fillWidth: true
                            }

                            Text {
                                text: svcRow.modelData.state
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: svcRow.modelData.ok ? Theme.accent : Theme.error
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.cardBorder
                    }

                    // Herramientas Opcionales
                    Text {
                        text: "Herramientas Opcionales"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.textSecondary
                    }

                    Repeater {
                        model: root.optionalTools
                        delegate: RowLayout {
                            id: toolRow
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: toolRow.modelData.name
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textPrimary
                                Layout.preferredWidth: 110
                            }

                            Text {
                                text: toolRow.modelData.ok ? "detectado" : toolRow.modelData.installCmd
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: toolRow.modelData.ok ? Theme.accent : Theme.error
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            // Tarjeta 2: Visor de Logs (journalctl --user)
            Rectangle {
                width: parent.width
                height: logsCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.surfaceHigh
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: logsCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Logs Recientes (journalctl --user)"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            Layout.preferredWidth: copyLbl.implicitWidth + 16
                            Layout.preferredHeight: 24
                            radius: 6
                            color: copyMouse.containsMouse ? Theme.accent : Theme.surfaceContainer
                            border.color: Theme.cardBorder
                            border.width: 1

                            Text {
                                id: copyLbl
                                anchors.centerIn: parent
                                text: "Copiar Logs"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                font.bold: true
                                color: copyMouse.containsMouse ? Theme.textOnPrimary : Theme.textPrimary
                            }

                            MouseArea {
                                id: copyMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached([
                                        "bash", "-c",
                                        "printf '%s' " + JSON.stringify(root.logsText) + " | wl-copy && notify-send -a 'Twili' -t 1600 'Diagnóstico' 'Logs copiados al portapapeles'"
                                    ]);
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 130
                        radius: 8
                        color: Theme.surfaceLow
                        border.color: Theme.cardBorder
                        border.width: 1

                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 8
                            contentWidth: width
                            contentHeight: logTextItem.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Text {
                                id: logTextItem
                                width: parent.width
                                text: root.logsText.length > 0 ? root.logsText : "Sin registros recientes."
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }
            }

            // Tarjeta 3: Acciones Rápidas de Mantenimiento
            Rectangle {
                width: parent.width
                height: maintCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.surfaceHigh
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: maintCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Acciones de Mantenimiento"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: root.actionFeedback.length > 0
                            text: root.actionFeedback
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.accent
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: [
                                { id: "scan", label: "Re-escanear Wallpapers", danger: false },
                                { id: "sync", label: "Sincronizar Dotfiles", danger: false },
                                { id: "audio", label: "Reiniciar Audio / CAVA", danger: false },
                                { id: "sddm", label: "Sincronizar SDDM", danger: false },
                                { id: "reset", label: root.confirmResetPending ? "Confirmar Restablecer (4s)" : "Restablecer Overrides Visuales", danger: true }
                            ]

                            delegate: Rectangle {
                                id: actBtn
                                required property var modelData
                                required property int index

                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: 8
                                color: (actBtn.modelData.danger && root.confirmResetPending)
                                    ? Theme.error
                                    : (actMouse.containsMouse ? Theme.surfaceContainer : Theme.surfaceLow)
                                border.color: actBtn.modelData.danger ? Theme.error : Theme.cardBorder
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: actBtn.modelData.label
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: (actBtn.modelData.danger && root.confirmResetPending)
                                        ? Theme.textOnPrimary
                                        : (actBtn.modelData.danger ? Theme.error : Theme.textPrimary)
                                }

                                MouseArea {
                                    id: actMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const aid = actBtn.modelData.id;
                                        if (aid === "scan") {
                                            root.actionFeedback = "Escaneando wallpapers...";
                                            maintProc.command = ["bash", "-c", "twili wallpaper scan && notify-send -a 'Twili' -t 1800 'Wallpapers' 'Escaneo completado'"];
                                            maintProc.running = true;
                                        } else if (aid === "sync") {
                                            root.actionFeedback = "Sincronizando dotfiles...";
                                            maintProc.command = ["bash", "-c", "twili update && notify-send -a 'Twili' -t 1800 'Twili' 'Dotfiles sincronizados'"];
                                            maintProc.running = true;
                                        } else if (aid === "audio") {
                                            root.actionFeedback = "Reiniciando PipeWire / CAVA...";
                                            maintProc.command = ["bash", "-c", "systemctl --user restart pipewire pipewire-pulse wireplumber && (pkill -x cava >/dev/null 2>&1 || true) && notify-send -a 'Twili' -t 1800 'Audio' 'PipeWire y CAVA reiniciados'"];
                                            maintProc.running = true;
                                        } else if (aid === "sddm") {
                                            root.actionFeedback = "Sincronizando tema SDDM...";
                                            maintProc.command = [
                                                "bash", "-c",
                                                "ST=\"${XDG_STATE_HOME:-$HOME/.local/state}/twili/sddm_theme.conf\"; " +
                                                "BG=\"${XDG_CACHE_HOME:-$HOME/.cache}/twili/lock_wallpaper_blurred.png\"; " +
                                                "REPO=$(dirname $(dirname $(readlink -f \"$HOME/.config/quickshell\"))); " +
                                                "TD=\"$REPO/sddm/twili\"; " +
                                                "CMD=\"mkdir -p /usr/share/sddm/themes/twili && cp -f '$TD/Main.qml' '$TD/metadata.desktop' /usr/share/sddm/themes/twili/ && install -m 0644 '$ST' /usr/share/sddm/themes/twili/theme.conf\"; " +
                                                "[ -f \"$BG\" ] && CMD=\"$CMD && install -m 0644 '$BG' /usr/share/sddm/themes/twili/background.png\"; " +
                                                "[ -f \"$HOME/.face\" ] && CMD=\"$CMD && install -m 0644 '$HOME/.face' /usr/share/sddm/themes/twili/avatar.png\"; " +
                                                "pkexec bash -c \"$CMD\" && notify-send -a 'Twili' -t 2000 'SDDM' 'Tema y fondo sincronizados'"
                                            ];
                                            maintProc.running = true;
                                        } else if (aid === "reset") {
                                            if (!root.confirmResetPending) {
                                                root.confirmResetPending = true;
                                                resetConfirmTimer.restart();
                                            } else {
                                                root.confirmResetPending = false;
                                                resetConfirmTimer.stop();
                                                ConfigService.resetVisualOverrides();
                                                root.actionFeedback = "Overrides restablecidos";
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
    }
}
