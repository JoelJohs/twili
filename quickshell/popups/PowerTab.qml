import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../components"
import "../services"

// ============================================================
// Twili Shell - PowerTab
// Slide-out drawer page for Energy & Battery Management.
// Real-time metrics:
// - Battery level, charging state, and energy flow (Watts).
// - Battery health percentage (charge_full / charge_full_design).
// - Time estimation to full / empty.
// - ASUS Battery Care Mode toggle (80% threshold) via Twili CLI.
// ============================================================

Item {
    id: root

    readonly property bool isCharging: BatteryService.isCharging
    readonly property int pct: BatteryService.batteryPercent
    readonly property real watts: BatteryService.powerWatts > 0 ? BatteryService.powerWatts : Math.abs(BatteryService.changeRate)
    readonly property int health: BatteryService.batteryHealth
    readonly property bool isCare: BatteryService.isCareMode
    readonly property bool isBusy: BatteryService.isBusy

    Flickable {
        anchors.fill: parent
        anchors.margins: 4
        contentWidth: width
        contentHeight: powerCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: powerCol
            width: parent.width
            spacing: 14

        // ── 1. Header ─────────────────────────────────────────
        Item {
            width: parent.width
            height: 38

            Text {
                anchors {
                    left: parent.left
                    leftMargin: 2
                    verticalCenter: parent.verticalCenter
                }
                text: I18n.lang === "es" ? "Energía y Batería" : "Power & Battery"
                font.pixelSize: Theme.fsTitle
                font.weight: Font.Bold
                color: Theme.text
            }

            Row {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                spacing: 8

                // Refresh Button
                Rectangle {
                    width: 34
                    height: 34
                    radius: Theme.radiusM
                    color: rfH.hovered ? Theme.itemSelected : Theme.itemHover
                    border.color: Theme.cardBorder
                    border.width: 0
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: rfH.hovered ? Theme.active : Theme.textMuted
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    }

                    HoverHandler { id: rfH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (BatteryService._sysfsCheck) {
                                BatteryService._sysfsCheck.running = false;
                                BatteryService._sysfsCheck.running = true;
                            }
                        }
                    }
                }
            }
        }

        // ── 2. Primary Status Card ────────────────────────────
        Rectangle {
            width: parent.width
            height: 88
            radius: Theme.cornerRadius
            color: root.isCharging
                   ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.12)
                   : Theme.itemHover
            border.color: root.isCharging
                          ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.35)
                          : Theme.itemHover
            border.width: 0

            Item {
                anchors.fill: parent
                anchors.margins: 16

                Row {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 14

                    // Battery Icon
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: BatteryService.getBatteryIcon(root.pct, root.isCharging)
                        font.family: Theme.iconFont
                        font.pixelSize: 36
                        color: root.isCharging ? Theme.active : (root.pct <= 20 ? Theme.error : Theme.text)
                    }

                    // Details Column
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Row {
                            spacing: 8

                            Text {
                                text: root.pct + "%"
                                font.pixelSize: Theme.fsHeading
                                font.weight: Font.Bold
                                color: Theme.text
                            }

                            // State Badge
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 20
                                width: stateText.implicitWidth + 14
                                radius: height / 2
                                color: root.isCharging
                                       ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.22)
                                       : Theme.itemHover

                                Text {
                                    id: stateText
                                    anchors.centerIn: parent
                                    text: root.isCharging
                                          ? (I18n.lang === "es" ? "Cargando" : "Charging")
                                          : (root.pct >= 99 ? (I18n.lang === "es" ? "Completa" : "Full") : (I18n.lang === "es" ? "En descarga" : "Discharging"))
                                    font.pixelSize: Theme.fsCaption
                                    font.weight: Font.Medium
                                    color: Theme.textPrimary
                                }
                            }
                        }

                        Text {
                            text: root.isCare
                                ? (I18n.lang === "es" ? "Modo cuidado activo (tope 80 %)" : "Battery care active (80% cap)")
                                : (I18n.lang === "es" ? "Carga completa (hasta 100 %)" : "Full charge (up to 100%)")
                            font.pixelSize: Theme.fsCaption
                            color: Theme.textSecondary
                        }
                    }
                }

                // Energy Flow (Watts)
                Column {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 2

                    Text {
                        anchors.right: parent.right
                        text: root.watts > 0 ? (root.watts.toFixed(1) + " W") : "—"
                        font.pixelSize: Theme.fsTitle
                        font.weight: Font.Bold
                        color: root.isCharging ? Theme.active : Theme.text
                    }

                    Text {
                        anchors.right: parent.right
                        text: root.isCharging
                            ? (I18n.lang === "es" ? "Entrada" : "Input")
                            : (I18n.lang === "es" ? "Consumo" : "Draw")
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textMuted
                    }
                }
            }
        }

        // ── 3. Health & Estimation Row ────────────────────────
        Row {
            width: parent.width
            height: 68
            spacing: 10

            // Health Card
            Rectangle {
                width: (parent.width - 10) / 2
                height: parent.height
                radius: Theme.radiusL
                color: Theme.itemHover
                border.color: Theme.cardBorder
                border.width: 0

                Row {
                    anchors.centerIn: parent
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰂑"
                        font.family: Theme.iconFont
                        font.pixelSize: 24
                        color: root.health >= 80 ? Theme.active : (root.health >= 50 ? (Theme.isDark ? "#fbbf24" : "#9a5b00") : Theme.error)
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: root.health > 0 ? (root.health + "%") : "—"
                            font.pixelSize: Theme.fsTitle
                            font.weight: Font.Bold
                            color: Theme.text
                        }

                        Text {
                            text: I18n.lang === "es" ? "Salud batería" : "Battery health"
                            font.pixelSize: Theme.fsCaption
                            color: Theme.textSecondary
                        }
                    }
                }
            }

            // Duration / Estimation Card
            Rectangle {
                width: (parent.width - 10) / 2
                height: parent.height
                radius: Theme.radiusL
                color: Theme.itemHover
                border.color: Theme.cardBorder
                border.width: 0

                Row {
                    anchors.centerIn: parent
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󱑂"
                        font.family: Theme.iconFont
                        font.pixelSize: 24
                        color: Theme.active
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: root.isCharging
                                  ? BatteryService.formatDuration(BatteryService.timeToFull)
                                  : BatteryService.formatDuration(BatteryService.timeToEmpty)
                            font.pixelSize: Theme.fsBody
                            font.weight: Font.Bold
                            color: Theme.text
                        }

                        Text {
                            text: root.isCharging
                                ? (I18n.lang === "es" ? "Hasta 80 %/100 %" : "Until 80%/100%")
                                : (I18n.lang === "es" ? "Duración est." : "Est. runtime")
                            font.pixelSize: Theme.fsCaption
                            color: Theme.textSecondary
                        }
                    }
                }
            }
        }

        // ── 4. ASUS Battery Care Mode Card (80% Protection) ──
        Rectangle {
            width: parent.width
            height: careCol.implicitHeight + 28
            radius: Theme.cornerRadius
            color: root.isCare
                   ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.08)
                   : Theme.itemHover
            border.color: root.isCare
                          ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30)
                          : Theme.itemHover
            border.width: 0

            Column {
                id: careCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                Item {
                    width: parent.width
                    height: 24

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰂄"
                            font.family: Theme.iconFont
                            font.pixelSize: 14
                            color: Theme.active
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.lang === "es" ? "Modo cuidado (límite 80 %)" : "Battery care (80% limit)"
                            font.pixelSize: Theme.fsLabel
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                    }

                    // Status Pill
                    Rectangle {
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        height: 20
                        width: careBadgeText.implicitWidth + 14
                        radius: height / 2
                        color: root.isCare
                               ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20)
                               : Theme.itemHover
                        border.color: root.isCare
                                      ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.40)
                                      : Theme.itemHover
                        border.width: 0

                        Text {
                            id: careBadgeText
                            anchors.centerIn: parent
                            text: root.isCare
                                ? (I18n.lang === "es" ? "PROTEGIDO 80%" : "PROTECTED 80%")
                                : (I18n.lang === "es" ? "ESTÁNDAR 100%" : "STANDARD 100%")
                            font.pixelSize: Theme.fsCaption
                            font.weight: Font.Bold
                            color: root.isCare ? Theme.textPrimary : Theme.textSecondary
                        }
                    }
                }

                Text {
                    width: parent.width
                    text: root.isCare
                          ? (I18n.lang === "es" ? "Carga limitada al 80 %." : "Charging limited to 80%.")
                          : (I18n.lang === "es" ? "Carga completa hasta el 100 %." : "Full charge up to 100%.")
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textSecondary
                    wrapMode: Text.WordWrap
                }

                // Interactive Toggle Button
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: Theme.radiusM
                    color: careBtnHov.hovered
                           ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.25)
                           : Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.12)
                    border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.40)
                    border.width: 0
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.isBusy ? "󰔟" : (root.isCare ? "󰁹" : "󰂄")
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            color: Theme.active
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.isBusy
                                  ? (I18n.lang === "es" ? "Aplicando límite…" : "Applying limit…")
                                  : (root.isCare
                                      ? (I18n.lang === "es" ? "Cargar al 100 % (desactivar límite)" : "Charge to 100% (disable limit)")
                                      : (I18n.lang === "es" ? "Activar modo cuidado (límite 80 %)" : "Enable battery care (80% limit)"))
                            font.pixelSize: Theme.fsCaption
                            font.weight: Font.Medium
                            color: Theme.textPrimary
                        }
                    }

                    HoverHandler {
                        id: careBtnHov
                        enabled: !root.isBusy
                        cursorShape: root.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.isBusy
                        cursorShape: root.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                        onClicked: {
                            if (!root.isBusy) {
                                BatteryService.toggleThreshold();
                            }
                        }
                    }
                }
            }
        }

        // ── 5. Perfil Térmico + Automatización AC/Batería ─────
        Rectangle {
            width: parent.width
            height: thermalCol.implicitHeight + 24
            radius: Theme.cornerRadius
            color: Theme.itemHover
            border.color: Theme.cardBorder
            border.width: 0

            ColumnLayout {
                id: thermalCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 12
                }
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: ConfigService.gamerModeActive
                                ? (I18n.lang === "es" ? "Perfil (Gamer)" : "Profile (Gamer)")
                                : (I18n.lang === "es" ? "Perfil de energía" : "Power profile")
                            font.pixelSize: Theme.fsLabel
                            font.weight: Font.Bold
                            color: ConfigService.gamerModeActive ? Theme.accent : Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: ConfigService.autoPowerProfile
                                ? (ConfigService.hasPerformanceProfile
                                    ? (I18n.lang === "es" ? "AC: Turbo · Batería: Equilibrado" : "AC: Turbo · Battery: Balanced")
                                    : (I18n.lang === "es" ? "AC: Equilibrado · Batería: Ahorro" : "AC: Balanced · Battery: Saver"))
                                : "Manual"
                            font.pixelSize: Theme.fsCaption
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: autoAcLbl.implicitWidth + 14
                        Layout.preferredHeight: 22
                        radius: height / 2
                        color: ConfigService.autoPowerProfile
                            ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20)
                            : Theme.itemHover
                        border.color: ConfigService.autoPowerProfile ? Theme.active : Theme.cardBorder
                        border.width: 1

                        Text {
                            id: autoAcLbl
                            anchors.centerIn: parent
                            text: "Auto AC"
                            font.pixelSize: Theme.fsCaption
                            font.weight: Font.Bold
                            color: ConfigService.autoPowerProfile ? Theme.active : Theme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ConfigService.autoPowerProfile = !ConfigService.autoPowerProfile
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    opacity: ConfigService.gamerModeActive ? 0.45 : 1.0

                    Repeater {
                        model: [
                            { id: "power-saver", label: I18n.t("profile_saver") },
                            { id: "balanced", label: I18n.t("profile_balanced") },
                            { id: "performance", label: I18n.t("profile_perf") }
                        ]

                        delegate: Rectangle {
                            id: pwrSeg
                            required property var modelData
                            required property int index
                            visible: pwrSeg.modelData.id !== "performance" || ConfigService.hasPerformanceProfile
                            readonly property bool active: ConfigService.activePowerProfile === pwrSeg.modelData.id

                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: Theme.radiusM
                            color: pwrSeg.active
                                ? Theme.active
                                : (pwrSegMouse.containsMouse ? Theme.itemSelected : Theme.itemHover)
                            border.color: pwrSeg.active ? Theme.active : Theme.cardBorder
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: pwrSeg.modelData.label
                                font.pixelSize: Theme.fsCaption
                                font.bold: pwrSeg.active
                                color: pwrSeg.active ? Theme.textOnPrimary : Theme.text
                            }

                            MouseArea {
                                id: pwrSegMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !ConfigService.gamerModeActive
                                cursorShape: ConfigService.gamerModeActive ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                                onClicked: ConfigService.setPowerProfile(pwrSeg.modelData.id)
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
