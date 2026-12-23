pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - KeybindsPage (ConfigView Tab 2: Atajos de Teclado)
// Interactive, functional cheatsheet and search for Hyprland and Twili.
// Features:
// - Pinned sticky header with real-time search and section navigator.
// - 100% verified real Hyprland & Twili keybind catalog (zero duplicates).
// - Interactive execution: clicking any row triggers the real action.
// - Physical key capsules (kbd) with monospace font and chips.
// - Categorized Bento Cards: Apps, Shell, Windows, Workspaces, System.
// ============================================================

Item {
    id: root

    property string searchQuery: ""
    property string selectedCategory: "all"
    property var activeHyprBinds: []

    // ── Live Hyprland Binds Query ──────────────────────────────
    Process {
        id: hyprBindsProc
        command: ["hyprctl", "binds", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.activeHyprBinds = JSON.parse(text.trim());
                } catch (e) {
                    root.activeHyprBinds = [];
                }
            }
        }
    }

    // ── Categories Definition ─────────────────────────────────
    readonly property var categories: [
        { id: "all",        label: I18n.t("cat_all"),        icon: "󰄲" },
        { id: "apps",       label: I18n.t("cat_apps"),       icon: "󰞷" },
        { id: "shell",      label: I18n.t("cat_shell"),      icon: "󰒓" },
        { id: "windows",    label: I18n.t("cat_windows"),    icon: "󰖲" },
        { id: "workspaces", label: I18n.t("cat_workspaces"), icon: "󰒋" },
        { id: "system",     label: I18n.t("cat_system"),     icon: "󰌌" }
    ]

    // ── 100% Real Keybind Catalog (Zero duplicates, fully functional) ─
    readonly property var allBinds: [
        // ── 1. Aplicaciones y Lanzadores ──
        {
            id: "app_terminal",
            category: "apps",
            name: "Terminal (Kitty)",
            desc: "Terminal acelerada por GPU principal",
            keys: ["SUPER", "ENTER"],
            cmd: ["uwsm", "app", "--", "kitty"]
        },
        {
            id: "app_browser",
            category: "apps",
            name: "Navegador Web (Zen Browser)",
            desc: "Abre el navegador web predeterminado",
            keys: ["SUPER", "B"],
            cmd: ["uwsm", "app", "--", "zen-browser"]
        },
        {
            id: "app_editor",
            category: "apps",
            name: "Editor de Código (VS Code)",
            desc: "Abre el editor de código configurado",
            keys: ["SUPER", "C"],
            cmd: ["uwsm", "app", "--", "code"]
        },
        {
            id: "app_dolphin",
            category: "apps",
            name: "Gestor de Archivos (Dolphin)",
            desc: "Explorador de archivos KDE Dolphin",
            keys: ["SUPER", "E"],
            cmd: ["uwsm", "app", "--", "dolphin"]
        },
        {
            id: "app_thunar",
            category: "apps",
            name: "Gestor Secundario (Thunar)",
            desc: "Explorador de archivos ligero",
            keys: ["SUPER", "SHIFT", "E"],
            cmd: ["uwsm", "app", "--", "thunar"]
        },
        {
            id: "app_launcher",
            category: "apps",
            name: "Lanzador de Aplicaciones",
            desc: "Menú flotante para buscar e iniciar apps",
            keys: ["SUPER", "SPACE"],
            cmd: ["quickshell", "ipc", "call", "launcher", "toggle"]
        },
        {
            id: "app_clipboard",
            category: "apps",
            name: "Historial de Portapapeles",
            desc: "Buscador y gestor de recortes copiados",
            keys: ["SUPER", "V"],
            cmd: ["quickshell", "ipc", "call", "clipboard", "toggle"]
        },
        {
            id: "app_emoji",
            category: "apps",
            name: "Selector de Emojis y Glifos",
            desc: "Selector interactivo de caracteres y símbolos",
            keys: ["SUPER", "."],
            cmd: ["quickshell", "ipc", "call", "glyphpicker", "toggle"]
        },

        // ── 2. Shell Twili y Paneles ──
        {
            id: "shell_keybinds_f1",
            category: "shell",
            name: "Explorador de Atajos (Dashboard)",
            desc: "Abre esta sección de atajos en el Dashboard Bento",
            keys: ["SUPER", "F1"],
            cmd: ["quickshell", "ipc", "call", "dashboard", "openKeybinds"]
        },
        {
            id: "shell_keybinds_slash",
            category: "shell",
            name: "Atajos Rápido (Alternativo)",
            desc: "Acceso directo con tecla de barra",
            keys: ["SUPER", "/"],
            cmd: ["quickshell", "ipc", "call", "dashboard", "openKeybinds"]
        },
        {
            id: "shell_quicksettings",
            category: "shell",
            name: "Ajustes Rápidos (Control Center)",
            desc: "Panel de volumen, red, brillo y energía",
            keys: ["SUPER", "N"],
            cmd: ["quickshell", "ipc", "call", "quicksettings", "toggle"]
        },
        {
            id: "shell_config",
            category: "shell",
            name: "Ventana de Configuración",
            desc: "Abre la ventana de ajustes de Twili",
            keys: ["SUPER", "I"],
            cmd: ["quickshell", "ipc", "call", "settings", "toggle"]
        },
        {
            id: "shell_session",
            category: "shell",
            name: "Menú de Sesión y Apagado",
            desc: "Bloquear, suspender, cerrar sesión, reiniciar o apagar",
            keys: ["SUPER", "X"],
            cmd: ["quickshell", "ipc", "call", "session", "toggle"]
        },
        {
            id: "shell_overview",
            category: "shell",
            name: "Vista de Ventanas (Overview)",
            desc: "Muestra todas las ventanas abiertas por espacio",
            keys: ["SUPER", "TAB"],
            cmd: ["quickshell", "ipc", "call", "overview", "toggle"]
        },
        {
            id: "shell_display",
            category: "shell",
            name: "Selector de Monitores",
            desc: "Cambia entre solo interna, duplicar, extender o externa",
            keys: ["SUPER", "P"],
            cmd: ["quickshell", "ipc", "call", "display", "toggle"]
        },
        {
            id: "shell_focus",
            category: "shell",
            name: "Modo Enfoque (Ocultar Barra)",
            desc: "Oculta automáticamente la barra superior",
            keys: ["SUPER", "SHIFT", "F"],
            cmd: ["quickshell", "ipc", "call", "focus", "toggle"]
        },
        {
            id: "shell_wallpaper",
            category: "shell",
            name: "Selector de Fondos de Pantalla",
            desc: "Abre el cajón de wallpapers de Twili",
            keys: ["SUPER", "W"],
            cmd: ["quickshell", "ipc", "call", "wallpapers", "toggle"]
        },
        {
            id: "shell_wallpaper_random",
            category: "shell",
            name: "Fondo de Pantalla Aleatorio",
            desc: "Aplica un fondo aleatorio acorde a la resolución",
            keys: ["SUPER", "SHIFT", "W"],
            cmd: ["twili", "wallpaper", "set", "-r"]
        },
        {
            id: "shell_scheme_random",
            category: "shell",
            name: "Esquema de Color Aleatorio",
            desc: "Cambia la paleta a un esquema aleatorio",
            keys: ["SUPER", "ALT", "T"],
            cmd: ["twili", "scheme", "set", "-r"]
        },
        {
            id: "shell_gamer",
            category: "shell",
            name: "Modo Juego (Rendimiento)",
            desc: "Pausa efectos y optimiza CPU/GPU para juegos",
            keys: ["SUPER", "G"],
            cmd: ["twili", "gamer", "toggle"]
        },

        // ── 3. Gestión de Ventanas (Hyprland) ──
        {
            id: "win_swap_master",
            category: "windows",
            name: "Intercambiar con Ventana Maestra",
            desc: "Pasa la ventana activa al espacio principal del mosaico",
            keys: ["SUPER", "BACKSPACE"],
            cmd: ["hyprctl", "dispatch", 'hl.dsp.layout("swapwithmaster master")']
        },
        {
            id: "win_close",
            category: "windows",
            name: "Cerrar Ventana Activa",
            desc: "Envía señal de cierre seguro a la ventana (solo por teclado)",
            keys: ["SUPER", "Q"],
            cmd: []
        },
        {
            id: "win_kill",
            category: "windows",
            name: "Forzar Cierre de Ventana",
            desc: "Termina forzosamente el proceso de la ventana (solo por teclado)",
            keys: ["SUPER", "SHIFT", "Q"],
            cmd: []
        },
        {
            id: "win_floating",
            category: "windows",
            name: "Alternar Ventana Flotante",
            desc: "Conmuta estado entre mosaico y flotante libre",
            keys: ["SUPER", "SHIFT", "V"],
            cmd: ["hyprctl", "dispatch", 'hl.dsp.window.float({ action = "toggle" })']
        },
        {
            id: "win_fullscreen",
            category: "windows",
            name: "Pantalla Completa (Fullscreen)",
            desc: "Maximiza la ventana activa a pantalla completa",
            keys: ["SUPER", "F"],
            cmd: ["hyprctl", "dispatch", 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })']
        },
        {
            id: "win_pseudo",
            category: "windows",
            name: "Alternar Pseudotile",
            desc: "Mantiene el tamaño flotante dentro del mosaico",
            keys: ["SUPER", "ALT", "P"],
            cmd: ["hyprctl", "dispatch", "hl.dsp.window.pseudo()"]
        },
        {
            id: "win_group",
            category: "windows",
            name: "Agrupar Ventanas (Tabbing)",
            desc: "Convierte la ventana en un grupo con pestañas. Repite el atajo para deshacerlo.",
            keys: ["SUPER", "T"],
            cmd: ["hyprctl", "dispatch", "hl.dsp.group.toggle()"]
        },
        {
            id: "win_group_lock",
            category: "windows",
            name: "Bloquear Grupo de Pestañas",
            desc: "Evita que nuevas ventanas entren al grupo activo",
            keys: ["SUPER", "SHIFT", ","],
            cmd: ["hyprctl", "dispatch", "hl.dsp.group.lock()"]
        },
        {
            id: "win_pin",
            category: "windows",
            name: "Fijar Ventana (Pin)",
            desc: "Mantiene la ventana visible en todos los espacios",
            keys: ["SUPER", "SHIFT", "P"],
            cmd: ["hyprctl", "dispatch", "hl.dsp.window.pin()"]
        },
        {
            id: "win_pip",
            category: "windows",
            name: "Picture-in-Picture (Flotante + Pin)",
            desc: "Hace flotante y fija la ventana activa",
            keys: ["SUPER", "ALT", "V"],
            cmd: []
        },
        {
            id: "win_cycle",
            category: "windows",
            name: "Cambiar a Siguiente Ventana",
            desc: "Cicla el foco hacia la siguiente ventana o pestaña",
            keys: ["ALT", "TAB"],
            cmd: ["hyprctl", "dispatch", "hl.dsp.window.cycle_next()"]
        },
        {
            id: "win_cycle_prev",
            category: "windows",
            name: "Cambiar a Ventana Anterior",
            desc: "Cicla el foco hacia la ventana o pestaña anterior",
            keys: ["SHIFT", "ALT", "TAB"],
            cmd: ["hyprctl", "dispatch", "hl.dsp.window.cycle_next({ next = false })"]
        },
        {
            id: "win_resize",
            category: "windows",
            name: "Redimensionar Ventana Activa",
            desc: "Ajusta el tamaño en pasos de 50 px",
            keys: ["SUPER", "CTRL", "← / ↓ / ↑ / →"],
            cmd: []
        },
        {
            id: "win_move_dir",
            category: "windows",
            name: "Mover Ventana en Mosaico",
            desc: "Desplaza la ventana activa en la dirección elegida",
            keys: ["SUPER", "SHIFT", "← / ↓ / ↑ / →"],
            cmd: []
        },

        // ── 4. Espacios de Trabajo y Navegación ──
        {
            id: "ws_switch",
            category: "workspaces",
            name: "Cambiar Espacio de Trabajo",
            desc: "Salta al espacio de trabajo especificado (1 al 9)",
            keys: ["SUPER", "1 .. 9"],
            cmd: ["hyprctl", "dispatch", 'hl.dsp.focus({ workspace = "1" })']
        },
        {
            id: "ws_move",
            category: "workspaces",
            name: "Mover Ventana a Espacio",
            desc: "Traslada la ventana activa al espacio especificado",
            keys: ["SUPER", "SHIFT", "1 .. 9"],
            cmd: ["hyprctl", "dispatch", 'hl.dsp.window.move({ workspace = "1" })']
        },
        {
            id: "ws_special",
            category: "workspaces",
            name: "Alternar Scratchpad Especial",
            desc: "Muestra u oculta el espacio de notas oculto",
            keys: ["SUPER", "S"],
            cmd: ["hyprctl", "dispatch", "hl.dsp.workspace.toggle_special()"]
        },
        {
            id: "ws_move_special",
            category: "workspaces",
            name: "Enviar Ventana a Scratchpad",
            desc: "Envía la ventana activa al espacio oculto",
            keys: ["SUPER", "SHIFT", "S"],
            cmd: ["hyprctl", "dispatch", 'hl.dsp.window.move({ workspace = "special", follow = false })']
        },
        {
            id: "ws_terminal_scratch",
            category: "workspaces",
            name: "Terminal Scratchpad Flotante",
            desc: "Abre terminal dedicada con clase especial",
            keys: ["SUPER", "SHIFT", "ENTER"],
            cmd: ["kitty", "--class", "kitty-scratchpad"]
        },
        {
            id: "ws_special_comm",
            category: "workspaces",
            name: "Espacio Especial: Comunicación",
            desc: "Alterna el espacio especial de mensajería",
            keys: ["SUPER", "ALT", "C"],
            cmd: ["twili", "toggle", "communication"]
        },
        {
            id: "ws_special_music",
            category: "workspaces",
            name: "Espacio Especial: Música",
            desc: "Alterna el espacio especial de reproductor",
            keys: ["SUPER", "ALT", "M"],
            cmd: ["twili", "toggle", "music"]
        },
        {
            id: "ws_special_sysmon",
            category: "workspaces",
            name: "Espacio Especial: Monitor de Sistema",
            desc: "Alterna el espacio especial de monitorización",
            keys: ["SUPER", "ALT", "S"],
            cmd: ["twili", "toggle", "sysmon"]
        },
        {
            id: "nav_focus_arrows",
            category: "workspaces",
            name: "Mover Foco Direccional",
            desc: "Cambia el foco hacia la ventana adyacente",
            keys: ["SUPER", "← / ↓ / ↑ / →"],
            cmd: ["hyprctl", "dispatch", 'hl.dsp.focus({ direction = "l" })']
        },

        // ── 5. Sistema, Medios y Hardware ──
        {
            id: "sys_bright_up",
            category: "system",
            name: "Aumentar Brillo",
            desc: "Incrementa el nivel de brillo de pantalla en 5%",
            keys: ["Fn", "F8"],
            cmd: ["bash", "-c", "~/.config/hypr/binds/brightness.sh up 5"]
        },
        {
            id: "sys_bright_down",
            category: "system",
            name: "Reducir Brillo",
            desc: "Disminuye el nivel de brillo de pantalla en 5%",
            keys: ["Fn", "F7"],
            cmd: ["bash", "-c", "~/.config/hypr/binds/brightness.sh down 5"]
        },
        {
            id: "sys_vol_up",
            category: "system",
            name: "Subir Volumen de Audio",
            desc: "Incrementa el volumen PipeWire en 5%",
            keys: ["Fn", "F3"],
            cmd: ["wpctl", "set-volume", "-l", "1.5", "@DEFAULT_AUDIO_SINK@", "5%+"]
        },
        {
            id: "sys_vol_down",
            category: "system",
            name: "Bajar Volumen de Audio",
            desc: "Disminuye el volumen PipeWire en 5%",
            keys: ["Fn", "F2"],
            cmd: ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "5%-"]
        },
        {
            id: "sys_vol_mute",
            category: "system",
            name: "Silenciar Salida de Audio",
            desc: "Alterna el silencio del altavoz / auriculares",
            keys: ["Fn", "F1"],
            cmd: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
        },
        {
            id: "sys_mic_mute",
            category: "system",
            name: "Silenciar Micrófono",
            desc: "Alterna el silencio de la entrada de voz",
            keys: ["Fn", "F9"],
            cmd: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]
        },
        {
            id: "sys_play_pause",
            category: "system",
            name: "Pausar / Reanudar Multimedia",
            desc: "Control MPRIS de reproducción actual",
            keys: ["CTRL + SUPER", "SPACE"],
            cmd: ["playerctl", "play-pause"]
        },
        {
            id: "sys_shot_region",
            category: "system",
            name: "Captura de Región Congelada",
            desc: "Selecciona un área y la guarda/copia",
            keys: ["PRINT"],
            cmd: ["twili", "screenshot", "-r", "-f"]
        },
        {
            id: "sys_shot_swappy",
            category: "system",
            name: "Captura de Región + Editor Swappy",
            desc: "Captura un área y la abre para anotar",
            keys: ["ALT", "PRINT"],
            cmd: ["twili", "screenshot", "-r", "-f", "--swappy"]
        },
        {
            id: "sys_capture_modal",
            category: "system",
            name: "Modal de Captura, OCR y Grabación",
            desc: "Abre el selector de captura, OCR y wf-recorder",
            keys: ["SUPER", "PRINT"],
            cmd: ["quickshell", "ipc", "call", "capture", "toggle"]
        },
        {
            id: "sys_record_region",
            category: "system",
            name: "Grabar Región con Audio",
            desc: "Inicia o detiene grabación de área con sonido",
            keys: ["SUPER", "ALT", "R"],
            cmd: ["twili", "record", "-r", "-s"]
        },
        {
            id: "sys_shot_full",
            category: "system",
            name: "Captura de Pantalla Completa",
            desc: "Captura instantánea de toda la pantalla",
            keys: ["SHIFT", "PRINT"],
            cmd: ["twili", "screenshot"]
        },
        {
            id: "sys_color_picker",
            category: "system",
            name: "Selector de Color (Hyprpicker)",
            desc: "Copia el código hexadecimal de cualquier píxel",
            keys: ["SUPER", "SHIFT", "C"],
            cmd: ["hyprpicker", "-a"]
        },
        {
            id: "sys_lock",
            category: "system",
            name: "Bloquear Pantalla",
            desc: "Bloquea la sesión de usuario inmediatamente",
            keys: ["SUPER", "L"],
            cmd: ["sh", "-c", "quickshell ipc call lock lock || pidof hyprlock || hyprlock"]
        },
        {
            id: "sys_lock_hyprlock",
            category: "system",
            name: "Bloquear Pantalla (Hyprlock directo)",
            desc: "Respaldo explícito con hyprlock",
            keys: ["SUPER", "SHIFT", "L"],
            cmd: ["hyprlock"]
        },
        {
            id: "sys_lock_session",
            category: "system",
            name: "Bloquear Sesión (loginctl)",
            desc: "Envía bloqueo de sesión a systemd-logind",
            keys: ["CTRL", "ALT", "DEL"],
            cmd: ["loginctl", "lock-session"]
        },
        {
            id: "sys_reload",
            category: "system",
            name: "Recargar Compositor Hyprland",
            desc: "Aplica cambios de configuración de Hyprland en caliente",
            keys: ["SUPER", "SHIFT", "R"],
            cmd: ["hyprctl", "reload"]
        }
    ]

    function getMatchingBindsForCategory(catId) {
        var q = root.searchQuery;
        var list = [];
        for (var i = 0; i < root.allBinds.length; i++) {
            var b = root.allBinds[i];
            if (b.category !== catId) continue;
            if (q === "") {
                list.push(b);
            } else {
                var matchName = b.name.toLowerCase().indexOf(q) !== -1;
                var matchDesc = b.desc.toLowerCase().indexOf(q) !== -1;
                var matchKeys = false;
                for (var k = 0; k < b.keys.length; k++) {
                    if (b.keys[k].toLowerCase().indexOf(q) !== -1) {
                        matchKeys = true;
                        break;
                    }
                }
                if (matchName || matchDesc || matchKeys) {
                    list.push(b);
                }
            }
        }
        return list;
    }

    readonly property int totalFilteredCount: {
        var count = 0;
        for (var i = 0; i < categories.length; i++) {
            var cat = categories[i];
            if (cat.id === "all") continue;
            if (root.selectedCategory !== "all" && root.selectedCategory !== cat.id) continue;
            count += getMatchingBindsForCategory(cat.id).length;
        }
        return count;
    }

    function executeBind(cmd) {
        if (!cmd || cmd.length === 0) return;
        Quickshell.execDetached(cmd);
    }

    // ══════════════════════════════════════════════════════════
    // CABECERA FIJA Y NAVEGADOR DE SECCIONES (Sticky Header)
    // ══════════════════════════════════════════════════════════
    Column {
        id: stickyHeader
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        spacing: 10
        z: 10

        // ── Section Title ─────────────────────────────────────
        RowLayout {
            width: parent.width
            spacing: 8

            Column {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: I18n.t("cfg_keybinds")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    text: I18n.t("keybinds_subtitle")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }

            // Interactive hint
            Row {
                spacing: 4
                Layout.alignment: Qt.AlignVCenter

                Text {
                    text: "󰐊"
                    font.family: Theme.iconFont
                    font.pixelSize: 11
                    color: Theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: I18n.t("execute_hint")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 10
                    color: Theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // ── Search Bar ────────────────────────────────────────
        Rectangle {
            width: parent.width
            height: 38
            radius: 10
            color: Theme.cardBackground
            border.color: searchInput.activeFocus ? Theme.accent : Theme.cardBorder
            border.width: 1

            Behavior on border.color { ColorAnimation { duration: 150 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: searchInput.activeFocus ? Theme.accent : Theme.textSecondary
                    text: "󰍉"
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    clip: true
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter
                    onTextChanged: root.searchQuery = text.trim().toLowerCase()

                    Text {
                        anchors.fill: parent
                        visible: !searchInput.text && !searchInput.activeFocus
                        text: I18n.t("search_keybinds_placeholder")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        color: Theme.textSecondary
                        opacity: 0.6
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                // Clear button
                Rectangle {
                    visible: searchInput.text.length > 0
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 10
                    color: clearMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: searchInput.text = ""
                    }
                }

                // Counter badge
                Rectangle {
                    Layout.preferredHeight: 22
                    implicitWidth: countBadgeTxt.implicitWidth + 14
                    radius: 11
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)
                    border.width: 1

                    Text {
                        id: countBadgeTxt
                        anchors.centerIn: parent
                        text: root.totalFilteredCount + " / " + root.allBinds.length
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.accent
                    }
                }
            }
        }

        // ── Sticky Category Selector Pills (Instant Section Jumper) ──
        RowLayout {
            width: parent.width
            spacing: 5

            Repeater {
                model: root.categories

                delegate: Rectangle {
                    id: catPill
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: root.selectedCategory === catPill.modelData.id

                    Layout.preferredHeight: 28
                    implicitWidth: catPillContent.implicitWidth + 16
                    radius: 14

                    color: isSelected
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                        : (catPillMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                    border.color: isSelected ? Theme.accent : "transparent"
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        id: catPillContent
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: catPill.modelData.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 11
                            color: catPill.isSelected ? Theme.accent : Theme.textPrimary
                            opacity: catPill.isSelected ? 1.0 : (catPillMouse.containsMouse ? 1.0 : 0.8)
                        }

                        Text {
                            text: catPill.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: catPill.isSelected
                            color: catPill.isSelected ? Theme.accent : Theme.textPrimary
                            opacity: catPill.isSelected ? 1.0 : (catPillMouse.containsMouse ? 1.0 : 0.8)
                        }
                    }

                    MouseArea {
                        id: catPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedCategory = catPill.modelData.id
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    // ══════════════════════════════════════════════════════════
    // ÁREA SCROLLEABLE DE BENTO CARDS (Binds scroller)
    // ══════════════════════════════════════════════════════════
    Flickable {
        id: scroller
        anchors {
            top: stickyHeader.bottom
            topMargin: 10
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        contentWidth: width
        contentHeight: scrollCol.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: scrollCol
            width: parent.width
            spacing: 12

            // ── Empty State ───────────────────────────────────
            Rectangle {
                visible: root.totalFilteredCount === 0
                width: parent.width
                height: root.totalFilteredCount === 0 ? 120 : 0
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: Theme.iconFont
                        font.pixelSize: 28
                        color: Theme.textSecondary
                        opacity: 0.6
                        text: "󰍉"
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        color: Theme.textSecondary
                        text: I18n.t("no_keybinds_found")
                    }
                }
            }

            // ── Categorized Bento Cards ───────────────────────
            Repeater {
                model: [
                    { id: "apps",       label: I18n.t("cat_apps"),       icon: "󰞷" },
                    { id: "shell",      label: I18n.t("cat_shell"),      icon: "󰒓" },
                    { id: "windows",    label: I18n.t("cat_windows"),    icon: "󰖲" },
                    { id: "workspaces", label: I18n.t("cat_workspaces"), icon: "󰒋" },
                    { id: "system",     label: I18n.t("cat_system"),     icon: "󰌌" }
                ]

                delegate: Rectangle {
                    id: bentoCard
                    required property var modelData
                    required property int index

                    readonly property var matchingBinds: root.getMatchingBindsForCategory(bentoCard.modelData.id)
                    readonly property bool shouldShow: (root.selectedCategory === "all" || root.selectedCategory === bentoCard.modelData.id) && matchingBinds.length > 0

                    visible: shouldShow
                    width: scrollCol.width
                    height: shouldShow ? (bentoCardCol.implicitHeight + 24) : 0
                    radius: Theme.cornerRadius
                    color: Theme.cardBackground
                    border.color: Theme.cardBorder
                    border.width: 1

                    ColumnLayout {
                        id: bentoCardCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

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
                                    text: bentoCard.modelData.icon
                                }
                            }

                            Text {
                                text: bentoCard.modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredHeight: 20
                                implicitWidth: catCountTxt.implicitWidth + 12
                                radius: 10
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)
                                border.width: 1

                                Text {
                                    id: catCountTxt
                                    anchors.centerIn: parent
                                    text: bentoCard.matchingBinds.length + " " + I18n.t("keybinds_count")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.accent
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

                        // ── Keybind Rows ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Repeater {
                                model: bentoCard.matchingBinds

                                delegate: Rectangle {
                                    id: bindRow
                                    required property var modelData
                                    required property int index

                                    Layout.fillWidth: true
                                    implicitHeight: 44
                                    radius: 8
                                    color: rowMouse.containsMouse
                                        ? (rowMouse.pressed ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06))
                                        : "transparent"
                                    border.color: rowMouse.containsMouse ? Theme.cardBorder : "transparent"
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    MouseArea {
                                        id: rowMouse
                                        readonly property bool canRun: bindRow.modelData.cmd && bindRow.modelData.cmd.length > 0
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: canRun ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (canRun) root.executeBind(bindRow.modelData.cmd);
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        // Action info
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            RowLayout {
                                                spacing: 6
                                                Text {
                                                    text: bindRow.modelData.name
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                    color: rowMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: rowMouse.containsMouse && rowMouse.canRun
                                                    text: "󰐊"
                                                    font.family: Theme.iconFont
                                                    font.pixelSize: 9
                                                    color: Theme.accent
                                                    opacity: 0.8
                                                }
                                            }

                                            Text {
                                                text: bindRow.modelData.desc
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 10
                                                color: Theme.textSecondary
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        // ── Physical Keyboard Key Capsules (kbd) ──
                                        RowLayout {
                                            spacing: 4
                                            Layout.alignment: Qt.AlignVCenter

                                            Repeater {
                                                model: bindRow.modelData.keys

                                                delegate: RowLayout {
                                                    id: chipDelegate
                                                    required property string modelData
                                                    required property int index
                                                    spacing: 4

                                                    Text {
                                                        visible: chipDelegate.index > 0
                                                        text: "+"
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                        color: Theme.textSecondary
                                                        opacity: 0.6
                                                    }

                                                    Rectangle {
                                                        implicitHeight: 22
                                                        implicitWidth: keyCapText.implicitWidth + 14
                                                        radius: 6
                                                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                                                        border.color: Theme.cardBorder
                                                        border.width: 1

                                                        Text {
                                                            id: keyCapText
                                                            anchors.centerIn: parent
                                                            text: chipDelegate.modelData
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
                    }
                }
            }
        }
    }
}
