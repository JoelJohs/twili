import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - GeneralPage (ConfigView Tab 0)
// Matches the visual reference hierarchy from image_0f8fe4.jpg:
// - Profile & Identity (Custom Avatar with Browse... dialog)
// - Workspace & Focus Mode (Boot into focus mode, Hover expansion)
// - Navigation & Default Views (Default tab and apps mode)
// - Localization & Language (Español / English)
// ============================================================

Item {
    id: root

    readonly property string defaultFacePath: (Quickshell.env("HOME") || "/home/jojo") + "/.face"
    readonly property string activeAvatarSource: {
        if (ConfigService.avatarPath && ConfigService.avatarPath.length > 0) {
            return ConfigService.avatarPath.startsWith("file://")
                ? ConfigService.avatarPath
                : "file://" + ConfigService.avatarPath;
        }
        return "file://" + defaultFacePath;
    }

    // Zenity File Picker Process for [ Browse... ]
    Process {
        id: browseProc
        command: [
            "zenity",
            "--file-selection",
            "--title=" + (I18n.lang === "es" ? "Seleccionar Avatar Personalizado" : "Select Custom Avatar"),
            "--file-filter=" + (I18n.lang === "es" ? "Imágenes (*.png *.jpg *.jpeg *.webp *.svg) | *.png *.jpg *.jpeg *.webp *.svg" : "Images (*.png *.jpg *.jpeg *.webp *.svg) | *.png *.jpg *.jpeg *.webp *.svg"),
            "--file-filter=" + (I18n.lang === "es" ? "Todos los archivos | *" : "All files | *")
        ]
        stdout: SplitParser {
            onRead: data => {
                var chosen = data.trim();
                if (chosen.length > 0) {
                    ConfigService.avatarPath = chosen;
                }
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: contentCol
            width: parent.width
            spacing: 16

            // ══════════════════════════════════════════════════════════
            // SECCIÓN 1: Profile & Identity
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                // Header
                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Perfil & Identidad" : "Profile & Identity"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es" ? "Personaliza cómo apareces en el dashboard." : "Customize how you appear in the dashboard."
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Group Card
                Rectangle {
                    width: parent.width
                    implicitHeight: profileRow.implicitHeight + 24
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        id: profileRow
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: I18n.lang === "es" ? "Avatar Personalizado" : "Custom Avatar"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: ConfigService.avatarPath && ConfigService.avatarPath.length > 0
                                    ? ConfigService.avatarPath
                                    : (I18n.lang === "es"
                                        ? "Ruta de imagen (~/ o absoluta). Dejar vacío para usar fondo de pantalla."
                                        : "Image file path (~/ or absolute). Leave blank to use wallpaper.")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textMuted
                                elide: Text.ElideMiddle
                            }
                        }

                        // Circular Avatar Preview
                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: 18
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                            border.color: Theme.accent
                            border.width: 1
                            clip: true

                            Image {
                                id: avatarMini
                                anchors.fill: parent
                                source: root.activeAvatarSource
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: avatarMini.status !== Image.Ready
                                font.family: Theme.iconFont
                                font.pixelSize: 16
                                color: Theme.accent
                                text: "󰄛"
                            }
                        }

                        // Clear Button (only when custom path set)
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 6
                            visible: ConfigService.avatarPath && ConfigService.avatarPath.length > 0
                            color: clearHov.hovered ? Qt.rgba(1, 0, 0, 0.2) : Qt.rgba(1, 1, 1, 0.06)
                            border.color: clearHov.hovered ? "#ff5555" : Theme.outlineVariant
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                                color: clearHov.hovered ? "#ff5555" : Theme.textMuted
                                text: "󰅖"
                            }

                            HoverHandler { id: clearHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ConfigService.avatarPath = ""
                            }
                        }

                        // Browse... Button
                        Rectangle {
                            Layout.preferredWidth: 90
                            Layout.preferredHeight: 32
                            radius: 8
                            color: browseHov.hovered ? Theme.itemHover : Qt.rgba(1, 1, 1, 0.08)
                            border.color: browseHov.hovered ? Theme.accent : Theme.outlineVariant
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "Explorar..." : "Browse..."
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: browseHov.hovered ? Theme.accent : Theme.textPrimary
                            }

                            HoverHandler { id: browseHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: browseProc.running = true
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // SECCIÓN 2: Workspace & Focus Mode
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                // Header
                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Espacio de Trabajo & Modo Enfoque" : "Workspace & Focus Mode"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es" ? "Reglas de ventanas, ocultamiento de la shell y expansión de muescas." : "Window rules, shell concealment, and workspace expansion."
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Group Card
                Rectangle {
                    width: parent.width
                    implicitHeight: focusCol.implicitHeight + 28
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: focusCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Row 1: Boot into Focus Mode
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Iniciar en Modo Enfoque" : "Boot into Focus Mode"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es" ? "Arranca la shell con las muescas ocultas para un área de trabajo maximizada." : "Start the shell with notches hidden for an expanded workspace."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                width: 44
                                height: 24
                                radius: 12
                                color: ConfigService.focusModeBoot ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: ConfigService.focusModeBoot ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: ConfigService.focusModeBoot ? 22 : 4
                                    color: ConfigService.focusModeBoot ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ConfigService.focusModeBoot = !ConfigService.focusModeBoot
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 2: Allow notches to expand on hover in focus mode
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Permitir expandir muescas al hover en modo enfoque" : "Allow notches to expand on hover in focus mode"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es" ? "Al desactivar, las muescas no se revelan al pasar el cursor en modo enfoque." : "When disabled, notches cannot be revealed via hover while in focus mode."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Rectangle {
                                width: 44
                                height: 24
                                radius: 12
                                color: ConfigService.focusModeHoverExpand ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                border.color: ConfigService.focusModeHoverExpand ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: ConfigService.focusModeHoverExpand ? 22 : 4
                                    color: ConfigService.focusModeHoverExpand ? Theme.textOnPrimary : Theme.textPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ConfigService.focusModeHoverExpand = !ConfigService.focusModeHoverExpand
                                }
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // SECCIÓN 3: Navigation & Default Views
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                // Header
                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Navegación & Vistas Predeterminadas" : "Navigation & Default Views"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es" ? "Pestañas y disposiciones iniciales al invocar los paneles de la shell." : "Initial tabs selected when launching shell panels."
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Group Card
                Rectangle {
                    width: parent.width
                    implicitHeight: navCol.implicitHeight + 28
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Column {
                        id: navCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Row 1: Default Dashboard Tab
                        ColumnLayout {
                            width: parent.width
                            spacing: 6

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Pestaña Inicial del Dashboard" : "Default Dashboard Tab"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es" ? "Pestaña seleccionada automáticamente al abrir el Dashboard Bento." : "Initial tab selected when opening the Bento Dashboard."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Row {
                                spacing: 6

                                readonly property var tabs: [
                                    { idx: 0, label: I18n.t("home"), icon: "󰋜" },
                                    { idx: 1, label: I18n.t("system"), icon: "󰻠" },
                                    { idx: 2, label: I18n.t("tasks"), icon: "󰄬" },
                                    { idx: 3, label: I18n.t("apps"), icon: "󱓞" },
                                    { idx: 4, label: I18n.t("config"), icon: "󰒓" }
                                ]

                                Repeater {
                                    model: parent.tabs

                                    delegate: Rectangle {
                                        width: 96
                                        height: 30
                                        radius: 8
                                        readonly property bool isSelected: ConfigService.defaultDashboardTab === modelData.idx
                                        color: isSelected ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                        border.color: isSelected ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 6
                                            Text {
                                                font.family: Theme.iconFont
                                                font.pixelSize: 11
                                                color: parent.parent.isSelected ? Theme.textOnPrimary : Theme.textMuted
                                                text: modelData.icon
                                            }
                                            Text {
                                                text: modelData.label
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 11
                                                font.bold: parent.parent.isSelected
                                                color: parent.parent.isSelected ? Theme.textOnPrimary : Theme.textPrimary
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ConfigService.defaultDashboardTab = modelData.idx
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.25 }

                        // Row 2: Default Apps View
                        ColumnLayout {
                            width: parent.width
                            spacing: 6

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    text: I18n.lang === "es" ? "Disposición Inicial de Aplicaciones" : "Default Apps View Layout"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: I18n.lang === "es" ? "Modo de cuadrícula o lista al entrar al explorador de aplicaciones." : "Grid or list presentation when opening the applications explorer."
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Row {
                                spacing: 6

                                readonly property var appModes: [
                                    { mode: "grid2", label: "Bento 2C", icon: "󰓨" },
                                    { mode: "grid3", label: "Bento 3C", icon: "󰕰" },
                                    { mode: "list",  label: I18n.lang === "es" ? "Lista" : "List", icon: "󰅪" }
                                ]

                                Repeater {
                                    model: parent.appModes

                                    delegate: Rectangle {
                                        width: 110
                                        height: 30
                                        radius: 8
                                        readonly property bool isSelected: ConfigService.defaultAppsMode === modelData.mode
                                        color: isSelected ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                        border.color: isSelected ? Theme.accent : Theme.outlineVariant
                                        border.width: 1

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 6
                                            Text {
                                                font.family: Theme.iconFont
                                                font.pixelSize: 12
                                                color: parent.parent.isSelected ? Theme.textOnPrimary : Theme.textMuted
                                                text: modelData.icon
                                            }
                                            Text {
                                                text: modelData.label
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 11
                                                font.bold: parent.parent.isSelected
                                                color: parent.parent.isSelected ? Theme.textOnPrimary : Theme.textPrimary
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ConfigService.defaultAppsMode = modelData.mode
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // SECCIÓN 4: Localization & Language
            // ══════════════════════════════════════════════════════════
            Column {
                width: parent.width
                spacing: 8

                // Header
                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: I18n.lang === "es" ? "Idioma & Localización" : "Localization & Language"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: I18n.lang === "es" ? "Diccionario de idioma y formato de fechas en la shell." : "Language dictionary and locale date formatting across the shell."
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Group Card
                Rectangle {
                    width: parent.width
                    implicitHeight: langRow.implicitHeight + 24
                    radius: 12
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        id: langRow
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: I18n.lang === "es" ? "Idioma del Sistema" : "System Language"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: ConfigService.language === "es" ? "Español (México / España)" : "English (United States)"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }

                        // Segmented Language Buttons
                        Row {
                            spacing: 6

                            // Spanish Button
                            Rectangle {
                                width: 110
                                height: 32
                                radius: 8
                                readonly property bool active: ConfigService.language === "es"
                                color: active ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                border.color: active ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        text: "ES"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: parent.parent.active ? Theme.textOnPrimary : Theme.textPrimary
                                    }
                                    Text {
                                        text: "Español"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        color: parent.parent.active ? Theme.textOnPrimary : Theme.textMuted
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.language = "es";
                                        I18n.lang = "es";
                                    }
                                }
                            }

                            // English Button
                            Rectangle {
                                width: 110
                                height: 32
                                radius: 8
                                readonly property bool active: ConfigService.language === "en"
                                color: active ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                border.color: active ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        text: "EN"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: parent.parent.active ? Theme.textOnPrimary : Theme.textPrimary
                                    }
                                    Text {
                                        text: "English"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        color: parent.parent.active ? Theme.textOnPrimary : Theme.textMuted
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.language = "en";
                                        I18n.lang = "en";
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
