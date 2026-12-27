pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell - KeybindsService
// Single source of truth for Hyprland & Twili keybinds used by
// KeybindsPage and BarTooltip (3.4).
// ============================================================
Singleton {
    id: root

    property var activeHyprBinds: []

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

    function refresh(): void {
        hyprBindsProc.running = false;
        hyprBindsProc.running = true;
    }

    function formatKeyName(raw: string): string {
        if (!raw) return "";
        var up = raw.toUpperCase();
        if (up === "SUPER" || up === "SUPER_L" || up === "SUPER_R") return "Super";
        if (up === "CTRL" || up === "CONTROL") return "Ctrl";
        if (up === "SHIFT") return "Shift";
        if (up === "ALT") return "Alt";
        if (up === "TAB") return "Tab";
        if (up === "SPACE") return "Space";
        if (up === "ENTER" || up === "RETURN") return "Enter";
        if (up === "PRINT") return "Print";
        if (up.length === 1) return up;
        if (/^F\d+$/.test(up)) return up;
        return raw.charAt(0).toUpperCase() + raw.slice(1).toLowerCase();
    }

    function formatKeys(keys: var): string {
        if (!keys || !keys.length) return "";
        var out = [];
        for (var i = 0; i < keys.length; i++) {
            var k = formatKeyName(String(keys[i]));
            if (k !== "") out.push(k);
        }
        return out.join("+");
    }

    function formatHyprBind(b: var): string {
        if (!b || !b.key) return "";
        var mask = b.modmask || 0;
        var parts = [];
        if (mask & 64) parts.push("Super");
        if (mask & 4) parts.push("Ctrl");
        if (mask & 8) parts.push("Alt");
        if (mask & 1) parts.push("Shift");
        var k = formatKeyName(String(b.key));
        if (k !== "") parts.push(k);
        return parts.join("+");
    }

    function _findLiveBindForCmd(cmd: var): string {
        if (!cmd || !cmd.length || !root.activeHyprBinds || !root.activeHyprBinds.length) return "";
        var joined = cmd.join(" ");
        for (var i = 0; i < root.activeHyprBinds.length; i++) {
            var b = root.activeHyprBinds[i];
            if (!b) continue;
            var arg = String(b.arg || "");
            var disp = String(b.dispatcher || "");
            if (arg.indexOf(joined) !== -1) {
                return formatHyprBind(b);
            }
            // Match IPC targets like "quicksettings toggle", "session toggle", "overview toggle", "focus toggle"
            if (cmd.length >= 5 && cmd[0] === "quickshell" && cmd[1] === "ipc" && cmd[2] === "call") {
                var ipcTail = cmd[3] + " " + cmd[4];
                if (arg.indexOf(ipcTail) !== -1) return formatHyprBind(b);
            }
            if (joined.indexOf("toggle_special") !== -1 && (disp === "togglespecialworkspace" || arg.indexOf("toggle_special") !== -1)) {
                return formatHyprBind(b);
            }
        }
        return "";
    }

    function shortcutForId(bindId: string): string {
        if (!bindId) return "";
        for (var i = 0; i < root.allBinds.length; i++) {
            var item = root.allBinds[i];
            if (item.id === bindId) {
                var live = _findLiveBindForCmd(item.cmd);
                if (live !== "") return live;
                return formatKeys(item.keys);
            }
        }
        return "";
    }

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
            name: "Configuración",
            desc: "Abre la pestaña Configuración del panel",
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
}
