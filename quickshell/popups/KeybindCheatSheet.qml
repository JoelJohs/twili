pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../components"
import ".."

// ============================================================
// Twili Shell - KeybindCheatSheet (Overlay Launcher Modal)
// Interactive keyboard shortcuts cheat sheet with search,
// categories, badge key pills, and instant Esc dismissal.
// ============================================================

PanelWindow {
    id: root

    readonly property int popupWidth: 680
    readonly property int popupHeight: 520

    property bool isOpen: false
    property bool windowVisible: false
    property string searchText: ""
    property string selectedCategory: "all"

    WlrLayershell.namespace: "twili:cheatsheet"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    Shortcut {
        enabled: root.isOpen
        sequence: "Escape"
        onActivated: root.close()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.isOpen || root.windowVisible

    mask: Region {
        item: root.isOpen ? backdropArea : null
    }

    function toggle(): void {
        if (root.isOpen) root.close();
        else root.open();
    }

    function open(): void {
        closeTimer.stop();
        root.windowVisible = true;
        root.searchText = "";
        root.isOpen = true;
        Qt.callLater(() => {
            searchField.forceActiveFocus();
        });
    }

    function close(): void {
        root.isOpen = false;
        closeTimer.restart();
    }

    Timer {
        id: closeTimer
        interval: 220
        repeat: false
        onTriggered: {
            root.windowVisible = false;
        }
    }

    // ── Fullscreen Backdrop (Click outside to close) ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "cheatsheet"

        function toggle(): void {
            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "openKeybinds"]);
        }

        function show(): void {
            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "openKeybinds"]);
        }

        function hide(): void {
            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "hide"]);
        }
    }

    // ── Centered Card Container ───────────────────────────────
    Rectangle {
        id: dialogCard
        width: root.popupWidth
        height: root.popupHeight
        anchors.centerIn: parent
        radius: Theme.cornerRadius
        color: Theme.cardBackground
        border.color: Theme.cardBorder
        border.width: 1
        clip: true

        scale: root.isOpen ? 1.0 : 0.95
        opacity: root.isOpen ? 1.0 : 0.0

        Behavior on scale {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.InOutQuad }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {} // Block clicks from closing
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // ── Header (Title + Close Button) ─────────────────
            RowLayout {
                Layout.fillWidth: true

                Row {
                    spacing: 8
                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 18
                        color: Theme.accent
                        text: "󰌌"
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Atajos de Teclado (Cheat Sheet)"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 15
                        font.bold: true
                        color: Theme.textPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 13
                    color: closeHover.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 12
                        color: Theme.textSecondary
                    }

                    HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            // ── Search Field ──────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 8
                color: Qt.rgba(1, 1, 1, 0.04)
                border.color: searchField.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 14
                        color: Theme.textMuted
                        text: "󰍉"
                    }

                    TextInput {
                        id: searchField
                        Layout.fillWidth: true
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        color: Theme.textPrimary
                        clip: true
                        selectByMouse: true
                        onTextChanged: root.searchText = text.trim().toLowerCase()

                        Text {
                            anchors.fill: parent
                            visible: !searchField.text && !searchField.activeFocus
                            text: "Buscar atajo por acción o combinación..."
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            color: Theme.textMuted
                        }
                    }
                }
            }

            // ── Categories Row ────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { key: "all", icon: "󰄲", label: "Todos" },
                        { key: "apps", icon: "󰞷", label: "Apps" },
                        { key: "windows", icon: "󰖲", label: "Ventanas" },
                        { key: "workspaces", icon: "󰒋", label: "Espacios" },
                        { key: "system", icon: "󰌌", label: "Sistema" },
                        { key: "tools", icon: "󰹑", label: "Captura y Media" }
                    ]

                    delegate: Rectangle {
                        id: catPill
                        required property var modelData
                        implicitWidth: catPillRow.implicitWidth + 18
                        implicitHeight: 24
                        radius: 12
                        color: root.selectedCategory === catPill.modelData.key
                            ? Theme.accent
                            : (catHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))

                        RowLayout {
                            id: catPillRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: catPill.modelData.icon
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 11
                                color: root.selectedCategory === catPill.modelData.key ? Theme.textOnPrimary : Theme.accent
                            }

                            Text {
                                text: catPill.modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                font.bold: true
                                color: root.selectedCategory === catPill.modelData.key ? Theme.textOnPrimary : Theme.textSecondary
                            }
                        }

                        HoverHandler { id: catHov; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectedCategory = catPill.modelData.key
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }

            // ── Keybinds List ─────────────────────────────────
            ListView {
                id: bindsList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds

                model: root.filteredKeybinds

                delegate: Rectangle {
                    id: bindRow
                    required property var modelData
                    width: bindsList.width
                    height: 40
                    radius: 8
                    color: rowHover.hovered ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.02)
                    border.color: Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1

                    HoverHandler { id: rowHover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12

                        Text {
                            text: bindRow.modelData.desc
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        // Keys pills
                        Row {
                            spacing: 4
                            Layout.alignment: Qt.AlignRight

                            Repeater {
                                model: bindRow.modelData.keys

                                delegate: Rectangle {
                                    id: keyChip
                                    required property string modelData
                                    implicitWidth: kTxt.implicitWidth + 10
                                    implicitHeight: 22
                                    radius: 5
                                    color: Qt.rgba(1, 1, 1, 0.08)
                                    border.color: Qt.rgba(1, 1, 1, 0.15)
                                    border.width: 1

                                    Text {
                                        id: kTxt
                                        anchors.centerIn: parent
                                        text: keyChip.modelData
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.accent
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Static Keybind Catalog ────────────────────────────────
    readonly property var allBinds: [
        // Apps
        { cat: "apps", desc: "Terminal (Kitty)", keys: ["SUPER", "RETURN"] },
        { cat: "apps", desc: "Navegador Web (Zen Browser)", keys: ["SUPER", "B"] },
        { cat: "apps", desc: "Gestor de Archivos (Dolphin)", keys: ["SUPER", "E"] },
        { cat: "apps", desc: "Gestor de Archivos Secundario (Thunar)", keys: ["SUPER", "SHIFT", "E"] },
        { cat: "apps", desc: "Lanzador de Aplicaciones", keys: ["SUPER", "SPACE"] },
        { cat: "apps", desc: "Ajustes Rápidos (Quick Settings)", keys: ["SUPER", "N"] },
        { cat: "apps", desc: "Panel de Ajustes de Twili", keys: ["SUPER", "I"] },
        { cat: "apps", desc: "Historial de Portapapeles", keys: ["SUPER", "V"] },
        { cat: "apps", desc: "Buscador de Glifos y Emojis", keys: ["SUPER", "."] },

        // Ventanas
        { cat: "windows", desc: "Cerrar ventana activa", keys: ["SUPER", "Q"] },
        { cat: "windows", desc: "Alternar ventana flotante", keys: ["SUPER", "SHIFT", "V"] },
        { cat: "windows", desc: "Pantalla completa (Fullscreen)", keys: ["SUPER", "F"] },
        { cat: "windows", desc: "Mover foco (Izquierda, Abajo, Arriba, Derecha)", keys: ["SUPER", "H / J / K / L"] },
        { cat: "windows", desc: "Mover ventana activa", keys: ["SUPER", "SHIFT", "H / J / K / L"] },
        { cat: "windows", desc: "Redimensionar ventana (con ratón)", keys: ["SUPER", "Clic Derecho"] },
        { cat: "windows", desc: "Arrastrar ventana (con ratón)", keys: ["SUPER", "Clic Izquierdo"] },

        // Workspaces
        { cat: "workspaces", desc: "Cambiar al espacio de trabajo 1–9", keys: ["SUPER", "1 .. 9"] },
        { cat: "workspaces", desc: "Mover ventana al espacio 1–9", keys: ["SUPER", "SHIFT", "1 .. 9"] },
        { cat: "workspaces", desc: "Visor de espacios de trabajo (Exposé)", keys: ["SUPER", "TAB"] },
        { cat: "workspaces", desc: "Abrir / Ocultar Scratchpad especial", keys: ["SUPER", "S"] },
        { cat: "workspaces", desc: "Mover ventana activa al Scratchpad", keys: ["SUPER", "SHIFT", "S"] },

        // Sistema
        { cat: "system", desc: "Atajos de Teclado (Cheat Sheet)", keys: ["SUPER", "/"] },
        { cat: "system", desc: "Atajos de Teclado (Cheat Sheet)", keys: ["SUPER", "F1"] },
        { cat: "system", desc: "Modo Gamer 1-Click (Bajo Consumo/Latencia)", keys: ["SUPER", "G"] },
        { cat: "system", desc: "Selector Multi-Monitor", keys: ["SUPER", "P"] },
        { cat: "system", desc: "Alternar Modo Enfoque (Focus Mode)", keys: ["SUPER", "SHIFT", "F"] },
        { cat: "system", desc: "Bloquear pantalla (Hyprlock)", keys: ["SUPER", "L"] },
        { cat: "system", desc: "Menú de Sesión / Powermenu", keys: ["SUPER", "X"] },
        { cat: "system", desc: "Menú de salida / Apagado", keys: ["SUPER", "SHIFT", "E"] },
        { cat: "system", desc: "Dashboard Bento Central", keys: ["SUPER", "D"] },
        { cat: "system", desc: "Alternar fondo de pantalla animado", keys: ["SUPER", "W"] },

        // Captura y Media
        { cat: "tools", desc: "Modal unificado de Captura, OCR y Grabación", keys: ["SUPER", "PRINT"] },
        { cat: "tools", desc: "Captura de región interactiva", keys: ["PRINT"] },
        { cat: "tools", desc: "Captura de ventana activa", keys: ["ALT", "PRINT"] },
        { cat: "tools", desc: "Captura de pantalla completa", keys: ["CTRL", "PRINT"] },
        { cat: "tools", desc: "Selector de color HEX (Hyprpicker)", keys: ["SUPER", "SHIFT", "C"] }
    ]

    readonly property var filteredKeybinds: {
        var q = root.searchText;
        var cat = root.selectedCategory;
        return allBinds.filter(function(b) {
            if (cat !== "all" && b.cat !== cat) return false;
            if (!q) return true;
            if (b.desc.toLowerCase().indexOf(q) !== -1) return true;
            for (var i = 0; i < b.keys.length; i++) {
                if (b.keys[i].toLowerCase().indexOf(q) !== -1) return true;
            }
            return false;
        });
    }
}
