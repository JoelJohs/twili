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
                text: "Energía y Batería"
                font.pixelSize: 16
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
                    radius: 8
                    color: rfH.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.03)
                    border.color: Qt.rgba(1, 1, 1, 0.10)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 100 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: rfH.hovered ? Theme.active : Qt.rgba(1, 1, 1, 0.40)
                        Behavior on color { ColorAnimation { duration: 100 } }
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
                   : Qt.rgba(1, 1, 1, 0.04)
            border.color: root.isCharging
                          ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.35)
                          : Qt.rgba(1, 1, 1, 0.08)
            border.width: 1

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
                        color: root.isCharging ? Theme.active : (root.pct <= 20 ? "#f87171" : Theme.text)
                    }

                    // Details Column
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Row {
                            spacing: 8

                            Text {
                                text: root.pct + "%"
                                font.pixelSize: 22
                                font.weight: Font.Bold
                                color: Theme.text
                            }

                            // State Badge
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 20
                                width: stateText.implicitWidth + 14
                                radius: 10
                                color: root.isCharging
                                       ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.22)
                                       : Qt.rgba(1, 1, 1, 0.07)

                                Text {
                                    id: stateText
                                    anchors.centerIn: parent
                                    text: root.isCharging
                                          ? "Cargando"
                                          : (root.pct >= 99 ? "Completa" : "En Descarga")
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: root.isCharging ? Theme.active : Qt.rgba(1, 1, 1, 0.65)
                                }
                            }
                        }

                        Text {
                            text: root.isCare ? "Modo Cuidado Activo (Tope 80%)" : "Carga Completa (Hasta 100%)"
                            font.pixelSize: 11
                            color: Qt.rgba(1, 1, 1, 0.45)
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
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: root.isCharging ? Theme.active : Theme.text
                    }

                    Text {
                        anchors.right: parent.right
                        text: root.isCharging ? "Entrada" : "Consumo"
                        font.pixelSize: 10
                        color: Qt.rgba(1, 1, 1, 0.40)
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
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.04)
                border.color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1

                Row {
                    anchors.centerIn: parent
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰂑"
                        font.family: Theme.iconFont
                        font.pixelSize: 24
                        color: root.health >= 80 ? Theme.active : (root.health >= 50 ? "#fbbf24" : "#f87171")
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: root.health > 0 ? (root.health + "%") : "—"
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            color: Theme.text
                        }

                        Text {
                            text: "Salud Batería"
                            font.pixelSize: 10
                            color: Qt.rgba(1, 1, 1, 0.45)
                        }
                    }
                }
            }

            // Duration / Estimation Card
            Rectangle {
                width: (parent.width - 10) / 2
                height: parent.height
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.04)
                border.color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1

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
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            color: Theme.text
                        }

                        Text {
                            text: root.isCharging ? "Hasta 80%/100%" : "Duración Est."
                            font.pixelSize: 10
                            color: Qt.rgba(1, 1, 1, 0.45)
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
                   : Qt.rgba(1, 1, 1, 0.03)
            border.color: root.isCare
                          ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.30)
                          : Qt.rgba(1, 1, 1, 0.08)
            border.width: 1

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
                            text: "Modo Cuidado (80% Límite)"
                            font.pixelSize: 12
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
                        radius: 10
                        color: root.isCare
                               ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20)
                               : Qt.rgba(1, 1, 1, 0.07)
                        border.color: root.isCare
                                      ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.40)
                                      : Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1

                        Text {
                            id: careBadgeText
                            anchors.centerIn: parent
                            text: root.isCare ? "PROTEGIDO 80%" : "ESTÁNDAR 100%"
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: root.isCare ? Theme.active : Qt.rgba(1, 1, 1, 0.50)
                        }
                    }
                }

                Text {
                    width: parent.width
                    text: root.isCare
                          ? "La carga se detiene automáticamente en el 80% para preservar la vida útil química de la batería de litio."
                          : "La batería se cargará hasta el 100% para máxima autonomía durante viajes o uso portátil prolongado."
                    font.pixelSize: 11
                    color: Qt.rgba(1, 1, 1, 0.55)
                    wrapMode: Text.WordWrap
                }

                // Interactive Toggle Button
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: 8
                    color: careBtnHov.hovered
                           ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.25)
                           : Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.12)
                    border.color: Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.40)
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 120 } }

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
                                  ? "Aplicando límite..."
                                  : (root.isCare ? "Cargar al 100% (Desactivar límite)" : "Activar Modo Cuidado (Límite 80%)")
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.active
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
            color: Qt.rgba(1, 1, 1, 0.04)
            border.color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1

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
                            text: ConfigService.gamerModeActive ? "Perfil Térmico (Gamer)" : "Perfil Térmico"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: ConfigService.gamerModeActive ? Theme.accent : Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: ConfigService.autoPowerProfile
                                ? "Auto AC activo: AC → Turbo · Batería → Ahorro"
                                : "Auto AC desactivado (cambio manual)"
                            font.pixelSize: 10
                            color: Qt.rgba(1, 1, 1, 0.55)
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: autoAcLbl.implicitWidth + 14
                        Layout.preferredHeight: 22
                        radius: 11
                        color: ConfigService.autoPowerProfile
                            ? Qt.rgba(Theme.active.r, Theme.active.g, Theme.active.b, 0.20)
                            : Qt.rgba(1, 1, 1, 0.06)
                        border.color: ConfigService.autoPowerProfile ? Theme.active : Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1

                        Text {
                            id: autoAcLbl
                            anchors.centerIn: parent
                            text: "Auto AC"
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: ConfigService.autoPowerProfile ? Theme.active : Qt.rgba(1, 1, 1, 0.60)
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
                            { id: "power-saver", label: "Ahorro" },
                            { id: "balanced", label: "Balance" },
                            { id: "performance", label: "Turbo" }
                        ]

                        delegate: Rectangle {
                            id: pwrSeg
                            required property var modelData
                            required property int index
                            readonly property bool active: ConfigService.activePowerProfile === pwrSeg.modelData.id

                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: 8
                            color: pwrSeg.active
                                ? Theme.active
                                : (pwrSegMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04))
                            border.color: pwrSeg.active ? Theme.active : Qt.rgba(1, 1, 1, 0.10)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: pwrSeg.modelData.label
                                font.pixelSize: 11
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
