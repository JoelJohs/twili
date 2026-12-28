import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "../../../../"
import "../../../../services"
import "rows"

// ============================================================
// Twili Shell - DisplayPage (Pantalla)
// Multi-monitor projection, Night Light, and Screen Filter.
// ============================================================

Item {
    id: root

    readonly property bool hasExternalMonitor: (Hyprland.monitors && Hyprland.monitors.values)
        ? Hyprland.monitors.values.length >= 2
        : false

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

            // ── 1. Multi-Monitor Projection ──────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: projCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: projCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Monitores" : "Displays"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SelectRow {
                        objectName: "display_projection"
                        label: I18n.lang === "es" ? "Proyección de pantalla" : "Display projection"
                        description: I18n.lang === "es" ? "Cómo se reparte el escritorio cuando conectas un monitor externo" : "How the desktop spans when an external monitor is connected"
                        currentValue: ConfigService.displayTopology
                        options: [
                            { value: "internal", label: I18n.lang === "es" ? "Solo portátil" : "Laptop only",  icon: "󰌢", disabled: false },
                            { value: "mirror",   label: I18n.lang === "es" ? "Duplicar" : "Mirror",            icon: "󰍺", disabled: !root.hasExternalMonitor },
                            { value: "extend",   label: I18n.lang === "es" ? "Extender" : "Extend",            icon: "󰹑", disabled: !root.hasExternalMonitor },
                            { value: "external", label: I18n.lang === "es" ? "Solo externa" : "External only", icon: "󰍹", disabled: !root.hasExternalMonitor }
                        ]
                        onSelected: function(v) { ConfigService.applyDisplayTopology(v); }
                    }
                }
            }

            // ── 2. Night Light ───────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: nlCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: nlCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.t("night_light_label")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    ToggleRow {
                        objectName: "night_light"
                        label: I18n.lang === "es" ? "Activar luz nocturna" : "Enable night light"
                        description: I18n.lang === "es" ? "Suaviza la luz azul con un tono más cálido" : "Softens blue light with a warmer tone"
                        checked: ConfigService.nightLightEnabled
                        onToggled: function(v) {
                            ConfigService.nightLightEnabled = v;
                            ConfigService.applyNightLight();
                        }
                    }

                    SliderRow {
                        objectName: "night_light_temp"
                        enabled: ConfigService.nightLightEnabled
                        label: I18n.t("night_light_temp_label")
                        value: ConfigService.nightLightTemp
                        from: 2500; to: 6500; stepSize: 100; suffix: "K"
                        onMoved: function(v) { ConfigService.nightLightTemp = v; }
                        onCommitted: function(v) {
                            ConfigService.nightLightTemp = v;
                            ConfigService.applyNightLight();
                        }
                    }
                }
            }

            // ── 3. Screen Filter ─────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: filterCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: filterCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Filtro de pantalla" : "Screen filter"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SelectRow {
                        objectName: "screen_filter"
                        label: I18n.lang === "es" ? "Efecto activo" : "Active filter"
                        currentValue: ConfigService.activeShader
                        options: [
                            { value: "",              label: I18n.t("off") },
                            { value: "Chroma",        label: "Chroma" },
                            { value: "Grayscale",     label: I18n.lang === "es" ? "Grises" : "Grayscale" },
                            { value: "HDR",           label: "HDR" },
                            { value: "HighContrast",  label: I18n.lang === "es" ? "Alto contraste" : "High contrast" },
                            { value: "invert-colors", label: I18n.lang === "es" ? "Invertir" : "Invert" },
                            { value: "Sepia",         label: "Sepia" }
                        ]
                        onSelected: function(v) { ConfigService.applyScreenShader(v, ConfigService.shaderIntensity); }
                    }

                    SliderRow {
                        objectName: "screen_filter_intensity"
                        enabled: ConfigService.activeShader !== ""
                        label: I18n.t("intensity")
                        value: Math.round(ConfigService.shaderIntensity * 100)
                        from: 10; to: 100; stepSize: 5; suffix: "%"
                        onMoved: function(v) { ConfigService.applyScreenShader(ConfigService.activeShader, v / 100.0); }
                    }
                }
            }
        }
    }
}
