import QtQuick
import QtQuick.Layouts
import "../../../../"
import "../../../../services"
import "rows"

// ============================================================
// Twili Shell - EnergyPage (Energía)
// Power profile, auto profile, 80% battery limit, Gamer Mode, idle timers.
// ============================================================

Item {
    id: root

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

            // ── 1. Power Profile & Battery ───────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: powerCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: powerCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Energía y batería" : "Power & battery"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SelectRow {
                        objectName: "power_profile"
                        label: I18n.lang === "es" ? "Perfil de energía" : "Power profile"
                        currentValue: ConfigService.activePowerProfile
                        options: {
                            var arr = [
                                { value: "power-saver", label: I18n.t("profile_saver"), icon: "󰌪" },
                                { value: "balanced",    label: I18n.t("profile_balanced"), icon: "󰾆" }
                            ];
                            if (ConfigService.hasPerformanceProfile) {
                                arr.push({ value: "performance", label: I18n.t("profile_perf"), icon: "󰓅" });
                            }
                            return arr;
                        }
                        onSelected: function(v) { ConfigService.setPowerProfile(v); }
                    }

                    ToggleRow {
                        objectName: "auto_power_profile"
                        label: I18n.lang === "es" ? "Cambiar perfil al enchufar" : "Switch profile on charger"
                        description: I18n.lang === "es" ? "Equilibrado enchufado y ahorro con batería (no actúa en Modo Gamer)" : "Balanced on AC and power-saver on battery (paused in Gamer Mode)"
                        checked: ConfigService.autoPowerProfile
                        onToggled: function(v) { ConfigService.autoPowerProfile = v; }
                    }

                    ToggleRow {
                        objectName: "battery_limit"
                        label: I18n.t("sys_charge_limit")
                        description: (I18n.lang === "es" ? "Salud de la batería: " : "Battery health: ") + BatteryService.batteryHealth + " %"
                        checked: BatteryService.isCareMode
                        onToggled: function() { BatteryService.toggleThreshold(); }
                    }

                    ToggleRow {
                        objectName: "gamer_mode"
                        label: I18n.lang === "es" ? "Modo Gamer" : "Gamer Mode"
                        description: I18n.lang === "es" ? "Desactiva efectos del compositor para reducir latencia" : "Disables compositor effects to reduce latency"
                        checked: ConfigService.gamerModeActive
                        onToggled: function() { ConfigService.toggleGamerMode(); }
                    }
                }
            }

            // ── 2. Idle & Sleep Timers ───────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: idleCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: idleCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Inactividad y suspensión" : "Idle & sleep"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SliderRow {
                        objectName: "idle_dim"
                        label: I18n.t("idle_dim")
                        value: ConfigService.idleDimMinutes
                        from: 1; to: 15; stepSize: 1; suffix: I18n.t("minutes_suffix")
                        neverAtMax: true
                        onMoved: function(v) { ConfigService.idleDimMinutes = v; }
                        onCommitted: function(v) {
                            ConfigService.idleDimMinutes = v;
                            ConfigService.applyIdleTimers();
                        }
                    }

                    SliderRow {
                        objectName: "idle_lock"
                        label: I18n.t("idle_lock")
                        value: ConfigService.idleLockMinutes
                        from: 2; to: 30; stepSize: 1; suffix: I18n.t("minutes_suffix")
                        neverAtMax: true
                        onMoved: function(v) { ConfigService.idleLockMinutes = v; }
                        onCommitted: function(v) {
                            ConfigService.idleLockMinutes = v;
                            ConfigService.applyIdleTimers();
                        }
                    }

                    SliderRow {
                        objectName: "idle_suspend"
                        label: I18n.t("idle_suspend")
                        description: I18n.lang === "es" ? "No suspende mientras haya música, vídeo o cafeína activa" : "Does not suspend while audio or caffeine is active"
                        value: ConfigService.idleSuspendMinutes
                        from: 5; to: 60; stepSize: 1; suffix: I18n.t("minutes_suffix")
                        neverAtMax: true
                        onMoved: function(v) { ConfigService.idleSuspendMinutes = v; }
                        onCommitted: function(v) { ConfigService.idleSuspendMinutes = v; }
                    }
                }
            }
        }
    }
}
