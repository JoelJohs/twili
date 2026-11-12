import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - VisualsPage (Story 11.2: Estilo y Apariencia)
// Comprehensive configuration hub for Liquid Glass, Colors & Themes,
// and Hyprland live window geometry with hypr_overrides.conf persistence.
// ============================================================

Item {
    id: root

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
            // BLOQUE 1: MOTOR LIQUID GLASS (TWILI CORE)
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Motor Liquid Glass (Translucidez & Bisel)" : "Liquid Glass Engine (Translucency & Bevel)"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es"
                            ? "Control desacoplado de opacidad acrílica y refracción especular de la Shell y Terminal."
                            : "Decoupled opacity and specular crystal bevel controls for Twili Shell and Terminal."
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
                                        ? (I18n.lang === "es" ? "Efecto acrílico y bisel translúcido activo en barra y dashboard." : "Acrylic blur and specular highlight active.")
                                        : (I18n.lang === "es" ? "Superficie sólida opaca de alto rendimiento." : "Solid opaque high-performance surface.")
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

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 2: Shell Opacity Slider (60% .. 100%)
                        Column {
                            width: parent.width
                            spacing: 6
                            opacity: Theme.shellLiquidEnabled ? 1.0 : 0.45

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

                                Row {
                                    spacing: 4
                                    Rectangle {
                                        width: 44
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.color: shellOpInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        TextInput {
                                            id: shellOpInput
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.accent
                                            selectByMouse: true
                                            validator: IntValidator { bottom: 45; top: 100 }
                                            text: !activeFocus ? Math.round(Theme.shellLiquidOpacity * 100) : text
                                            onEditingFinished: {
                                                var val = parseInt(text, 10);
                                                if (!isNaN(val)) {
                                                    val = Math.max(45, Math.min(100, val));
                                                    text = val;
                                                    Theme.setShellLiquidOpacity(val / 100.0);
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "%"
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
                                    width: parent.width * Math.max(0, Math.min(1, (Theme.shellLiquidOpacity - 0.45) / 0.55))
                                    height: parent.height
                                    radius: 3
                                    color: Theme.accent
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

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 3: Quick Presets
                        Row {
                            spacing: 8
                            opacity: Theme.shellLiquidEnabled ? 1.0 : 0.45

                            readonly property var presets: [
                                { label: I18n.lang === "es" ? "Sutil" : "Subtle", opacity: 0.88, bevel: 0.12 },
                                { label: I18n.lang === "es" ? "Equilibrado" : "Balanced", opacity: 0.75, bevel: 0.22 },
                                { label: I18n.lang === "es" ? "Cristal Puro" : "Pure Crystal", opacity: 0.60, bevel: 0.32 }
                            ]

                            Repeater {
                                model: parent.presets

                                delegate: Rectangle {
                                    id: presetDelegate
                                    required property var modelData
                                    width: 120
                                    height: 30
                                    radius: 8
                                    readonly property bool isCurrent: Math.abs(Theme.shellLiquidOpacity - presetDelegate.modelData.opacity) < 0.03
                                    color: isCurrent ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(1, 1, 1, 0.05)
                                    border.color: isCurrent ? Theme.accent : Theme.outlineVariant
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: presetDelegate.modelData.label + " (" + Math.round(presetDelegate.modelData.opacity * 100) + "%)"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        font.bold: parent.isCurrent
                                        color: parent.isCurrent ? Theme.textPrimary : Theme.textMuted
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

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 4: Save Changes
                        RowLayout {
                            width: parent.width

                            Text {
                                id: shellSaveFeedback
                                Layout.fillWidth: true
                                text: ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.accent
                            }

                            Rectangle {
                                Layout.preferredWidth: 140
                                Layout.preferredHeight: 30
                                radius: 8
                                color: saveShellBtnHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Theme.accent
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { font.family: Theme.iconFont; font.pixelSize: 12; color: Theme.accent; text: "󰄬" }
                                    Text {
                                        text: I18n.lang === "es" ? "Guardar Cambios" : "Save Changes"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: saveShellBtnHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.saveLiquidSettings();
                                        shellSaveFeedback.text = I18n.lang === "es" ? "󰄬 Guardado con éxito" : "󰄬 Saved successfully";
                                        shellSaveTimer.restart();
                                    }
                                }
                            }
                        }

                        Timer {
                            id: shellSaveTimer
                            interval: 2500
                            repeat: false
                            onTriggered: shellSaveFeedback.text = ""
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
                                    text: I18n.lang === "es" ? "Translucidez en Ventanas (Kitty & Aplicaciones)" : "Windows & Terminal Translucency"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: Theme.terminalLiquidEnabled
                                        ? (I18n.lang === "es" ? "Regla activa: terminal translúcido con desenfoque de fondo." : "Active rule: translucent terminal with backdrop blur.")
                                        : (I18n.lang === "es" ? "Todas las ventanas 100% sólidas sin transparencia." : "All application windows 100% solid.")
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

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 2: Terminal Opacity Slider (70% .. 100%)
                        Column {
                            width: parent.width
                            spacing: 6
                            opacity: Theme.terminalLiquidEnabled ? 1.0 : 0.45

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

                                Row {
                                    spacing: 4
                                    Rectangle {
                                        width: 44
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.color: termOpInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        TextInput {
                                            id: termOpInput
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.accent
                                            selectByMouse: true
                                            validator: IntValidator { bottom: 70; top: 100 }
                                            text: !activeFocus ? Math.round(Theme.terminalLiquidOpacity * 100) : text
                                            onEditingFinished: {
                                                var val = parseInt(text, 10);
                                                if (!isNaN(val)) {
                                                    val = Math.max(70, Math.min(100, val));
                                                    text = val;
                                                    Theme.setTerminalLiquidOpacity(val / 100.0);
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "%"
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
                                    width: parent.width * Math.max(0, Math.min(1, (Theme.terminalLiquidOpacity - 0.70) / 0.30))
                                    height: parent.height
                                    radius: 3
                                    color: Theme.accent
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

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 3: Terminal Quick Presets
                        Row {
                            spacing: 8
                            opacity: Theme.terminalLiquidEnabled ? 1.0 : 0.45

                            readonly property var presets: [
                                { label: I18n.lang === "es" ? "Sutil" : "Subtle", opacity: 0.90 },
                                { label: I18n.lang === "es" ? "Equilibrado" : "Balanced", opacity: 0.80 },
                                { label: I18n.lang === "es" ? "Cristal Puro" : "Pure Crystal", opacity: 0.70 }
                            ]

                            Repeater {
                                model: parent.presets

                                delegate: Rectangle {
                                    id: termPresetDelegate
                                    required property var modelData
                                    width: 120
                                    height: 30
                                    radius: 8
                                    readonly property bool isCurrent: Math.abs(Theme.terminalLiquidOpacity - termPresetDelegate.modelData.opacity) < 0.03
                                    color: isCurrent ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(1, 1, 1, 0.05)
                                    border.color: isCurrent ? Theme.accent : Theme.outlineVariant
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: termPresetDelegate.modelData.label + " (" + Math.round(termPresetDelegate.modelData.opacity * 100) + "%)"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        font.bold: parent.isCurrent
                                        color: parent.isCurrent ? Theme.textPrimary : Theme.textMuted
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

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 4: Save Changes
                        RowLayout {
                            width: parent.width

                            Text {
                                id: termSaveFeedback
                                Layout.fillWidth: true
                                text: ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.accent
                            }

                            Rectangle {
                                Layout.preferredWidth: 140
                                Layout.preferredHeight: 30
                                radius: 8
                                color: saveTermBtnHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Theme.accent
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { font.family: Theme.iconFont; font.pixelSize: 12; color: Theme.accent; text: "󰄬" }
                                    Text {
                                        text: I18n.lang === "es" ? "Guardar Cambios" : "Save Changes"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: saveTermBtnHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.saveLiquidSettings();
                                        termSaveFeedback.text = I18n.lang === "es" ? "󰄬 Guardado con éxito" : "󰄬 Saved successfully";
                                        termSaveTimer.restart();
                                    }
                                }
                            }
                        }

                        Timer {
                            id: termSaveTimer
                            interval: 2500
                            repeat: false
                            onTriggered: termSaveFeedback.text = ""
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

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 5: Save Geometry Changes
                        RowLayout {
                            width: parent.width

                            Text {
                                id: geomSaveFeedback
                                Layout.fillWidth: true
                                text: ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.accent
                            }

                            Rectangle {
                                Layout.preferredWidth: 140
                                Layout.preferredHeight: 30
                                radius: 8
                                color: saveGeomBtnHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Theme.accent
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { font.family: Theme.iconFont; font.pixelSize: 12; color: Theme.accent; text: "󰄬" }
                                    Text {
                                        text: I18n.lang === "es" ? "Guardar Cambios" : "Save Changes"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: saveGeomBtnHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.applyHyprGeometry();
                                        geomSaveFeedback.text = I18n.lang === "es" ? "󰄬 Guardado con éxito" : "󰄬 Saved successfully";
                                        geomSaveTimer.restart();
                                    }
                                }
                            }
                        }

                        Timer {
                            id: geomSaveTimer
                            interval: 2500
                            repeat: false
                            onTriggered: geomSaveFeedback.text = ""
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
                                    text: I18n.lang === "es" ? "Ahorro GPU (VFR & Blur Optimizado)" : "GPU Power Saving (VFR & Optimized Blur)"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es"
                                        ? "misc:vfr activo, blur ligero (passes=2, size=6, xray) y sombras suaves (render_power=2) para Radeon Vega 3."
                                        : "Active misc:vfr, lightweight blur (passes=2, size=6, xray), and soft shadows (render_power=2) for Radeon Vega 3."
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

                        // Row 3: Save Shadow Changes
                        RowLayout {
                            width: parent.width

                            Text {
                                id: shadowSaveFeedback
                                Layout.fillWidth: true
                                text: ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.accent
                            }

                            Rectangle {
                                Layout.preferredWidth: 140
                                Layout.preferredHeight: 30
                                radius: 8
                                color: saveShadowBtnHover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Theme.accent
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { font.family: Theme.iconFont; font.pixelSize: 12; color: Theme.accent; text: "󰄬" }
                                    Text {
                                        text: I18n.lang === "es" ? "Guardar Cambios" : "Save Changes"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: saveShadowBtnHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.applyHyprGeometry();
                                        shadowSaveFeedback.text = I18n.lang === "es" ? "󰄬 Guardado con éxito" : "󰄬 Saved successfully";
                                        shadowSaveTimer.restart();
                                    }
                                }
                            }
                        }

                        Timer {
                            id: shadowSaveTimer
                            interval: 2500
                            repeat: false
                            onTriggered: shadowSaveFeedback.text = ""
                        }
                    }
                }
            }
        }
    }
}
