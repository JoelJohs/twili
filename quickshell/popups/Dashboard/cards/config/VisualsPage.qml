import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - VisualsPage (Story 11.2: Estilo y Apariencia)
// Comprehensive configuration hub for Liquid Glass, Colors & Themes,
// and Hyprland live window geometry with hypr_overrides.conf persistence.
// ============================================================

Item {
    id: root

    property var uiFonts: ["sans-serif"]
    property var monoFonts: ["monospace"]
    property string openFontRole: ""
    property string fontSearch: ""
    property bool sddmPickerOpen: false

    onVisibleChanged: {
        if (visible && uiFonts.length <= 1) {
            fontScanProc.running = true;
        }
        if (!visible) {
            openFontRole = "";
            fontSearch = "";
        }
    }

    Process {
        id: fontScanProc
        command: [
            "bash", "-c",
            "python3 -c \"import subprocess,json; "
            + "u=sorted({l.split(',')[0].strip() for l in subprocess.check_output(['fc-list',':','family'],text=True).splitlines() if l.strip()}); "
            + "m=sorted({l.split(',')[0].strip() for l in subprocess.check_output(['fc-list',':spacing=100','family'],text=True).splitlines() if l.strip()}); "
            + "print(json.dumps({'ui':['sans-serif']+u,'mono':['monospace']+m}))\""
        ]
        running: false
        stdout: SplitParser {
            onRead: data => {
                try {
                    const d = JSON.parse(data.trim());
                    if (Array.isArray(d.ui) && d.ui.length > 0) root.uiFonts = d.ui;
                    if (Array.isArray(d.mono) && d.mono.length > 0) root.monoFonts = d.mono;
                } catch (e) {}
            }
        }
    }

    Flickable {
        id: flickable
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: contentCol
            width: parent.width
            spacing: 18

            // ══════════════════════════════════════════════════════════
            // BLOQUE 1: SUPERFICIES Y CRISTAL
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Transparencia y Superficies" : "Transparency & Surfaces"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es"
                            ? "Ajusta el nivel de cristal translúcido en la shell y ventanas."
                            : "Adjust translucent glass and opacity for shell and windows."
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Card 1: Shell Liquid Glass
                Rectangle {
                    width: parent.width
                    implicitHeight: shellGlassCol.implicitHeight + 28
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: shellGlassCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Row 1: Master Switch
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Liquid Glass en la Shell" : "Shell Liquid Glass"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: Theme.shellLiquidEnabled
                                        ? (I18n.lang === "es" ? "Efecto de cristal translúcido en barra y dashboard." : "Translucent glass active on bar and dashboard.")
                                        : (I18n.lang === "es" ? "Superficie sólida opaca." : "Solid opaque surface.")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: Theme.shellLiquidEnabled ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: Theme.shellLiquidEnabled ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Theme.shellLiquidEnabled ? 22 : 4
                                    color: Theme.shellLiquidEnabled ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Theme.setShellLiquidEnabled(!Theme.shellLiquidEnabled)
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.18 }

                        // Row 2: Shell Opacity Slider (45% .. 100%)
                        Column {
                            width: parent.width
                            spacing: 8
                            opacity: Theme.shellLiquidEnabled ? 1.0 : 0.40

                            Behavior on opacity { NumberAnimation { duration: 150 } }

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: I18n.lang === "es" ? "Opacidad de Paneles y Barra" : "Shell Surface Opacity"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }

                                Text {
                                    text: Math.round(Theme.shellLiquidOpacity * 100) + "%"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.accent
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 8
                                radius: 4
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, (Theme.shellLiquidOpacity - 0.45) / 0.55))
                                    height: parent.height
                                    radius: 4
                                    color: Theme.accent
                                }

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width, (parent.width * Math.max(0, Math.min(1, (Theme.shellLiquidOpacity - 0.45) / 0.55))) - width / 2))
                                    color: "#ffffff"
                                    border.color: Theme.accent
                                    border.width: 2
                                    visible: Theme.shellLiquidEnabled
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true
                                    enabled: Theme.shellLiquidEnabled

                                    function updateOpacity(mouse) {
                                        var raw = 0.45 + (mouse.x / parent.width) * 0.55;
                                        Theme.setShellLiquidOpacity(Math.max(0.45, Math.min(1.0, raw)));
                                    }
                                    onPressed: mouse => updateOpacity(mouse)
                                    onPositionChanged: mouse => { if (pressed) updateOpacity(mouse); }
                                }
                            }
                        }

                        // Row 3: Quick Presets (Segmented Pills)
                        Row {
                            spacing: 8
                            opacity: Theme.shellLiquidEnabled ? 1.0 : 0.40
                            Behavior on opacity { NumberAnimation { duration: 150 } }

                            readonly property var presets: [
                                { label: I18n.lang === "es" ? "Sutil" : "Subtle", opacity: 0.88, bevel: 0.12 },
                                { label: I18n.lang === "es" ? "Equilibrado" : "Balanced", opacity: 0.75, bevel: 0.22 },
                                { label: I18n.lang === "es" ? "Puro" : "Pure", opacity: 0.60, bevel: 0.32 }
                            ]

                            Repeater {
                                model: parent.presets

                                delegate: Rectangle {
                                    id: presetDelegate
                                    required property var modelData
                                    width: 100
                                    height: 26
                                    radius: 13
                                    readonly property bool isCurrent: Math.abs(Theme.shellLiquidOpacity - presetDelegate.modelData.opacity) < 0.04
                                    color: isCurrent ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20) : Qt.rgba(1, 1, 1, 0.05)
                                    border.color: isCurrent ? Theme.accent : "transparent"
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: presetDelegate.modelData.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: presetDelegate.isCurrent
                                        color: presetDelegate.isCurrent ? Theme.accent : Theme.textMuted
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: Theme.shellLiquidEnabled
                                        onClicked: {
                                            Theme.setShellLiquidOpacity(presetDelegate.modelData.opacity);
                                            Theme.setShellCrystalIntensity(presetDelegate.modelData.bevel);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Card 2: Terminal / Windows Liquid Glass
                Rectangle {
                    width: parent.width
                    implicitHeight: termGlassCol.implicitHeight + 28
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: termGlassCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Row 1: Terminal Master Switch
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Transparencia en Ventanas" : "Window Translucency"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: Theme.terminalLiquidEnabled
                                        ? (I18n.lang === "es" ? "Opacidad y desenfoque de fondo en Kitty y terminales." : "Translucent terminal with background blur.")
                                        : (I18n.lang === "es" ? "Ventanas 100% sólidas sin transparencia." : "Windows 100% solid.")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: Theme.terminalLiquidEnabled ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: Theme.terminalLiquidEnabled ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Theme.terminalLiquidEnabled ? 22 : 4
                                    color: Theme.terminalLiquidEnabled ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Theme.setTerminalLiquidEnabled(!Theme.terminalLiquidEnabled)
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.18 }

                        // Row 2: Terminal Opacity Slider (70% .. 100%)
                        Column {
                            width: parent.width
                            spacing: 8
                            opacity: Theme.terminalLiquidEnabled ? 1.0 : 0.40
                            Behavior on opacity { NumberAnimation { duration: 150 } }

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: I18n.lang === "es" ? "Opacidad de Ventana Activa" : "Active Window Opacity"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }

                                Text {
                                    text: Math.round(Theme.terminalLiquidOpacity * 100) + "%"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.accent
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 8
                                radius: 4
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, (Theme.terminalLiquidOpacity - 0.70) / 0.30))
                                    height: parent.height
                                    radius: 4
                                    color: Theme.accent
                                }

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width, (parent.width * Math.max(0, Math.min(1, (Theme.terminalLiquidOpacity - 0.70) / 0.30))) - width / 2))
                                    color: "#ffffff"
                                    border.color: Theme.accent
                                    border.width: 2
                                    visible: Theme.terminalLiquidEnabled
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true
                                    enabled: Theme.terminalLiquidEnabled

                                    function updateTermOpacity(mouse) {
                                        var raw = 0.70 + (mouse.x / parent.width) * 0.30;
                                        Theme.setTerminalLiquidOpacity(Math.max(0.70, Math.min(1.0, raw)));
                                    }
                                    onPressed: mouse => updateTermOpacity(mouse)
                                    onPositionChanged: mouse => { if (pressed) updateTermOpacity(mouse); }
                                }
                            }
                        }

                        // Row 3: Terminal Quick Presets (Segmented Pills)
                        Row {
                            spacing: 8
                            opacity: Theme.terminalLiquidEnabled ? 1.0 : 0.40
                            Behavior on opacity { NumberAnimation { duration: 150 } }

                            readonly property var presets: [
                                { label: I18n.lang === "es" ? "Sutil" : "Subtle", opacity: 0.90 },
                                { label: I18n.lang === "es" ? "Equilibrado" : "Balanced", opacity: 0.80 },
                                { label: I18n.lang === "es" ? "Puro" : "Pure", opacity: 0.70 }
                            ]

                            Repeater {
                                model: parent.presets

                                delegate: Rectangle {
                                    id: termPresetDelegate
                                    required property var modelData
                                    width: 100
                                    height: 26
                                    radius: 13
                                    readonly property bool isCurrent: Math.abs(Theme.terminalLiquidOpacity - termPresetDelegate.modelData.opacity) < 0.04
                                    color: isCurrent ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20) : Qt.rgba(1, 1, 1, 0.05)
                                    border.color: isCurrent ? Theme.accent : "transparent"
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: termPresetDelegate.modelData.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: termPresetDelegate.isCurrent
                                        color: termPresetDelegate.isCurrent ? Theme.accent : Theme.textMuted
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: Theme.terminalLiquidEnabled
                                        onClicked: Theme.setTerminalLiquidOpacity(termPresetDelegate.modelData.opacity)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // BLOQUE 2: PALETA DE COLOR Y TEMATIZACIÓN
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Esquema de Color & Temas" : "Color Scheme & Theming"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es"
                            ? "Alternancia entre extracción dinámica con Matugen y paletas fijas de la comunidad."
                            : "Switch between Matugen dynamic wallpaper extraction and curated community palettes."
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Card 3: Modes & Dynamic Override
                Rectangle {
                    width: parent.width
                    implicitHeight: themeModeCol.implicitHeight + 28
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: themeModeCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Row 1: Dark vs Light Mode
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Modo del Sistema" : "System Mode"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es"
                                        ? "Fija el tema en modo oscuro o claro garantizando contraste WCAG."
                                        : "Lock theme in dark or light mode with WCAG contrast."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Row {
                                spacing: 6

                                // Dark button
                                Rectangle {
                                    id: darkBtn
                                    width: 90
                                    height: 30
                                    radius: 8
                                    readonly property bool active: Theme.activeMode === "dark"
                                    color: active ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                    border.color: active ? Theme.accent : Theme.outlineVariant
                                    border.width: 1

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 5
                                        Text { font.family: Theme.iconFont; font.pixelSize: 12; color: darkBtn.active ? Theme.textOnPrimary : Theme.textMuted; text: "󰃭" }
                                        Text { text: I18n.lang === "es" ? "Oscuro" : "Dark"; font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: darkBtn.active ? Theme.textOnPrimary : Theme.textPrimary }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Quickshell.execDetached(["twili", "theme", "mode", "dark"])
                                    }
                                }

                                // Light button
                                Rectangle {
                                    id: lightBtn
                                    width: 90
                                    height: 30
                                    radius: 8
                                    readonly property bool active: Theme.activeMode === "light"
                                    color: active ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                    border.color: active ? Theme.accent : Theme.outlineVariant
                                    border.width: 1

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 5
                                        Text { font.family: Theme.iconFont; font.pixelSize: 12; color: lightBtn.active ? Theme.textOnPrimary : Theme.textMuted; text: "󰃮" }
                                        Text { text: I18n.lang === "es" ? "Claro" : "Light"; font.family: Theme.fontDisplay; font.pixelSize: 11; font.bold: true; color: lightBtn.active ? Theme.textOnPrimary : Theme.textPrimary }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Quickshell.execDetached(["twili", "theme", "mode", "light"])
                                    }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 2: Dynamic Theme Override Switch
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: "Dynamic Theme Override (Matugen)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: ConfigService.dynamicThemeOverride
                                        ? (I18n.lang === "es" ? "Sobreescritura activa: usando preset estático fijo." : "Override active: using fixed static preset.")
                                        : (I18n.lang === "es" ? "Extracción viva: la paleta sigue automáticamente al fondo de pantalla." : "Live extraction: palette dynamically follows current wallpaper.")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: !ConfigService.dynamicThemeOverride ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: !ConfigService.dynamicThemeOverride ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: !ConfigService.dynamicThemeOverride ? 22 : 4
                                    color: !ConfigService.dynamicThemeOverride ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.dynamicThemeOverride = !ConfigService.dynamicThemeOverride;
                                        if (!ConfigService.dynamicThemeOverride) {
                                            Quickshell.execDetached(["twili", "theme", "preset", "auto"]);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Card 4: Curated Palettes Grid
                Rectangle {
                    width: parent.width
                    implicitHeight: paletteCol.implicitHeight + 28
                    height: implicitHeight
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: paletteCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        Text {
                            text: I18n.lang === "es" ? "Paletas Fijas de la Comunidad" : "Curated Community Palettes"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        GridLayout {
                            id: paletteGrid
                            width: parent.width
                            columns: 3
                            rowSpacing: 8
                            columnSpacing: 8

                            readonly property var themes: [
                                { name: "Catppuccin Mocha", id: "mocha",      bg: "#1e1e2e", pri: "#89b4fa", sec: "#f5c2e7" },
                                { name: "Tokyo Night",      id: "tokyonight", bg: "#1a1b26", pri: "#7aa2f7", sec: "#bb9af7" },
                                { name: "Rosé Pine",        id: "rosepine",   bg: "#191724", pri: "#eb6f92", sec: "#9ccfd8" },
                                { name: "Gruvbox Material", id: "gruvbox",    bg: "#282828", pri: "#ebdbb2", sec: "#d79921" },
                                { name: "Nord Frost",       id: "nord",       bg: "#2e3440", pri: "#88c0d0", sec: "#81a1c1" },
                                { name: "Dracula Purple",   id: "dracula",    bg: "#282a36", pri: "#bd93f9", sec: "#ff79c6" }
                            ]

                            Repeater {
                                model: paletteGrid.themes

                                delegate: Rectangle {
                                    id: paletteDelegate
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 52
                                    radius: 10
                                    readonly property bool isSelected: ConfigService.themePreset === paletteDelegate.modelData.id
                                    color: isSelected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Qt.rgba(1, 1, 1, 0.05)
                                    border.color: isSelected ? Theme.accent : Theme.outlineVariant
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        // Swatches dots
                                        Row {
                                            spacing: -4
                                            Rectangle { width: 18; height: 18; radius: 9; color: paletteDelegate.modelData.bg; border.color: "#ffffff"; border.width: 1 }
                                            Rectangle { width: 18; height: 18; radius: 9; color: paletteDelegate.modelData.pri; border.color: "#ffffff"; border.width: 1 }
                                            Rectangle { width: 18; height: 18; radius: 9; color: paletteDelegate.modelData.sec; border.color: "#ffffff"; border.width: 1 }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: paletteDelegate.modelData.name
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: paletteDelegate.modelData.id
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                color: Theme.textMuted
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ConfigService.themePreset = paletteDelegate.modelData.id;
                                            ConfigService.dynamicThemeOverride = true;
                                            Quickshell.execDetached(["twili", "theme", "preset", paletteDelegate.modelData.id]);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // BLOQUE 3: GEOMETRÍA DE VENTANAS Y COMPOSITOR (HYPRLAND)
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Geometría de Ventanas (Hyprland)" : "Window Geometry (Hyprland)"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es"
                            ? "Ajustes en vivo de márgenes, redondeo y sombras persistidos en ~/.local/state/twili/hypr_overrides.conf."
                            : "Live tuning of gaps, rounding, and shadows persisted to ~/.local/state/twili/hypr_overrides.conf."
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Card 5: Gaps, Rounding & Borders
                Rectangle {
                    width: parent.width
                    implicitHeight: geomCol.implicitHeight + 28
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: geomCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Gaps In (0 .. 20)
                        Column {
                            width: parent.width
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: I18n.lang === "es" ? "Gaps Internos (gaps_in)" : "Inner Gaps (gaps_in)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }

                                Row {
                                    spacing: 4
                                    Rectangle {
                                        width: 44
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.color: gapsInInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        TextInput {
                                            id: gapsInInput
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.accent
                                            selectByMouse: true
                                            validator: IntValidator { bottom: 0; top: 20 }
                                            text: !activeFocus ? ConfigService.hyprGapsIn : text
                                            onEditingFinished: {
                                                var val = parseInt(text, 10);
                                                if (!isNaN(val)) {
                                                    val = Math.max(0, Math.min(20, val));
                                                    text = val;
                                                    ConfigService.hyprGapsIn = val;
                                                    ConfigService.applyHyprGeometry();
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "px"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, ConfigService.hyprGapsIn / 20.0))
                                    height: parent.height
                                    radius: 3
                                    color: Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true

                                    function updateGapsIn(mouse) {
                                        var val = Math.max(0, Math.min(20, Math.round((mouse.x / parent.width) * 20)));
                                        ConfigService.hyprGapsIn = val;
                                        ConfigService.applyHyprGeometry();
                                    }
                                    onPressed: mouse => updateGapsIn(mouse)
                                    onPositionChanged: mouse => { if (pressed) updateGapsIn(mouse); }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Gaps Out (0 .. 30)
                        Column {
                            width: parent.width
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: I18n.lang === "es" ? "Gaps Externos (gaps_out)" : "Outer Gaps (gaps_out)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }

                                Row {
                                    spacing: 4
                                    Rectangle {
                                        width: 44
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.color: gapsOutInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        TextInput {
                                            id: gapsOutInput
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
                                            text: !activeFocus ? ConfigService.hyprGapsOut : text
                                            onEditingFinished: {
                                                var val = parseInt(text, 10);
                                                if (!isNaN(val)) {
                                                    val = Math.max(0, Math.min(30, val));
                                                    text = val;
                                                    ConfigService.hyprGapsOut = val;
                                                    ConfigService.applyHyprGeometry();
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "px"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, ConfigService.hyprGapsOut / 30.0))
                                    height: parent.height
                                    radius: 3
                                    color: Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true

                                    function updateGapsOut(mouse) {
                                        var val = Math.max(0, Math.min(30, Math.round((mouse.x / parent.width) * 30)));
                                        ConfigService.hyprGapsOut = val;
                                        ConfigService.applyHyprGeometry();
                                    }
                                    onPressed: mouse => updateGapsOut(mouse)
                                    onPositionChanged: mouse => { if (pressed) updateGapsOut(mouse); }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Rounding (0 .. 30)
                        Column {
                            width: parent.width
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: I18n.lang === "es" ? "Radio de Curvatura (rounding)" : "Window Corner Rounding (rounding)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }

                                Row {
                                    spacing: 4
                                    Rectangle {
                                        width: 44
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.color: roundingInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        TextInput {
                                            id: roundingInput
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
                                            text: !activeFocus ? ConfigService.hyprRounding : text
                                            onEditingFinished: {
                                                var val = parseInt(text, 10);
                                                if (!isNaN(val)) {
                                                    val = Math.max(0, Math.min(30, val));
                                                    text = val;
                                                    ConfigService.hyprRounding = val;
                                                    ConfigService.applyHyprGeometry();
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "px"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, ConfigService.hyprRounding / 30.0))
                                    height: parent.height
                                    radius: 3
                                    color: Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true

                                    function updateRounding(mouse) {
                                        var val = Math.max(0, Math.min(30, Math.round((mouse.x / parent.width) * 30)));
                                        ConfigService.hyprRounding = val;
                                        ConfigService.applyHyprGeometry();
                                    }
                                    onPressed: mouse => updateRounding(mouse)
                                    onPositionChanged: mouse => { if (pressed) updateRounding(mouse); }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Border Size (0 .. 6)
                        Column {
                            width: parent.width
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: I18n.lang === "es" ? "Grosor de Borde (border_size)" : "Window Border Width (border_size)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }

                                Row {
                                    spacing: 4
                                    Rectangle {
                                        width: 44
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.color: borderSizeInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        TextInput {
                                            id: borderSizeInput
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.accent
                                            selectByMouse: true
                                            validator: IntValidator { bottom: 0; top: 6 }
                                            text: !activeFocus ? ConfigService.hyprBorderSize : text
                                            onEditingFinished: {
                                                var val = parseInt(text, 10);
                                                if (!isNaN(val)) {
                                                    val = Math.max(0, Math.min(6, val));
                                                    text = val;
                                                    ConfigService.hyprBorderSize = val;
                                                    ConfigService.applyHyprGeometry();
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "px"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, ConfigService.hyprBorderSize / 6.0))
                                    height: parent.height
                                    radius: 3
                                    color: Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true

                                    function updateBorder(mouse) {
                                        var val = Math.max(0, Math.min(6, Math.round((mouse.x / parent.width) * 6)));
                                        ConfigService.hyprBorderSize = val;
                                        ConfigService.applyHyprGeometry();
                                    }
                                    onPressed: mouse => updateBorder(mouse)
                                    onPositionChanged: mouse => { if (pressed) updateBorder(mouse); }
                                }
                            }
                        }
                    }
                }

                // Card 6: Shadows & Kawase Blur
                Rectangle {
                    width: parent.width
                    implicitHeight: shadowCol.implicitHeight + 28
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: shadowCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Row 0: GPU Eco Tuning Switch (Vega 3)
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Ahorro GPU (Blur y Sombras Vega 3)" : "GPU Power Saving (Vega 3 Blur & Shadows)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es"
                                        ? "Blur ligero (passes=2, size=6, xray) y sombras suaves (render_power=2) optimizados para Radeon Vega 3."
                                        : "Lightweight blur (passes=2, size=6, xray), and soft shadows (render_power=2) optimized for Radeon Vega 3."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: ConfigService.gpuEcoTuning ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: ConfigService.gpuEcoTuning ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: ConfigService.gpuEcoTuning ? 22 : 4
                                    color: ConfigService.gpuEcoTuning ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.gpuEcoTuning = !ConfigService.gpuEcoTuning;
                                        ConfigService.applyHyprGeometry();
                                    }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 1: Shadows Switch
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Sombras en Ventanas (decoration:shadow)" : "Window Shadows (decoration:shadow)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es"
                                        ? "Sombra suave bajo ventanas flotantes y en mosaico."
                                        : "Smooth drop shadow underneath floating and tiled windows."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: ConfigService.hyprShadowEnabled ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: ConfigService.hyprShadowEnabled ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: ConfigService.hyprShadowEnabled ? 22 : 4
                                    color: ConfigService.hyprShadowEnabled ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.hyprShadowEnabled = !ConfigService.hyprShadowEnabled;
                                        ConfigService.applyHyprGeometry();
                                    }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 2: Shadow Range Slider (0 .. 40)
                        Column {
                            width: parent.width
                            spacing: 6
                            opacity: ConfigService.hyprShadowEnabled ? 1.0 : 0.45

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: I18n.lang === "es" ? "Rango de Sombra (shadow:range)" : "Shadow Range (shadow:range)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }

                                Row {
                                    spacing: 4
                                    Rectangle {
                                        width: 44
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.color: shadowRangeInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        TextInput {
                                            id: shadowRangeInput
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.accent
                                            selectByMouse: true
                                            validator: IntValidator { bottom: 0; top: 40 }
                                            text: !activeFocus ? ConfigService.hyprShadowRange : text
                                            onEditingFinished: {
                                                var val = parseInt(text, 10);
                                                if (!isNaN(val)) {
                                                    val = Math.max(0, Math.min(40, val));
                                                    text = val;
                                                    ConfigService.hyprShadowRange = val;
                                                    ConfigService.applyHyprGeometry();
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "px"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, ConfigService.hyprShadowRange / 40.0))
                                    height: parent.height
                                    radius: 3
                                    color: Theme.accent
                                }

                                Rectangle {
                                    x: Math.max(0, Math.min(parent.width - 12, (parent.width * Math.max(0, Math.min(1, ConfigService.hyprShadowRange / 40.0))) - 6))
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 12
                                    height: 12
                                    radius: 6
                                    color: "#FFFFFF"
                                    visible: ConfigService.hyprShadowEnabled
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true
                                    enabled: ConfigService.hyprShadowEnabled

                                    function updateShadowRange(mouse) {
                                        var val = Math.max(0, Math.min(40, Math.round((mouse.x / parent.width) * 40)));
                                        ConfigService.hyprShadowRange = val;
                                        ConfigService.applyHyprGeometry();
                                    }
                                    onPressed: mouse => updateShadowRange(mouse)
                                    onPositionChanged: mouse => { if (pressed) updateShadowRange(mouse); }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 3: Focus Mode Active Toggle
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Focus Mode Activo" : "Focus Mode Active"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es"
                                        ? "Oculta la barra superior y la revela al acercar el puntero al borde."
                                        : "Hides the top bar and reveals it on top-edge hover."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: ConfigService.focusModeActive ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: ConfigService.focusModeActive ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: ConfigService.focusModeActive ? 22 : 4
                                    color: ConfigService.focusModeActive ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ConfigService.toggleFocusMode()
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 4: Focus Mode On Boot Toggle
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Iniciar siempre en Focus Mode" : "Always start in Focus Mode"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es"
                                        ? "Arranca la sesión con la barra oculta automáticamente."
                                        : "Automatically hide the top bar on session startup."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: ConfigService.focusModeOnBoot ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: ConfigService.focusModeOnBoot ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: ConfigService.focusModeOnBoot ? 22 : 4
                                    color: ConfigService.focusModeOnBoot ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ConfigService.focusModeOnBoot = !ConfigService.focusModeOnBoot
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 5: Multi-Monitor Topology Selector
                        ColumnLayout {
                            width: parent.width
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: I18n.lang === "es" ? "Proyección Multi-Monitor" : "Multi-Monitor Projection"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        text: (I18n.lang === "es" ? "Salida activa: " : "Active output: ")
                                            + (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "eDP-1")
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: openDispTxt.implicitWidth + 14
                                    Layout.preferredHeight: 24
                                    radius: 12
                                    color: Theme.surfaceHigh
                                    border.color: Theme.cardBorder
                                    border.width: 1

                                    Text {
                                        id: openDispTxt
                                        anchors.centerIn: parent
                                        text: I18n.lang === "es" ? "Selector" : "Modal"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Popups.dashboardOpen = false;
                                            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "close"]);
                                            Popups.displayOpen = true;
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: [
                                        { id: "internal", label: I18n.lang === "es" ? "Solo PC" : "PC only", needsExt: false },
                                        { id: "mirror", label: I18n.lang === "es" ? "Duplicar" : "Mirror", needsExt: true },
                                        { id: "extend", label: I18n.lang === "es" ? "Extender" : "Extend", needsExt: true },
                                        { id: "external", label: I18n.lang === "es" ? "Externa" : "External", needsExt: true }
                                    ]

                                    delegate: Rectangle {
                                        id: dispSeg
                                        required property var modelData
                                        required property int index
                                        readonly property bool active: ConfigService.displayTopology === dispSeg.modelData.id
                                        readonly property bool disabled: dispSeg.modelData.needsExt && (!Hyprland.monitors || Hyprland.monitors.values.length < 2)

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 28
                                        radius: 8
                                        color: dispSeg.active
                                            ? Theme.accent
                                            : (dispMouse.containsMouse && !dispSeg.disabled ? Theme.surfaceHigh : Theme.surfaceLow)
                                        border.color: dispSeg.active ? Theme.accent : Theme.cardBorder
                                        border.width: 1
                                        opacity: dispSeg.disabled ? 0.45 : 1.0

                                        Text {
                                            anchors.centerIn: parent
                                            text: dispSeg.modelData.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
                                            font.bold: dispSeg.active
                                            color: dispSeg.active ? Theme.textOnPrimary : Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: dispMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !dispSeg.disabled
                                            cursorShape: dispSeg.disabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                                            onClicked: ConfigService.applyDisplayTopology(dispSeg.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // SECCIÓN 4: SHADERS GLSL Y TIPOGRAFÍA (v1.1 #4 & #11)
            // ══════════════════════════════════════════════════════════
            Rectangle {
                width: parent.width
                height: extraVisualsCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.surfaceHigh
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: extraVisualsCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    Text {
                        text: I18n.lang === "es" ? "Shaders GLSL de Pantalla" : "Screen GLSL Shaders"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 4
                        columnSpacing: 6
                        rowSpacing: 6

                        Repeater {
                            model: [
                                { id: "", label: "Ninguno", swatch: "#36333a", icon: "󰅖" },
                                { id: "Chroma", label: "Chroma", swatch: "#e06c75", icon: "󰏘" },
                                { id: "Grayscale", label: "Grayscale", swatch: "#8b949e", icon: "󰚀" },
                                { id: "HDR", label: "HDR", swatch: "#e5c07b", icon: "󰃠" },
                                { id: "HighContrast", label: "Contrast", swatch: "#61afef", icon: "󰆗" },
                                { id: "invert-colors", label: "Invert", swatch: "#c678dd", icon: "󰌁" },
                                { id: "Sepia", label: "Sepia", swatch: "#d19a66", icon: "󰋫" }
                            ]

                            delegate: Rectangle {
                                id: shPill
                                required property var modelData
                                required property int index
                                readonly property bool active: ConfigService.activeShader === shPill.modelData.id

                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: 8
                                color: shPill.active ? Theme.accent : (shMouse.containsMouse ? Theme.surfaceContainer : Theme.surfaceLow)
                                border.color: shPill.active ? Theme.accent : Theme.cardBorder
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Rectangle {
                                        Layout.preferredWidth: 10
                                        Layout.preferredHeight: 10
                                        radius: 5
                                        color: shPill.modelData.swatch
                                    }

                                    Text {
                                        text: shPill.modelData.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        font.bold: shPill.active
                                        color: shPill.active ? Theme.textOnPrimary : Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: shMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ConfigService.applyScreenShader(shPill.modelData.id, ConfigService.shaderIntensity)
                                }
                            }
                        }
                    }

                    // Slider de intensidad (visible si hay shader activo)
                    ColumnLayout {
                        visible: ConfigService.activeShader !== ""
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: I18n.lang === "es" ? "Intensidad del Shader" : "Shader Intensity"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.textSecondary
                                Layout.fillWidth: true
                            }
                            Text {
                                text: Math.round(ConfigService.shaderIntensity * 100) + "%"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.accent
                            }
                        }

                        Rectangle {
                            id: visShaderTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            color: Theme.surfaceLow

                            Rectangle {
                                width: Math.max(8, parent.width * ((ConfigService.shaderIntensity - 0.1) / 0.9))
                                height: parent.height
                                radius: 4
                                color: Theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                function updateIntensity(mx) {
                                    const pct = Math.max(0.0, Math.min(1.0, mx / visShaderTrack.width));
                                    ConfigService.applyScreenShader(ConfigService.activeShader, 0.1 + pct * 0.9);
                                }
                                onPressed: e => updateIntensity(e.x)
                                onPositionChanged: e => { if (pressed) updateIntensity(e.x); }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.cardBorder
                    }

                    // Tipografía por rol (Selector buscable estilo Caelestia)
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: I18n.lang === "es" ? "Tipografía del Sistema" : "System Typography"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            Layout.preferredWidth: resetFontLbl.implicitWidth + 14
                            Layout.preferredHeight: 22
                            radius: 6
                            color: resetFontMouse.containsMouse ? Theme.surfaceContainer : Theme.surfaceLow
                            border.color: Theme.cardBorder
                            border.width: 1
                            Text {
                                id: resetFontLbl
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "Restablecer" : "Reset"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                            MouseArea {
                                id: resetFontMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ConfigService.uiFontFamily = "sans-serif";
                                    ConfigService.monoFontFamily = "monospace";
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [
                                { role: "ui", title: "UI / Interfaz", current: ConfigService.uiFontFamily },
                                { role: "mono", title: "Monospace / Código", current: ConfigService.monoFontFamily }
                            ]

                            delegate: Rectangle {
                                id: fontRolePill
                                required property var modelData
                                required property int index
                                readonly property bool isOpen: root.openFontRole === fontRolePill.modelData.role

                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                radius: 8
                                color: fontRolePill.isOpen ? Theme.surfaceContainer : Theme.surfaceLow
                                border.color: fontRolePill.isOpen ? Theme.accent : Theme.cardBorder
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 6

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            text: fontRolePill.modelData.title
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                        Text {
                                            text: fontRolePill.modelData.current
                                            font.family: fontRolePill.modelData.current
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Text {
                                        text: fontRolePill.isOpen ? "▴" : "▾"
                                        font.pixelSize: 12
                                        color: fontRolePill.isOpen ? Theme.accent : Theme.textSecondary
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (fontRolePill.isOpen) {
                                            root.openFontRole = "";
                                        } else {
                                            root.fontSearch = "";
                                            fontFilterInput.text = "";
                                            root.openFontRole = fontRolePill.modelData.role;
                                            Qt.callLater(() => fontFilterInput.forceActiveFocus());
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Lista desplegable con buscador y vista previa real por fuente
                    Rectangle {
                        visible: root.openFontRole !== ""
                        Layout.fillWidth: true
                        Layout.preferredHeight: 175
                        radius: 8
                        color: Theme.surfaceLow
                        border.color: Theme.accent
                        border.width: 1
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: 6
                                color: Theme.surfaceContainer
                                border.color: fontFilterInput.activeFocus ? Theme.accent : Theme.cardBorder
                                border.width: 1

                                TextInput {
                                    id: fontFilterInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    color: Theme.textPrimary
                                    clip: true
                                    onTextChanged: root.fontSearch = text.trim().toLowerCase()

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !fontFilterInput.text && !fontFilterInput.activeFocus
                                        text: I18n.lang === "es" ? "Filtrar fuente instalada..." : "Filter installed font..."
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        color: Theme.textSecondary
                                    }
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 3
                                boundsBehavior: Flickable.StopAtBounds
                                model: {
                                    const src = root.openFontRole === "mono" ? root.monoFonts : root.uiFonts;
                                    const q = root.fontSearch;
                                    return q ? src.filter(f => f.toLowerCase().indexOf(q) !== -1) : src;
                                }

                                delegate: Rectangle {
                                    id: fRow
                                    required property string modelData
                                    readonly property bool selected: (root.openFontRole === "mono" ? ConfigService.monoFontFamily : ConfigService.uiFontFamily) === fRow.modelData

                                    width: ListView.view ? ListView.view.width : 200
                                    height: 28
                                    radius: 6
                                    color: fRow.selected ? Theme.accent : (fMouse.containsMouse ? Theme.surfaceHigh : "transparent")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        Text {
                                            text: fRow.modelData
                                            font.family: fRow.modelData
                                            font.pixelSize: 11
                                            font.bold: fRow.selected
                                            color: fRow.selected ? Theme.textOnPrimary : Theme.textPrimary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            visible: fRow.selected
                                            text: "✔"
                                            font.pixelSize: 10
                                            color: Theme.textOnPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: fMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.openFontRole === "mono") ConfigService.monoFontFamily = fRow.modelData;
                                            else ConfigService.uiFontFamily = fRow.modelData;
                                            root.openFontRole = "";
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Vista previa combinada en vivo
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: 8
                        color: Theme.surfaceLow
                        border.color: Theme.cardBorder
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2
                            Text {
                                text: "UI: AaBbCc 0123 — El veloz murciélago hindú"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "Mono: fn main() { println!(\"Twili v1.1\"); }"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.cardBorder
                    }

                    // Estilo de Bloqueo y Login (Lockscreen / SDDM)
                    Text {
                        text: I18n.lang === "es" ? "Estilo de Bloqueo y Login (Lockscreen / SDDM)" : "Lockscreen & Login Style (Hyprlock / SDDM)"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [
                                { id: "notch-frame",     label: "Marco Muescas",  icon: "󰍹" },
                                { id: "caelestia-bento", label: "Bento Completo", icon: "󰕰" },
                                { id: "minimal-center",  label: "Minimalista",    icon: "󰌾" },
                                { id: "side-card",       label: "Panel Lateral",  icon: "󰕮" }
                            ]

                            delegate: Rectangle {
                                id: lockCard
                                required property var modelData
                                required property int index
                                readonly property bool active: ConfigService.lockscreenPreset === lockCard.modelData.id

                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 8
                                color: lockCard.active ? Theme.accent : (lockMouse.containsMouse ? Theme.surfaceContainer : Theme.surfaceLow)
                                border.color: lockCard.active ? Theme.accent : Theme.cardBorder
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: lockCard.modelData.icon
                                        font.family: Theme.iconFont
                                        font.pixelSize: 13
                                        color: lockCard.active ? Theme.textOnPrimary : Theme.accent
                                    }

                                    Text {
                                        text: lockCard.modelData.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: lockCard.active
                                        color: lockCard.active ? Theme.textOnPrimary : Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: lockMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ConfigService.setLockscreenPreset(lockCard.modelData.id)
                                }
                            }
                        }
                    }

                    // Fondo independiente para SDDM (Imagen o Live Wallpaper)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 88
                            Layout.preferredHeight: 50
                            radius: 8
                            color: Theme.surfaceLow
                            border.color: Theme.cardBorder
                            border.width: 1
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: {
                                    const cacheDir = Quickshell.env("XDG_CACHE_HOME") || ((Quickshell.env("HOME") || "") + "/.cache");
                                    return "file://" + cacheDir + "/twili/sddm_wallpaper_blurred.png";
                                }
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 176
                                sourceSize.height: 100
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: I18n.lang === "es" ? "Fondo de Login (SDDM)" : "SDDM Login Background"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            Text {
                                text: ConfigService.sddmWallpaperPath !== ""
                                    ? ConfigService.sddmWallpaperPath.split("/").pop()
                                    : (I18n.lang === "es" ? "Sigue el wallpaper actual" : "Follows active wallpaper")
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: chgSddmLbl.implicitWidth + 18
                            Layout.preferredHeight: 30
                            radius: 8
                            color: root.sddmPickerOpen ? Theme.accent : Theme.surfaceLow
                            border.color: root.sddmPickerOpen ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            Text {
                                id: chgSddmLbl
                                anchors.centerIn: parent
                                text: "Cambiar imagen SDDM"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                font.bold: true
                                color: root.sddmPickerOpen ? Theme.textOnPrimary : Theme.textPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.sddmPickerOpen = !root.sddmPickerOpen
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: applySddmLbl.implicitWidth + 18
                            Layout.preferredHeight: 30
                            radius: 8
                            color: Theme.accent

                            Text {
                                id: applySddmLbl
                                anchors.centerIn: parent
                                text: "Aplicar a SDDM"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textOnPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ConfigService.syncSddmTheme()
                            }
                        }
                    }

                    // Selector compacto de fondos para SDDM (incluye Live Wallpapers)
                    Rectangle {
                        visible: root.sddmPickerOpen
                        Layout.fillWidth: true
                        Layout.preferredHeight: 110
                        radius: 8
                        color: Theme.surfaceLow
                        border.color: Theme.accent
                        border.width: 1
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Elige imagen o live wallpaper para SDDM:"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textSecondary
                                    Layout.fillWidth: true
                                }
                                Rectangle {
                                    Layout.preferredWidth: resetBgLbl.implicitWidth + 14
                                    Layout.preferredHeight: 22
                                    radius: 6
                                    color: Theme.surfaceContainer
                                    border.color: Theme.cardBorder
                                    border.width: 1
                                    Text {
                                        id: resetBgLbl
                                        anchors.centerIn: parent
                                        text: "Usar fondo actual"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        color: Theme.accent
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ConfigService.setSddmWallpaper("");
                                            root.sddmPickerOpen = false;
                                        }
                                    }
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                orientation: ListView.Horizontal
                                spacing: 8
                                clip: true
                                model: WallpaperService.wallpapers || []

                                delegate: Rectangle {
                                    id: sddmWallItem
                                    required property var modelData
                                    required property int index
                                    readonly property bool sel: ConfigService.sddmWallpaperPath === sddmWallItem.modelData.path

                                    width: 112
                                    height: 64
                                    radius: 6
                                    color: Theme.surfaceHigh
                                    border.color: sddmWallItem.sel ? Theme.accent : Theme.cardBorder
                                    border.width: sddmWallItem.sel ? 2 : 1
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: sddmWallItem.modelData.thumb ? ("file://" + sddmWallItem.modelData.thumb) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        sourceSize.width: 224
                                        sourceSize.height: 128
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ConfigService.setSddmWallpaper(sddmWallItem.modelData.path || "");
                                            root.sddmPickerOpen = false;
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
