import QtQuick
import QtQuick.Layouts
import "../../../../"
import "../../../../services"
import "rows"

// ============================================================
// Twili Shell - WindowsPage (Ventanas)
// Gaps, rounding, border, shadows, blur, GPU eco tuning, Focus Mode, and Reset.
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

            // ── 1. Geometry & Visuals ────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: geomCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: geomCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Márgenes y bordes" : "Gaps & borders"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SliderRow {
                        objectName: "gaps_in"
                        label: I18n.lang === "es" ? "Margen entre ventanas" : "Inner window gap"
                        value: ConfigService.hyprGapsIn
                        from: 0; to: 24; stepSize: 1; suffix: "px"
                        onMoved: function(v) { ConfigService.hyprGapsIn = v; ConfigService.applyHyprGeometry(); }
                    }

                    SliderRow {
                        objectName: "gaps_out"
                        label: I18n.lang === "es" ? "Margen exterior" : "Outer screen gap"
                        value: ConfigService.hyprGapsOut
                        from: Theme.borderWidth + 2; to: 40; stepSize: 1; suffix: "px"
                        onMoved: function(v) { ConfigService.hyprGapsOut = v; ConfigService.applyHyprGeometry(); }
                    }

                    SliderRow {
                        objectName: "rounding"
                        label: I18n.lang === "es" ? "Redondeo de esquinas" : "Corner rounding"
                        value: ConfigService.hyprRounding
                        from: 0; to: 30; stepSize: 1; suffix: "px"
                        onMoved: function(v) { ConfigService.hyprRounding = v; ConfigService.applyHyprGeometry(); }
                    }

                    SliderRow {
                        objectName: "border_size"
                        label: I18n.lang === "es" ? "Grosor del borde" : "Border thickness"
                        value: ConfigService.hyprBorderSize
                        from: 0; to: 6; stepSize: 1; suffix: "px"
                        onMoved: function(v) { ConfigService.hyprBorderSize = v; ConfigService.applyHyprGeometry(); }
                    }

                    ToggleRow {
                        objectName: "shadows"
                        label: I18n.lang === "es" ? "Sombras en ventanas" : "Window shadows"
                        checked: ConfigService.hyprShadowEnabled
                        onToggled: function(v) { ConfigService.hyprShadowEnabled = v; ConfigService.applyHyprGeometry(); }
                    }

                    SliderRow {
                        objectName: "shadow_range"
                        enabled: ConfigService.hyprShadowEnabled
                        label: I18n.lang === "es" ? "Alcance de sombra" : "Shadow range"
                        value: ConfigService.hyprShadowRange
                        from: 0; to: 40; stepSize: 1; suffix: "px"
                        onMoved: function(v) { ConfigService.hyprShadowRange = v; ConfigService.applyHyprGeometry(); }
                    }

                    SliderRow {
                        objectName: "blur_vibrancy"
                        label: I18n.lang === "es" ? "Viveza del desenfoque" : "Blur vibrancy"
                        value: Math.round(ConfigService.hyprBlurVibrancy * 100)
                        from: 0; to: 100; stepSize: 5; suffix: "%"
                        onMoved: function(v) { ConfigService.hyprBlurVibrancy = v / 100.0; ConfigService.applyHyprGeometry(); }
                    }

                    ToggleRow {
                        objectName: "gpu_eco"
                        label: I18n.lang === "es" ? "Ahorro de gráfica" : "GPU power saving"
                        description: I18n.lang === "es" ? "Reduce el refresco del compositor cuando la pantalla no cambia" : "Reduces compositor redraws when nothing changes on screen"
                        checked: ConfigService.gpuEcoTuning
                        onToggled: function(v) { ConfigService.gpuEcoTuning = v; ConfigService.applyHyprGeometry(); }
                    }
                }
            }

            // ── 2. Focus Mode ────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: focusCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: focusCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Modo Enfoque" : "Focus Mode"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    ToggleRow {
                        objectName: "focus_now"
                        label: I18n.lang === "es" ? "Activar ahora" : "Enable now"
                        description: I18n.lang === "es" ? "Oculta la barra superior para dar más espacio a las ventanas" : "Hides the top bar to give more room to windows"
                        checked: ConfigService.focusModeActive
                        onToggled: function() { ConfigService.toggleFocusMode(); }
                    }

                    ToggleRow {
                        objectName: "focus_boot"
                        label: I18n.t("focus_boot")
                        description: I18n.t("focus_boot_desc")
                        checked: ConfigService.focusModeBoot
                        onToggled: function(v) { ConfigService.focusModeBoot = v; }
                    }

                    ToggleRow {
                        objectName: "focus_hover"
                        label: I18n.t("hover_notches")
                        description: I18n.t("hover_notches_desc")
                        checked: ConfigService.focusModeHoverExpand
                        onToggled: function(v) { ConfigService.focusModeHoverExpand = v; }
                    }
                }
            }

            // ── 3. Reset Visuals ─────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: resetCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: resetCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    ButtonRow {
                        objectName: "reset_visuals"
                        label: I18n.lang === "es" ? "Restablecer ajustes de ventanas" : "Reset window settings"
                        description: I18n.lang === "es" ? "Devuelve márgenes, bordes, sombras y desenfoque a sus valores base" : "Restores gaps, borders, shadows, and blur to defaults"
                        buttonText: I18n.lang === "es" ? "Restablecer" : "Reset"
                        danger: true
                        confirmRequired: true
                        doneText: I18n.lang === "es" ? "Restablecido" : "Reset"
                        onTriggered: ConfigService.resetVisualOverrides()
                    }
                }
            }
        }
    }
}
