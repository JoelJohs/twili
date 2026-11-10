pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - StorageMaintenancePage (ConfigView Tab 4: Datos y Sistema)
// Features:
// - Card 1: System Partitions (/ and /home via df -h) with capacity bars
//   and Twili state directory footprint (~/.local/state/twili/).
// - Card 2: Clipboard & User Cache (cliphist wipe, notifications clear,
//   thumbnails purge with safe confirmation states).
// - Card 3: Kanban Tasks Database (.bak atomic backup) and Quickshell
//   process clean restart.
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
                    text: I18n.t("cfg_storage")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    text: I18n.t("cfg_storage_subtitle")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 1: ALMACENAMIENTO DEL SISTEMA Y PARTICIONES
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: card1Col.implicitHeight + 28
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: card1Col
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
                                text: "󰋊"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("storage_system_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: I18n.t("storage_system_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        // Refresh button
                        Rectangle {
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: refreshRow.implicitWidth + 14
                            radius: 6
                            color: refreshHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                            border.color: Theme.cardBorder
                            border.width: 1

                            RowLayout {
                                id: refreshRow
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 11
                                    color: Theme.accent
                                    text: "󰑐"
                                }

                                Text {
                                    text: I18n.t("storage_refresh")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: refreshHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ConfigService.refreshStorageStats()
                            }
                        }
                    }

                    // Partition 1: Root (/)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: I18n.t("storage_root_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: ConfigService.diskRootUsage + " (" + ConfigService.diskRootPercent + "%)"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: ConfigService.diskRootPercent > 85 ? "#ff9800" : Theme.accent
                            }
                        }

                        // Progress Bar
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.10)

                            Rectangle {
                                height: parent.height
                                radius: 4
                                width: Math.max(0, Math.min(parent.width, (ConfigService.diskRootPercent / 100.0) * parent.width))
                                color: ConfigService.diskRootPercent > 85 ? "#ff9800" : Theme.accent
                                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    // Partition 2: Home (/home)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: I18n.t("storage_home_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: ConfigService.diskHomeUsage + " (" + ConfigService.diskHomePercent + "%)"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: ConfigService.diskHomePercent > 85 ? "#ff9800" : Theme.accent
                            }
                        }

                        // Progress Bar
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.10)

                            Rectangle {
                                height: parent.height
                                radius: 4
                                width: Math.max(0, Math.min(parent.width, (ConfigService.diskHomePercent / 100.0) * parent.width))
                                color: ConfigService.diskHomePercent > 85 ? "#ff9800" : Theme.accent
                                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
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

                    // Twili State Footprint
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰆼"
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            color: Theme.accent
                        }

                        Text {
                            text: I18n.t("storage_twili_label")
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            color: Theme.textPrimary
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            Layout.preferredHeight: 20
                            Layout.preferredWidth: twiliStateTxt.implicitWidth + 12
                            radius: 5
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                            border.width: 1

                            Text {
                                id: twiliStateTxt
                                anchors.centerIn: parent
                                text: ConfigService.twiliStateSize
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.accent
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 2: PORTAPAPELES Y CACHÉ DEL USUARIO
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: card2Col.implicitHeight + 28
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: card2Col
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
                                text: "󰅍"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("cache_maintenance_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: I18n.t("cache_maintenance_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }
                    }

                    // Row 1: Clipboard History
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("clipboard_history_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: (I18n.lang === "es" ? "Caché de cliphist y miniaturas: " : "Cliphist db and thumbnails cache: ") + ConfigService.clipboardCacheSize
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        // Wipe Clipboard button with confirmation
                        Rectangle {
                            id: wipeClipBtn
                            property int stateStep: 0 // 0: Normal, 1: Confirm, 2: Done
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: wipeClipTxt.implicitWidth + 24
                            radius: 7
                            color: stateStep === 1
                                ? Qt.rgba(0.9, 0.3, 0.2, 0.22)
                                : (wipeClipHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12))
                            border.color: stateStep === 1 ? "#ef4444" : Theme.accent
                            border.width: 1

                            RowLayout {
                                id: wipeClipTxt
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: wipeClipBtn.stateStep === 1 ? "#ef4444" : Theme.accent
                                    text: wipeClipBtn.stateStep === 2 ? "󰄬" : (wipeClipBtn.stateStep === 1 ? "󰀪" : "󰆴")
                                }

                                Text {
                                    text: wipeClipBtn.stateStep === 2
                                        ? I18n.t("clipboard_wiped")
                                        : (wipeClipBtn.stateStep === 1 ? (I18n.lang === "es" ? "¿Confirmar?" : "Confirm?") : I18n.t("clipboard_wipe_btn"))
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: wipeClipBtn.stateStep === 1 ? "#ef4444" : Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: wipeClipHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (wipeClipBtn.stateStep === 0) {
                                        wipeClipBtn.stateStep = 1;
                                        clipConfirmTimer.restart();
                                    } else if (wipeClipBtn.stateStep === 1) {
                                        clipConfirmTimer.stop();
                                        ConfigService.wipeClipboard();
                                        if (typeof ClipboardService !== "undefined" && typeof ClipboardService.wipe === "function") {
                                            ClipboardService.wipe();
                                        }
                                        wipeClipBtn.stateStep = 2;
                                        clipRevertTimer.restart();
                                    }
                                }
                            }

                            Timer {
                                id: clipConfirmTimer
                                interval: 3000
                                repeat: false
                                onTriggered: wipeClipBtn.stateStep = 0
                            }

                            Timer {
                                id: clipRevertTimer
                                interval: 2500
                                repeat: false
                                onTriggered: wipeClipBtn.stateStep = 0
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

                    // Row 2: Notifications History
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("notifications_history_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: ConfigService.notificationsCount + " " + (I18n.lang === "es" ? "alertas registradas" : "alerts logged")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        // Clear Notifications button
                        Rectangle {
                            id: clearNotifBtn
                            property bool done: false
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: clearNotifTxt.implicitWidth + 24
                            radius: 7
                            color: clearNotifHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            border.color: Theme.accent
                            border.width: 1

                            RowLayout {
                                id: clearNotifTxt
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.accent
                                    text: clearNotifBtn.done ? "󰄬" : "󰎟"
                                }

                                Text {
                                    text: clearNotifBtn.done ? I18n.t("notifications_cleared") : I18n.t("notifications_clear_btn")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: clearNotifHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.clearNotifications();
                                    if (typeof NotificationService !== "undefined" && typeof NotificationService.dismissAll === "function") {
                                        NotificationService.dismissAll();
                                    }
                                    clearNotifBtn.done = true;
                                    notifRevertTimer.restart();
                                }
                            }

                            Timer {
                                id: notifRevertTimer
                                interval: 2500
                                repeat: false
                                onTriggered: clearNotifBtn.done = false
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

                    // Row 3: Thumbnails Cache
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("thumbnails_cache_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: "~/.cache/thumbnails: " + ConfigService.thumbnailCacheSize
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        // Purge Thumbnails button
                        Rectangle {
                            id: purgeThumbBtn
                            property bool done: false
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: purgeThumbTxt.implicitWidth + 24
                            radius: 7
                            color: purgeThumbHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            border.color: Theme.accent
                            border.width: 1

                            RowLayout {
                                id: purgeThumbTxt
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.accent
                                    text: purgeThumbBtn.done ? "󰄬" : "󰃥"
                                }

                                Text {
                                    text: purgeThumbBtn.done ? I18n.t("thumbnails_purged") : I18n.t("thumbnails_purge_btn")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: purgeThumbHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.purgeThumbnails();
                                    purgeThumbBtn.done = true;
                                    thumbRevertTimer.restart();
                                }
                            }

                            Timer {
                                id: thumbRevertTimer
                                interval: 2500
                                repeat: false
                                onTriggered: purgeThumbBtn.done = false
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 3: BASE DE DATOS DE TAREAS Y SESIÓN DE QUICKSHELL
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: card3Col.implicitHeight + 28
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: card3Col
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
                                text: "󰓏"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("tasks_db_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: I18n.t("tasks_db_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }
                    }

                    // Row 1: Tasks Backup
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("tasks_active_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: ConfigService.tasksCount + " " + (I18n.lang === "es" ? "tareas en tasks.json" : "tasks in tasks.json")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        // Backup Tasks button
                        Rectangle {
                            id: backupTasksBtn
                            property bool done: false
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: backupTasksTxt.implicitWidth + 24
                            radius: 7
                            color: backupTasksHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            border.color: Theme.accent
                            border.width: 1

                            RowLayout {
                                id: backupTasksTxt
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.accent
                                    text: backupTasksBtn.done ? "󰄬" : "󰆓"
                                }

                                Text {
                                    text: backupTasksBtn.done ? I18n.t("tasks_backed_up") : I18n.t("tasks_backup_btn")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: backupTasksHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.backupTasks();
                                    backupTasksBtn.done = true;
                                    tasksRevertTimer.restart();
                                }
                            }

                            Timer {
                                id: tasksRevertTimer
                                interval: 2500
                                repeat: false
                                onTriggered: backupTasksBtn.done = false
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

                    // Row 2: Shell Restart Action
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: I18n.t("shell_restart_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: I18n.t("shell_restart_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            id: restartBtn
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: restartTxt.implicitWidth + 24
                            radius: 8
                            color: restartHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                            border.color: Theme.accent
                            border.width: 1

                            RowLayout {
                                id: restartTxt
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.accent
                                    text: "󰑐"
                                }

                                Text {
                                    text: I18n.t("shell_restart_btn")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: restartHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ConfigService.restartShell()
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 4: INGESTA Y OPTIMIZACIÓN DE FONDOS (RAW)
            // ══════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: card4Col.implicitHeight + 28
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: card4Col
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
