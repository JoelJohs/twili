pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - PowerIdlePage (ConfigView Tab 3: Pantalla y Energía)
// Features:
// - Card 1: Performance profiles (powerprofilesctl) & Asus Battery Care (80%)
//   with real-time health % and power consumption in Watts.
// - Card 2: Idle & Sleep Timers (hypridle): Dim (1..15m), Lock (2..30m),
//   and Suspend (5..60m) with apply button.
// - Card 3: Display & Night Light (hyprsunset): Continuous Kelvin slider
//   (2500K .. 6500K) with live preview and toggle.
// ============================================================

Item {
    id: root

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainCol.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: mainCol
            width: parent.width
            spacing: 14

            // ══════════════════════════════════════════════════════
            // SECCIÓN 0: CABECERA DE SECCIÓN
            // ══════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 2

                Text {
                    text: I18n.t("cfg_power")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    text: I18n.t("cfg_power_subtitle")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 1: RENDIMIENTO Y BATERÍA ASUS (powerprofilesctl & Asus 80%)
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

                    // ── Card Header ──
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
                                text: "󰌨"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("perf_battery_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.text
                            }

                            Text {
                                text: I18n.t("perf_battery_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }
                    }

                    // ── Auto Power Profile Switch (AC / Battery) ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: I18n.lang === "es" ? "Perfil Automático (AC / Batería)" : "Auto Power Profile (AC / Battery)"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.text
                            }

                            Text {
                                text: I18n.lang === "es"
                                    ? (ConfigService.hasPerformanceProfile
                                        ? "Equilibrado en batería (balanced), turbo al conectar cargador (performance)."
                                        : "Ahorro en batería (power-saver), equilibrado al conectar cargador (balanced).")
                                    : (ConfigService.hasPerformanceProfile
                                        ? "Balanced on battery, performance when connected to AC charger."
                                        : "Power-saver on battery, balanced when connected to AC charger.")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 24
                            radius: 12
                            color: ConfigService.autoPowerProfile
                                ? Theme.accent
                                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                            border.color: ConfigService.autoPowerProfile ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                color: ConfigService.autoPowerProfile ? "#ffffff" : Theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                                x: ConfigService.autoPowerProfile ? parent.width - width - 3 : 3

                                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.autoPowerProfile = !ConfigService.autoPowerProfile;
                                }
                            }
                        }
                    }

                    // ── Gamer Mode Low-Latency Banner (Vega 3 1-Click Boost) ──
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        radius: 10
                        color: ConfigService.gamerModeActive
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                        border.color: ConfigService.gamerModeActive ? Theme.accent : Theme.cardBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: 8
                                color: ConfigService.gamerModeActive
                                    ? Theme.accent
                                    : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)

                                Text {
                                    anchors.centerIn: parent
                                    font.family: Theme.iconFont
                                    font.pixelSize: 16
                                    color: ConfigService.gamerModeActive ? Theme.textOnPrimary : Theme.text
                                    text: "󰊴"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: "Modo Gamer (Low-Latency 1-Click)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: ConfigService.gamerModeActive ? Theme.accent : Theme.text
                                }

                                Text {
                                    text: ConfigService.gamerModeActive
                                        ? "Activo: 0 pasadas shader, sombras y wallpaper congelados (SUPER+G)"
                                        : "Libera el 100% de la Vega 3 y fija perfil de rendimiento (SUPER+G)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: ConfigService.gamerModeActive
                                    ? Theme.accent
                                    : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                                border.color: ConfigService.gamerModeActive ? Theme.accent : Theme.cardBorder
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 150 } }

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    color: ConfigService.gamerModeActive ? "#ffffff" : Theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: ConfigService.gamerModeActive ? parent.width - width - 3 : 3

                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.toggleGamerMode();
                                    }
                                }
                            }
                        }
                    }

                    // ── Power Profiles Selector (powerprofilesctl) ──
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: I18n.t("power_profile_label")
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.text
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "power-saver", label: I18n.t("profile_saver"), icon: "󰌪" },
                                    { id: "balanced",    label: I18n.t("profile_balanced"), icon: "󰾅" },
                                    { id: "performance", label: I18n.t("profile_perf"), icon: "󰓅" }
                                ]

                                delegate: Rectangle {
                                    id: profileBtn
                                    required property var modelData
                                    required property int index
                                    visible: profileBtn.modelData.id !== "performance" || ConfigService.hasPerformanceProfile

                                    readonly property bool isSelected: ConfigService.activePowerProfile === profileBtn.modelData.id

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: 8

                                    color: isSelected
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                        : (btnMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.03))
                                    border.color: isSelected ? Theme.accent : Theme.cardBorder
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            text: profileBtn.modelData.icon
                                            font.family: Theme.iconFont
                                            font.pixelSize: 13
                                            color: profileBtn.isSelected ? Theme.accent : Theme.text
                                        }

                                        Text {
                                            text: profileBtn.modelData.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 11
                                            font.bold: profileBtn.isSelected
                                            color: profileBtn.isSelected ? Theme.accent : Theme.text
                                        }
                                    }

                                    MouseArea {
                                        id: btnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ConfigService.setPowerProfile(profileBtn.modelData.id);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── Subtle Divider ──
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.cardBorder
                        opacity: 0.5
                    }

                    // ── Asus Battery Care 80% Switch & Telemetry ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                spacing: 6

                                Text {
                                    text: I18n.t("battery_care")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.text
                                }

                                Rectangle {
                                    Layout.preferredHeight: 18
                                    implicitWidth: asusBadgeTxt.implicitWidth + 10
                                    radius: 9
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                                    border.color: Theme.accent
                                    border.width: 1

                                    Text {
                                        id: asusBadgeTxt
                                        anchors.centerIn: parent
                                        text: "Asus 80%"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.accent
                                    }
                                }
                            }

                            Text {
                                text: I18n.t("battery_care_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                Layout.fillWidth: true
                            }
                        }

                        // Toggle switch
                        Rectangle {
                            id: careSwitch
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 24
                            radius: 12
                            color: BatteryService.isCareMode
                                ? Theme.accent
                                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                            border.color: BatteryService.isCareMode ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                color: BatteryService.isCareMode ? "#ffffff" : Theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                                x: BatteryService.isCareMode ? parent.width - width - 3 : 3

                                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    BatteryService.toggleThreshold();
                                    ConfigService.setBatteryCare(!BatteryService.isCareMode);
                                }
                            }
                        }
                    }

                    // ── Telemetry Indicators (Health, Consumption Watts, State) ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Health Badge
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 6
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                            border.color: Theme.cardBorder
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: "󰁹"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.accent
                                }

                                Text {
                                    text: I18n.t("battery_health_label") + ": " + BatteryService.batteryHealth + "%"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.text
                                }
                            }
                        }

                        // Power Consumption Badge
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 6
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                            border.color: Theme.cardBorder
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: "󰚥"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.accent
                                }

                                Text {
                                    text: I18n.t("power_watts_label") + ": " + BatteryService.powerWatts.toFixed(1) + " W"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.text
                                }
                            }
                        }

                        // Charging State Badge
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 6
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                            border.color: Theme.cardBorder
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: BatteryService.isCharging ? "󱐋" : "󰁺"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: BatteryService.isCharging ? Theme.accent : Theme.textSecondary
                                }

                                Text {
                                    text: BatteryService.isCharging ? I18n.t("charging") : I18n.t("discharging")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.text
                                }
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 2: TIEMPOS DE INACTIVIDAD Y REPOSO (hypridle)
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

                    // ── Card Header ──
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
                                text: "󰒲"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("idle_sleep_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.text
                            }

                            Text {
                                text: I18n.t("idle_sleep_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }
                    }

                    // ── Slider 1: Screen Dimming (1..15 min, 0 = Nunca at right end) ──
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: I18n.t("idle_dim")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.text
                            }

                            Item { Layout.fillWidth: true }

                            Row {
                                spacing: 4
                                Rectangle {
                                    width: ConfigService.idleDimMinutes === 0 && !dimInput.activeFocus ? 58 : 44
                                    height: 22
                                    radius: 6
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                    border.color: dimInput.activeFocus ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                    border.width: 1

                                    TextInput {
                                        id: dimInput
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.accent
                                        selectByMouse: true
                                        validator: IntValidator { bottom: 0; top: 15 }
                                        text: !activeFocus
                                            ? (ConfigService.idleDimMinutes === 0 ? I18n.t("idle_never") : ConfigService.idleDimMinutes.toString())
                                            : text
                                        onActiveFocusChanged: if (activeFocus) text = ConfigService.idleDimMinutes.toString()
                                        onEditingFinished: {
                                            var val = parseInt(text, 10);
                                            if (!isNaN(val)) {
                                                val = val <= 0 ? 0 : Math.max(1, Math.min(15, val));
                                                ConfigService.idleDimMinutes = val;
                                                ConfigService.applyIdleTimers();
                                            }
                                            focus = false;
                                        }
                                    }
                                }

                                Text {
                                    visible: ConfigService.idleDimMinutes > 0 || dimInput.activeFocus
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: I18n.t("minutes_suffix")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }
                        }

                        // Slider Track (1..15, rightmost = 0 / Nunca)
                        Rectangle {
                            id: dimTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                            readonly property real frac: ConfigService.idleDimMinutes === 0
                                ? 1.0
                                : Math.max(0.0, Math.min(1.0, (ConfigService.idleDimMinutes - 1) / 15.0))

                            Rectangle {
                                height: parent.height
                                radius: 4
                                width: parent.frac * parent.width
                                color: Theme.accent
                            }

                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                color: "#ffffff"
                                border.color: Theme.accent
                                border.width: 2
                                anchors.verticalCenter: parent.verticalCenter
                                x: parent.frac * (parent.width - width)
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function updateDim(mouseX) {
                                    var ratio = Math.max(0.0, Math.min(1.0, mouseX / parent.width));
                                    var step = Math.round(ratio * 15);
                                    ConfigService.idleDimMinutes = (step >= 15) ? 0 : (1 + step);
                                }
                                onClicked: event => { updateDim(event.x); ConfigService.applyIdleTimers(); }
                                onPressed: event => updateDim(event.x)
                                onPositionChanged: event => updateDim(event.x)
                                onReleased: ConfigService.applyIdleTimers()
                            }
                        }
                    }

                    // ── Slider 2: Session Lock (2..30 min, 0 = Nunca at right end) ──
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: I18n.t("idle_lock")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.text
                            }

                            Item { Layout.fillWidth: true }

                            Row {
                                spacing: 4
                                Rectangle {
                                    width: ConfigService.idleLockMinutes === 0 && !lockInput.activeFocus ? 58 : 44
                                    height: 22
                                    radius: 6
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                    border.color: lockInput.activeFocus ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                    border.width: 1

                                    TextInput {
                                        id: lockInput
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.accent
                                        selectByMouse: true
                                        validator: IntValidator { bottom: 0; top: 30 }
                                        text: !activeFocus
                                            ? (ConfigService.idleLockMinutes === 0 ? I18n.t("idle_never") : ConfigService.idleLockMinutes.toString())
                                            : text
                                        onActiveFocusChanged: if (activeFocus) text = ConfigService.idleLockMinutes.toString()
                                        onEditingFinished: {
                                            var val = parseInt(text, 10);
                                            if (!isNaN(val)) {
                                                val = val <= 0 ? 0 : Math.max(2, Math.min(30, val));
                                                ConfigService.idleLockMinutes = val;
                                                ConfigService.applyIdleTimers();
                                            }
                                            focus = false;
                                        }
                                    }
                                }

                                Text {
                                    visible: ConfigService.idleLockMinutes > 0 || lockInput.activeFocus
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: I18n.t("minutes_suffix")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }
                        }

                        Rectangle {
                            id: lockTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                            readonly property real frac: ConfigService.idleLockMinutes === 0
                                ? 1.0
                                : Math.max(0.0, Math.min(1.0, (ConfigService.idleLockMinutes - 2) / 29.0))

                            Rectangle {
                                height: parent.height
                                radius: 4
                                width: parent.frac * parent.width
                                color: Theme.accent
                            }

                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                color: "#ffffff"
                                border.color: Theme.accent
                                border.width: 2
                                anchors.verticalCenter: parent.verticalCenter
                                x: parent.frac * (parent.width - width)
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function updateLock(mouseX) {
                                    var ratio = Math.max(0.0, Math.min(1.0, mouseX / parent.width));
                                    var step = Math.round(ratio * 29);
                                    ConfigService.idleLockMinutes = (step >= 29) ? 0 : (2 + step);
                                }
                                onClicked: event => { updateLock(event.x); ConfigService.applyIdleTimers(); }
                                onPressed: event => updateLock(event.x)
                                onPositionChanged: event => updateLock(event.x)
                                onReleased: ConfigService.applyIdleTimers()
                            }
                        }
                    }

                    // ── Slider 3: System Suspend (5..60 min, 0 = Nunca at right end) ──
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: I18n.t("idle_suspend")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.text
                            }

                            Item { Layout.fillWidth: true }

                            Row {
                                spacing: 4
                                Rectangle {
                                    width: ConfigService.idleSuspendMinutes === 0 && !suspendInput.activeFocus ? 58 : 44
                                    height: 22
                                    radius: 6
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                    border.color: suspendInput.activeFocus ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                    border.width: 1

                                    TextInput {
                                        id: suspendInput
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.accent
                                        selectByMouse: true
                                        validator: IntValidator { bottom: 0; top: 60 }
                                        text: !activeFocus
                                            ? (ConfigService.idleSuspendMinutes === 0 ? I18n.t("idle_never") : ConfigService.idleSuspendMinutes.toString())
                                            : text
                                        onActiveFocusChanged: if (activeFocus) text = ConfigService.idleSuspendMinutes.toString()
                                        onEditingFinished: {
                                            var val = parseInt(text, 10);
                                            if (!isNaN(val)) {
                                                val = val <= 0 ? 0 : Math.max(5, Math.min(60, val));
                                                ConfigService.idleSuspendMinutes = val;
                                            }
                                            focus = false;
                                        }
                                    }
                                }

                                Text {
                                    visible: ConfigService.idleSuspendMinutes > 0 || suspendInput.activeFocus
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: I18n.t("minutes_suffix")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }
                        }

                        Rectangle {
                            id: suspendTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                            readonly property real frac: ConfigService.idleSuspendMinutes === 0
                                ? 1.0
                                : Math.max(0.0, Math.min(1.0, (ConfigService.idleSuspendMinutes - 5) / 56.0))

                            Rectangle {
                                height: parent.height
                                radius: 4
                                width: parent.frac * parent.width
                                color: Theme.accent
                            }

                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                color: "#ffffff"
                                border.color: Theme.accent
                                border.width: 2
                                anchors.verticalCenter: parent.verticalCenter
                                x: parent.frac * (parent.width - width)
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function updateSuspend(mouseX) {
                                    var ratio = Math.max(0.0, Math.min(1.0, mouseX / parent.width));
                                    var step = Math.round(ratio * 56);
                                    ConfigService.idleSuspendMinutes = (step >= 56) ? 0 : (5 + step);
                                }
                                onClicked: event => updateSuspend(event.x)
                                onPressed: event => updateSuspend(event.x)
                                onPositionChanged: event => updateSuspend(event.x)
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════
            // TARJETA 3: PANTALLA Y LUZ NOCTURNA (hyprsunset)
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

                    // ── Card Header ──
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
                                text: "󰖔"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: I18n.t("display_night_title")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.text
                            }

                            Text {
                                text: I18n.t("display_night_desc")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }
                    }

                    // ── Night Light Switch ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: I18n.t("night_light_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.text
                            }

                            Text {
                                text: ConfigService.nightLightEnabled
                                    ? (ConfigService.nightLightTemp + " K (hyprsunset activo)")
                                    : "Filtro desactivado"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 24
                            radius: 12
                            color: ConfigService.nightLightEnabled
                                ? Theme.accent
                                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                            border.color: ConfigService.nightLightEnabled ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                color: ConfigService.nightLightEnabled ? "#ffffff" : Theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                                x: ConfigService.nightLightEnabled ? parent.width - width - 3 : 3

                                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.nightLightEnabled = !ConfigService.nightLightEnabled;
                                    ConfigService.applyNightLight();
                                }
                            }
                        }
                    }

                    // ── Continuous Kelvin Slider (2500K .. 6500K) ──
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        opacity: ConfigService.nightLightEnabled ? 1.0 : 0.45

                        Behavior on opacity { NumberAnimation { duration: 150 } }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: I18n.t("night_light_temp_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.text
                            }

                            Item { Layout.fillWidth: true }

                            Row {
                                spacing: 4
                                Rectangle {
                                    width: 54
                                    height: 22
                                    radius: 6
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                    border.color: kelvinInput.activeFocus ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                    border.width: 1

                                    TextInput {
                                        id: kelvinInput
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.accent
                                        selectByMouse: true
                                        validator: IntValidator { bottom: 2500; top: 6500 }
                                        text: !activeFocus ? ConfigService.nightLightTemp : text
                                        onEditingFinished: {
                                            var val = parseInt(text, 10);
                                            if (!isNaN(val)) {
                                                val = Math.max(2500, Math.min(6500, val));
                                                text = val;
                                                ConfigService.nightLightTemp = val;
                                                ConfigService.applyNightLight();
                                            }
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "K"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }
                        }

                        // Kelvin Slider Track (Warm Amber to Neutral White/Blue)
                        Rectangle {
                            id: kelvinTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "#ff8c00" } // Deep warm amber (2500K)
                                GradientStop { position: 0.5; color: "#ffc107" } // Golden warm (4500K)
                                GradientStop { position: 1.0; color: "#e0f7fa" } // Crisp neutral daylight (6500K)
                            }

                            // Thumb
                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                color: "#ffffff"
                                border.color: Theme.accent
                                border.width: 2
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, ((ConfigService.nightLightTemp - 2500) / 4000) * (parent.width - width)))
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: ConfigService.nightLightEnabled
                                cursorShape: ConfigService.nightLightEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                function updateKelvin(mouseX) {
                                    var ratio = Math.max(0.0, Math.min(1.0, mouseX / parent.width));
                                    ConfigService.nightLightTemp = Math.round(2500 + ratio * 4000);
                                    ConfigService.applyNightLight();
                                }
                                onClicked: event => updateKelvin(event.x)
                                onPressed: event => updateKelvin(event.x)
                                onPositionChanged: event => updateKelvin(event.x)
                            }
                        }

                        // Labels below track
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: I18n.t("warm_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                color: Theme.textSecondary
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: I18n.t("neutral_label")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                color: Theme.textSecondary
                            }
                        }
                    }
                }
            }
        }
    }
}
