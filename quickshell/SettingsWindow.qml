import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// ============================================================
// Twili Shell Settings Window (Historia #12)
// Features:
// - Overlay Layer: exclusionMode: ExclusionMode.Ignore
// - Bento Card Aesthetic with Material M3 dynamic colors
// - Visual controls for theme mode, presets, wallpaper and system
// - Zero polling: reads reactive state from Theme.qml
// - Mutual exclusion with QuickSettings, Launcher, Overview, Island
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"
    property bool settingsVisible: false

    property var dynamicIslandRef: null
    property var quickSettingsRef: null
    property var launcherRef: null
    property var workspaceOverviewRef: null

    WlrLayershell.namespace: "twili:settings"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.settingsVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.settingsVisible

    mask: Region {
        item: root.settingsVisible ? backdropArea : null
    }

    // ── Open / Close & Mutual Exclusion ──────────────────────
    function open(): void {
        if (root.workspaceOverviewRef && root.workspaceOverviewRef.overviewVisible) {
            root.workspaceOverviewRef.close();
        }
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState === "expanded") {
            root.dynamicIslandRef.collapseToIdle();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        root.settingsVisible = true;
        mainCard.forceActiveFocus();
    }

    function close(): void {
        root.settingsVisible = false;
    }

    function toggle(): void {
        if (root.settingsVisible) {
            root.close();
        } else {
            root.open();
        }
    }

    // ── IPC Handler ──────────────────────────────────────────
    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle(); }
        function show(): void { root.open(); }
        function hide(): void { root.close(); }
    }

    // ── CLI Actions (twili theme mode, preset, doctor) ───────
    // shortcut: assumes twili CLI in PATH or venv, fallback standard command
    function setThemeMode(mode): void {
        Quickshell.execDetached(["twili", "theme", "mode", mode]);
    }

    function setThemePreset(preset): void {
        Quickshell.execDetached(["twili", "theme", "preset", preset]);
    }

    // ── Backdrop for Outside Clicks ──────────────────────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── Main Bento Dialog Card ───────────────────────────────
    Rectangle {
        id: mainCard
        anchors.centerIn: parent
        width: 700
        implicitHeight: cardLayout.implicitHeight + 48
        radius: 20
        clip: true

        scale: root.settingsVisible ? 1.0 : 0.94
        opacity: root.settingsVisible ? 1.0 : 0.0

        Behavior on scale {
            NumberAnimation {
                duration: root.settingsVisible ? Theme.animDurationSpatial : Theme.animDurationFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.settingsVisible ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animDurationFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        focus: true
        Keys.onEscapePressed: root.close()

        // Absorbs clicks inside dialog
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: cardLayout
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 24
            spacing: 20

            // ══════════════════════════════════════════════════
            // 1. Header
            // ══════════════════════════════════════════════════
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    implicitWidth: 38
                    implicitHeight: 38
                    radius: 10
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 18
                        color: Theme.accent
                        text: "󰒓"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: "Configuración de Twili"
                        color: Theme.textPrimary
                        font.pixelSize: 17
                        font.bold: true
                    }
                    Text {
                        text: "Personalización de apariencia, fondos y sistema"
                        color: Theme.textSecondary
                        font.pixelSize: 12
                    }
                }

                // Close button
                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: 16
                    color: closeArea.containsMouse ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 15
                        color: Theme.textSecondary
                        text: "󰅖"
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            // ══════════════════════════════════════════════════
            // 2. Modo de Color (Dark / Light / Auto)
            // ══════════════════════════════════════════════════
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "MODO DE COLOR"
                    color: Theme.accent
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    readonly property var modes: [
                        { id: "dark", label: "Oscuro", icon: "󰖔" },
                        { id: "light", label: "Claro", icon: "󰖙" },
                        { id: "auto", label: "Automático", icon: "󰛨" }
                    ]

                    Repeater {
                        model: parent.modes

                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 44
                            radius: 12

                            scale: modeArea.pressed ? 0.96 : (modeArea.containsMouse ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }

                            readonly property bool isSelected: (Theme.modeOverride === modelData.id) || (Theme.modeOverride === "auto" && modelData.id === "auto")
                            color: isSelected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : (modeArea.containsMouse ? Theme.itemHover : Qt.rgba(Theme.islandSurfaceBorder.r, Theme.islandSurfaceBorder.g, Theme.islandSurfaceBorder.b, 0.08))
                            border.color: isSelected ? Theme.accent : Theme.islandSurfaceBorder
                            border.width: isSelected ? 2 : 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 15
                                    color: isSelected ? Theme.accent : Theme.textPrimary
                                    text: modelData.icon
                                }

                                Text {
                                    text: modelData.label
                                    color: isSelected ? Theme.accent : Theme.textPrimary
                                    font.pixelSize: 13
                                    font.bold: isSelected
                                }
                            }

                            MouseArea {
                                id: modeArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setThemeMode(modelData.id)
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════
            // 3. Paletas y Presets de Esquema
            // ══════════════════════════════════════════════════
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "PRESETS DE TEMA"
                    color: Theme.accent
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    readonly property var presetsList: [
                        { id: "auto", label: "Dinámico (Matugen)", icon: "󰸉" },
                        { id: "nord", label: "Nord", icon: "󰊠" },
                        { id: "dracula", label: "Dracula", icon: "󰚌" },
                        { id: "gruvbox", label: "Gruvbox", icon: "󰔎" },
                        { id: "mocha", label: "Mocha", icon: "󰄛" },
                        { id: "cappuccino", label: "Cappuccino", icon: "󰄛" },
                        { id: "pastel", label: "Pastel", icon: "󰏘" },
                        { id: "solid", label: "Sólido", icon: "󰝤" }
                    ]

                    Repeater {
                        model: parent.presetsList

                        delegate: Rectangle {
                            required property var modelData
                            implicitWidth: presetRow.implicitWidth + 24
                            implicitHeight: 36
                            radius: 10

                            scale: pArea.pressed ? 0.95 : (pArea.containsMouse ? 1.03 : 1.0)
                            Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }

                            readonly property bool isSelected: (Theme.activePreset === modelData.id)
                            color: isSelected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : (pArea.containsMouse ? Theme.itemHover : Qt.rgba(Theme.islandSurfaceBorder.r, Theme.islandSurfaceBorder.g, Theme.islandSurfaceBorder.b, 0.08))
                            border.color: isSelected ? Theme.accent : Theme.islandSurfaceBorder
                            border.width: isSelected ? 2 : 1

                            RowLayout {
                                id: presetRow
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: isSelected ? Theme.accent : Theme.textSecondary
                                    text: modelData.icon
                                }

                                Text {
                                    text: modelData.label
                                    color: isSelected ? Theme.accent : Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: isSelected
                                }
                            }

                            MouseArea {
                                id: pArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setThemePreset(modelData.id)
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════
            // 4. Fondo de Pantalla y Animaciones
            // ══════════════════════════════════════════════════
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "FONDO DE PANTALLA"
                    color: Theme.accent
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 56
                    radius: 12
                    color: Qt.rgba(Theme.islandSurfaceBorder.r, Theme.islandSurfaceBorder.g, Theme.islandSurfaceBorder.b, 0.08)
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 20
                            color: Theme.accent
                            text: "󰸉"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: {
                                    var p = Theme.wallpaperPath || "";
                                    var parts = p.split("/");
                                    return parts.length > 0 ? parts[parts.length - 1] : "Fondo no detectado";
                                }
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideMiddle
                                Layout.fillWidth: true
                            }

                            Text {
                                text: Theme.wallpaperPath || "Gestor twili wallpaper activo"
                                color: Theme.textSecondary
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                                Layout.fillWidth: true
                            }
                        }

                        // Toggle wallpaper action
                        Rectangle {
                            implicitWidth: 120
                            implicitHeight: 34
                            radius: 8
                            scale: wallBtnArea.pressed ? 0.95 : (wallBtnArea.containsMouse ? 1.03 : 1.0)
                            Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                            color: wallBtnArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.accent
                                    text: "󰒝"
                                }
                                Text {
                                    text: "Cambiar"
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: wallBtnArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "wallpapers", "toggle"])
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════
            // 5. Herramientas del Sistema y Diagnóstico
            // ══════════════════════════════════════════════════
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "SISTEMA Y ACCIONES"
                    color: Theme.accent
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Twili doctor button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: 10
                        scale: docArea.pressed ? 0.96 : (docArea.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                        color: docArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 15
                                color: Theme.accent
                                text: "󰋼"
                            }
                            Text {
                                text: "twili doctor"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: docArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["uwsm", "app", "--", "kitty", "--hold", "twili", "doctor"]);
                                root.close();
                            }
                        }
                    }

                    // Lock screen button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: 10
                        scale: lockArea.pressed ? 0.96 : (lockArea.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                        color: lockArea.containsMouse ? Theme.itemSelected : Theme.itemHover
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 15
                                color: Theme.accent
                                text: "󰌾"
                            }
                            Text {
                                text: "Bloquear Pantalla"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: lockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["sh", "-c", "quickshell ipc call lock lock || uwsm app -- hyprlock"]);
                                root.close();
                            }
                        }
                    }
                }
            }
        }
    }
}
