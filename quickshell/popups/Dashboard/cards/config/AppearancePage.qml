import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Widgets
import "../../../../"
import "../../../../components"
import "../../../../services"
import "rows"

// ============================================================
// Twili Shell - AppearancePage (Apariencia)
// Wallpaper banner + Dark/Light/Auto, StylePicker, shell & app transparency,
// UI & Monospace fonts, and Custom Avatar.
// ============================================================

Item {
    id: root

    property var uiFonts: ["sans-serif"]
    property var monoFonts: ["monospace"]
    property string openFontRole: ""
    property string fontSearch: ""

    readonly property string wallpaperName: {
        var p = Theme.wallpaperPath || "";
        if (!p) return I18n.lang === "es" ? "Sin fondo" : "No wallpaper";
        var base = p.split("/").pop();
        return base.replace(/\.[^.]+$/, "");
    }

    function glassLevels(soft: real, medium: real, high: real): var {
        var es = I18n.lang === "es";
        return [
            { value: 1.0, label: es ? "Sólido" : "Solid" },
            { value: soft, label: es ? "Suave" : "Soft" },
            { value: medium, label: es ? "Medio" : "Medium" },
            { value: high, label: es ? "Cristal" : "Glass" }
        ];
    }

    // Opacities saved by the old sliders fall between levels; never shown as solid unless they are
    function nearestLevel(levels, opacity: real): real {
        if (opacity >= 1.0) return 1.0;
        return levels.slice(1).reduce((a, b) => Math.abs(b.value - opacity) < Math.abs(a.value - opacity) ? b : a).value;
    }

    onVisibleChanged: {
        if (visible && uiFonts.length <= 1) fontScanProc.running = true;
        if (!visible) { openFontRole = ""; fontSearch = ""; }
    }

    Component.onCompleted: {
        if (visible && uiFonts.length <= 1) fontScanProc.running = true;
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
                    var d = JSON.parse(data.trim());
                    if (Array.isArray(d.ui) && d.ui.length > 0) root.uiFonts = d.ui;
                    if (Array.isArray(d.mono) && d.mono.length > 0) root.monoFonts = d.mono;
                } catch (e) {}
            }
        }
    }

    Process {
        id: avatarBrowseProc
        command: [
            "zenity", "--file-selection",
            "--title=" + (I18n.lang === "es" ? "Seleccionar avatar" : "Select avatar"),
            "--file-filter=" + (I18n.lang === "es" ? "Imágenes (*.png *.jpg *.jpeg *.webp *.svg) | *.png *.jpg *.jpeg *.webp *.svg" : "Images (*.png *.jpg *.jpeg *.webp *.svg) | *.png *.jpg *.jpeg *.webp *.svg")
        ]
        stdout: SplitParser {
            onRead: data => {
                var chosen = data.trim();
                if (chosen.length > 0) ConfigService.avatarPath = chosen;
            }
        }
    }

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

            // ── 1. Wallpaper Banner + Dark / Light / Auto ────────────
            ClippingRectangle {
                id: banner
                objectName: "theme_mode"
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.width: 0

                Image {
                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    source: Theme.sharpWallpaperSource
                    sourceSize: Qt.size(Math.max(1, Math.round(banner.width)), Math.max(1, Math.round(banner.height)))
                    visible: status === Image.Ready
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.45) }
                        GradientStop { position: 1.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.85) }
                    }
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: I18n.t("cfg_page_appearance")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsHeading
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.wallpaperName
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                        }
                    }

                    // Dark / Light / Auto segmented capsule + single-mode notice
                    ColumnLayout {
                        spacing: 4

                        Rectangle {
                            Layout.alignment: Qt.AlignRight
                            implicitWidth: modeRow.implicitWidth + 8
                            implicitHeight: 34
                            radius: height / 2
                            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.82)

                            Row {
                                id: modeRow
                                anchors.centerIn: parent
                                spacing: 2

                                Repeater {
                                    model: [
                                        { id: "dark",  label: I18n.lang === "es" ? "Oscuro" : "Dark" },
                                        { id: "light", label: I18n.lang === "es" ? "Claro" : "Light" },
                                        { id: "auto",  label: "Auto" }
                                    ]

                                    delegate: Rectangle {
                                        id: modePill
                                        required property var modelData
                                        readonly property bool isDisabled: !Theme.supportsColorMode(modelData.id)
                                        readonly property bool isSel: {
                                            if (isDisabled) return false;
                                            if (Theme.singlePaletteMode !== "") return modelData.id === Theme.singlePaletteMode;
                                            if (modelData.id === "auto") return Theme.modeOverride === "auto";
                                            return Theme.modeOverride === modelData.id || (Theme.modeOverride !== "auto" && Theme.activeMode === modelData.id);
                                        }

                                        width: mLbl.implicitWidth + 22
                                        height: 28
                                        radius: height / 2
                                        opacity: isDisabled ? 0.35 : 1.0
                                        activeFocusOnTab: !isDisabled
                                        Accessible.role: Accessible.Button
                                        Accessible.name: modelData.label
                                        color: isSel ? Theme.accent : (mHov.hovered && !isDisabled ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10) : "transparent")

                                        Keys.onReturnPressed: function(ev) { if (!modePill.isDisabled) ConfigService.setColorScheme(modePill.modelData.id); ev.accepted = true; }
                                        Keys.onSpacePressed: function(ev) { if (!modePill.isDisabled) ConfigService.setColorScheme(modePill.modelData.id); ev.accepted = true; }

                                        Text {
                                            id: mLbl
                                            anchors.centerIn: parent
                                            text: modePill.modelData.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: Theme.fsCaption
                                            font.bold: modePill.isSel
                                            color: modePill.isSel ? Theme.textOnPrimary : Theme.textPrimary
                                        }

                                        HoverHandler { id: mHov; enabled: !modePill.isDisabled; cursorShape: modePill.isDisabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor }
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: !modePill.isDisabled
                                            cursorShape: modePill.isDisabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                                            onClicked: ConfigService.setColorScheme(modePill.modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: Theme.singlePaletteMode !== ""
                            Layout.alignment: Qt.AlignRight
                            text: Theme.singlePaletteMode === "dark"
                                ? I18n.t("palette_dark_only_notice")
                                : I18n.t("palette_light_only_notice")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsCaption
                            color: Theme.textSecondary
                        }
                    }
                }
            }

            // ── 1b. Profile Photo Card ───────────────────────────────
            Rectangle {
                id: profileCard
                objectName: "avatar"
                Layout.fillWidth: true
                implicitHeight: profileCol.implicitHeight + 20
                radius: Theme.cornerRadius
                property bool highlighted: false
                function pulseHighlight(): void {
                    profileCard.highlighted = true;
                    profileHlTimer.restart();
                }
                Timer {
                    id: profileHlTimer
                    interval: 900
                    repeat: false
                    onTriggered: profileCard.highlighted = false
                }
                color: highlighted
                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                    : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                border.width: highlighted ? 1 : 0
                border.color: Theme.accent
                Behavior on color { ColorAnimation { duration: Theme.animNormal } }

                ColumnLayout {
                    id: profileCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 8

                    Text {
                        Layout.leftMargin: 10
                        text: I18n.lang === "es" ? "Perfil" : "Profile"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        spacing: 12

                        // Circular avatar preview
                        Avatar {
                            Layout.preferredWidth: 56
                            Layout.preferredHeight: 56
                            size: 56
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: I18n.lang === "es" ? "Foto de perfil" : "Profile photo"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsLabel
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: ConfigService.avatarPath
                                    ? ConfigService.avatarPath.split("/").pop()
                                    : (I18n.lang === "es" ? "Usa ~/.face por defecto" : "Uses ~/.face by default")
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
                                color: Theme.textMuted
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            id: changePhotoBtn
                            implicitWidth: changePhotoLabel.implicitWidth + 24
                            implicitHeight: 32
                            radius: height / 2
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: changePhotoLabel.text
                            color: changePhotoHov.hovered
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                            border.width: activeFocus ? 1 : 0
                            border.color: Theme.accent

                            Keys.onReturnPressed: function(ev) { avatarBrowseProc.running = false; avatarBrowseProc.running = true; ev.accepted = true; }
                            Keys.onEnterPressed: function(ev) { avatarBrowseProc.running = false; avatarBrowseProc.running = true; ev.accepted = true; }
                            Keys.onSpacePressed: function(ev) { avatarBrowseProc.running = false; avatarBrowseProc.running = true; ev.accepted = true; }

                            Text {
                                id: changePhotoLabel
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "Cambiar foto" : "Change photo"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            HoverHandler { id: changePhotoHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    avatarBrowseProc.running = false;
                                    avatarBrowseProc.running = true;
                                }
                            }
                        }

                        Rectangle {
                            id: clearPhotoBtn
                            readonly property bool canClear: ConfigService.avatarPath !== ""
                            implicitWidth: clearPhotoLabel.implicitWidth + 24
                            implicitHeight: 32
                            radius: height / 2
                            opacity: canClear ? 1.0 : 0.4
                            enabled: canClear
                            activeFocusOnTab: canClear
                            Accessible.role: Accessible.Button
                            Accessible.name: clearPhotoLabel.text
                            color: (canClear && clearPhotoHov.hovered)
                                ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.07)
                            border.width: activeFocus ? 1 : 0
                            border.color: Theme.accent

                            Keys.onReturnPressed: function(ev) { if (canClear) ConfigService.avatarPath = ""; ev.accepted = true; }
                            Keys.onEnterPressed: function(ev) { if (canClear) ConfigService.avatarPath = ""; ev.accepted = true; }
                            Keys.onSpacePressed: function(ev) { if (canClear) ConfigService.avatarPath = ""; ev.accepted = true; }

                            Text {
                                id: clearPhotoLabel
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "Quitar" : "Remove"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
                                font.bold: true
                                color: Theme.textSecondary
                            }

                            HoverHandler { id: clearPhotoHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                enabled: clearPhotoBtn.canClear
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ConfigService.avatarPath = ""
                            }
                        }
                    }
                }
            }

            // ── 2. Color Styles (4-column StylePicker) ───────────────
            StylePicker {
                objectName: "color_style"
                Layout.fillWidth: true
            }

            // ── 3. Glass & Transparency (Shell + Terminal) ───────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: glassCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: glassCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Transparencia y cristal" : "Transparency & glass"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SelectRow {
                        objectName: "shell_glass"
                        label: I18n.lang === "es" ? "Barra y paneles" : "Bar and panels"
                        description: I18n.lang === "es" ? "Cristal es lo más transparente que se puede leer con tu fondo" : "Glass is the most transparent your wallpaper allows while readable"
                        options: root.glassLevels(0.80, 0.65, 0.45)
                        currentValue: root.nearestLevel(options, Theme.shellLiquidEnabled ? Theme.shellLiquidOpacity : 1.0)
                        onSelected: function(v) { Theme.setShellLiquidLevel(v); }
                    }

                    SliderRow {
                        objectName: "shell_border_glow"
                        enabled: Theme.shellLiquidEnabled
                        label: I18n.lang === "es" ? "Brillo del borde" : "Border highlight"
                        value: Math.round(Theme.shellCrystalIntensity * 100)
                        from: 4; to: 35; stepSize: 1; suffix: "%"
                        onMoved: function(v) { Theme.setShellCrystalIntensity(v / 100.0); }
                    }

                    SelectRow {
                        objectName: "app_glass"
                        label: I18n.lang === "es" ? "Ventanas de apps" : "App windows"
                        description: I18n.lang === "es" ? "Solo en las apps marcadas abajo; a pantalla completa siempre son sólidas" : "Only in the apps marked below; always solid in fullscreen"
                        options: root.glassLevels(0.92, 0.85, 0.75)
                        currentValue: root.nearestLevel(options, Theme.appLiquidEnabled ? Theme.appLiquidOpacity : 1.0)
                        onSelected: function(v) { Theme.setAppLiquidLevel(v); }
                    }

                    Text {
                        Layout.leftMargin: 10
                        Layout.topMargin: 4
                        text: I18n.lang === "es" ? "Apps transparentes (abre una para que aparezca)" : "Transparent apps (open one to list it)"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textMuted
                    }

                    Flow {
                        objectName: "app_glass_list"
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Layout.bottomMargin: 8
                        spacing: 6
                        enabled: Theme.appLiquidEnabled
                        opacity: enabled ? 1.0 : 0.45

                        Repeater {
                            model: Array.from(new Set(Theme.appLiquidClasses.concat(
                                Hyprland.toplevels.values.map(t => t.wayland?.appId || t.lastIpcObject?.class || "").filter(c => c !== "")))).sort()

                            delegate: Rectangle {
                                id: appPill
                                required property string modelData
                                readonly property bool picked: Theme.appLiquidClasses.includes(modelData)
                                width: appRow.implicitWidth + 22
                                height: 30
                                radius: Theme.radiusM
                                color: picked ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, appHover.hovered ? 0.10 : 0.06)
                                border.width: activeFocus ? 2 : 0
                                border.color: Theme.textPrimary
                                activeFocusOnTab: true
                                Accessible.role: Accessible.CheckBox
                                Accessible.name: appName.text
                                Accessible.checked: picked
                                Accessible.onToggleAction: Theme.toggleAppLiquidClass(modelData)
                                Keys.onSpacePressed: Theme.toggleAppLiquidClass(modelData)
                                Keys.onReturnPressed: Theme.toggleAppLiquidClass(modelData)
                                HoverHandler { id: appHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: Theme.toggleAppLiquidClass(appPill.modelData) }

                                Row {
                                    id: appRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Image {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: source != ""
                                        width: 16; height: 16
                                        sourceSize: Qt.size(32, 32)
                                        source: SwitcherService.iconFor(appPill.modelData)
                                    }
                                    Text {
                                        id: appName
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Theme.cleanAppName(appPill.modelData, "", "") || appPill.modelData
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsCaption
                                        font.bold: appPill.picked
                                        color: appPill.picked ? Theme.textOnPrimary : Theme.textPrimary
                                    }
                                }
                            }
                        }
                    }

                    ToggleRow {
                        objectName: "reduce_motion"
                        label: I18n.lang === "es" ? "Reducir movimiento" : "Reduce motion"
                        description: I18n.lang === "es" ? "Desactiva animaciones y deja quietos los indicadores de carga" : "Disables UI animations and keeps loading indicators still"
                        checked: ConfigService.reduceMotion
                        onToggled: function(v) { ConfigService.reduceMotion = v; }
                    }

                    ToggleRow {
                        objectName: "desktop_clock"
                        label: I18n.lang === "es" ? "Reloj en el fondo" : "Desktop clock"
                        description: I18n.lang === "es" ? "Hora y fecha abajo a la izquierda, solo en escritorios sin ventanas" : "Time and date at the bottom-left, only on empty workspaces"
                        checked: ConfigService.desktopClockEnabled
                        onToggled: function(v) { ConfigService.desktopClockEnabled = v; }
                    }

                    ToggleRow {
                        objectName: "desktop_widgets"
                        label: I18n.lang === "es" ? "Widgets de escritorio" : "Desktop widgets"
                        description: I18n.lang === "es" ? "Nota, música y sistema abajo a la derecha, solo en escritorios sin ventanas" : "Note, music and system at the bottom-right, only on empty workspaces"
                        checked: ConfigService.desktopWidgetsEnabled
                        onToggled: function(v) { ConfigService.desktopWidgetsEnabled = v; }
                    }

                    ToggleRow {
                        objectName: "desktop_waves"
                        label: I18n.lang === "es" ? "Ondas de sonido" : "Sound waves"
                        description: I18n.lang === "es" ? "Onda al pie del escritorio vacío mientras suena música (con corriente)" : "Wave at the bottom of an empty workspace while audio plays (on AC)"
                        checked: ConfigService.desktopWavesEnabled
                        onToggled: function(v) { ConfigService.desktopWavesEnabled = v; }
                    }

                    ButtonRow {
                        objectName: "desktop_widgets_move"
                        label: I18n.lang === "es" ? "Posición de los widgets" : "Widget positions"
                        description: I18n.lang === "es" ? "Arrastra el reloj y las tarjetas en el escritorio vacío (rejilla de 20 px)" : "Drag the clock and cards on an empty workspace (20 px grid)"
                        buttonText: ConfigService.desktopEditMode
                            ? (I18n.lang === "es" ? "Listo" : "Done")
                            : (I18n.lang === "es" ? "Mover widgets" : "Move widgets")
                        enabled: ConfigService.desktopClockEnabled || ConfigService.desktopWidgetsEnabled
                        onTriggered: {
                            if (ConfigService.desktopEditMode) {
                                ConfigService.desktopEditMode = false;
                            } else {
                                Popups.closeAll();
                                // The widgets only exist on an empty workspace
                                Hyprland.dispatch("hl.dsp.focus({ workspace = \"empty\" })");
                                ConfigService.desktopEditMode = true;
                            }
                        }
                    }

                    ButtonRow {
                        objectName: "desktop_widgets_reset"
                        label: I18n.lang === "es" ? "Restablecer posiciones" : "Reset positions"
                        description: I18n.lang === "es" ? "Devuelve el reloj y las tarjetas a sus esquinas originales" : "Returns the clock and cards to their default corners"
                        buttonText: I18n.lang === "es" ? "Restablecer" : "Reset"
                        doneText: I18n.lang === "es" ? "Restablecido" : "Reset"
                        enabled: ConfigService.hasCustomWidgetPositions
                        onTriggered: ConfigService.resetWidgetPositions("")
                    }
                }
            }

            // ── 4. Fonts ─────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: fontAvatarCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: fontAvatarCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 4

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Letras" : "Fonts"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    ButtonRow {
                        objectName: "ui_font"
                        label: I18n.lang === "es" ? "Letra de la interfaz" : "Interface font"
                        description: ConfigService.uiFontFamily
                        buttonText: root.openFontRole === "ui" ? (I18n.lang === "es" ? "Cerrar" : "Close") : (I18n.lang === "es" ? "Cambiar" : "Change")
                        onTriggered: {
                            root.openFontRole = (root.openFontRole === "ui") ? "" : "ui";
                            root.fontSearch = "";
                        }
                    }

                    ButtonRow {
                        objectName: "mono_font"
                        label: I18n.lang === "es" ? "Letra monoespaciada" : "Monospace font"
                        description: ConfigService.monoFontFamily
                        buttonText: root.openFontRole === "mono" ? (I18n.lang === "es" ? "Cerrar" : "Close") : (I18n.lang === "es" ? "Cambiar" : "Change")
                        onTriggered: {
                            root.openFontRole = (root.openFontRole === "mono") ? "" : "mono";
                            root.fontSearch = "";
                        }
                    }

                    // Inline font picker drawer
                    Rectangle {
                        visible: root.openFontRole !== ""
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Layout.preferredHeight: 160
                        radius: Theme.radiusM
                        color: Theme.surfaceContainer

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: Theme.radiusS
                                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06)

                                TextInput {
                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                    color: Theme.textPrimary
                                    text: root.fontSearch
                                    onTextChanged: root.fontSearch = text.trim().toLowerCase()
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 2
                                model: {
                                    var src = root.openFontRole === "mono" ? root.monoFonts : root.uiFonts;
                                    return root.fontSearch ? src.filter(function(f) { return f.toLowerCase().indexOf(root.fontSearch) !== -1; }) : src;
                                }

                                delegate: Rectangle {
                                    id: fRow
                                    required property string modelData
                                    readonly property bool isSel: (root.openFontRole === "mono" ? ConfigService.monoFontFamily : ConfigService.uiFontFamily) === modelData
                                    width: ListView.view ? ListView.view.width : 200
                                    height: 26
                                    radius: Theme.radiusS
                                    color: isSel ? Theme.accent : (fHov.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")

                                    Text {
                                        anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                        text: fRow.modelData
                                        font.family: fRow.modelData
                                        font.pixelSize: Theme.fsCaption
                                        color: fRow.isSel ? Theme.textOnPrimary : Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    HoverHandler { id: fHov; cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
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
                }
            }
        }
    }
}
