import QtQuick
import QtQuick.Layouts
import "../../../"
import "../cards/config"
import "../cards/config/rows/ScrollHelper.js" as ScrollHelper

// ============================================================
// Twili Shell - ConfigView (7-Page Registry + Lazy Loader + Search)
// ============================================================

Item {
    id: root

    property string activePageId: "appearance"
    property string searchQuery: ""
    property string _pendingTarget: ""
    property Item _trackedNode: null
    property Item _trackedFlick: null
    property real _lastProgrammaticY: -1
    property bool _programmaticScroll: false
    property bool _userScrolled: false

    readonly property var pages: [
        { id: "appearance", icon: "󰏘", label: I18n.t("cfg_page_appearance"), description: I18n.t("cfg_page_appearance_desc"), source: "../cards/config/AppearancePage.qml" },
        { id: "windows",    icon: "󱂬", label: I18n.t("cfg_page_windows"),    description: I18n.t("cfg_page_windows_desc"),    source: "../cards/config/WindowsPage.qml" },
        { id: "display",    icon: "󰍹", label: I18n.t("cfg_page_display"),    description: I18n.t("cfg_page_display_desc"),    source: "../cards/config/DisplayPage.qml" },
        { id: "energy",     icon: "󰌪", label: I18n.t("cfg_page_energy"),     description: I18n.t("cfg_page_energy_desc"),     source: "../cards/config/EnergyPage.qml" },
        { id: "lockboot",   icon: "󰌾", label: I18n.t("cfg_page_lockboot"),   description: I18n.t("cfg_page_lockboot_desc"),   source: "../cards/config/LockBootPage.qml" },
        { id: "keybinds",   icon: "󰌌", label: I18n.t("cfg_page_keybinds"),   description: I18n.t("cfg_page_keybinds_desc"),   source: "../cards/config/KeybindsPage.qml" },
        { id: "system",     icon: "󰒓", label: I18n.t("cfg_page_system"),     description: I18n.t("cfg_page_system_desc"),     source: "../cards/config/SystemConfigPage.qml" }
    ]

    readonly property var searchIndex: [
        // Apariencia
        { page: "appearance", target: "theme_mode",        label: I18n.lang === "es" ? "Modo oscuro / claro / auto" : "Dark / Light / Auto mode",   keywords: "oscuro claro auto tema dark light theme mode modo fondo" },
        { page: "appearance", target: "color_style",       label: I18n.lang === "es" ? "Estilo de color y paletas" : "Color style & palettes",        keywords: "estilo color paleta pastel vivido solido natural expresivo frutal arcoiris neutro monocromo palette style" },
        { page: "appearance", target: "shell_glass",       label: I18n.lang === "es" ? "Cristal en la barra y paneles" : "Glass on bar and panels",   keywords: "cristal barra paneles liquid glass transparencia translucidez bar" },
        { page: "appearance", target: "shell_opacity",     label: I18n.lang === "es" ? "Opacidad de la barra" : "Bar opacity",                        keywords: "opacidad barra cristal opacity bar" },
        { page: "appearance", target: "shell_border_glow", label: I18n.lang === "es" ? "Brillo del borde" : "Border highlight",                       keywords: "brillo borde cristal border highlight" },
        { page: "appearance", target: "terminal_glass",    label: I18n.lang === "es" ? "Transparencia en la terminal" : "Terminal translucency",      keywords: "terminal kitty transparencia cristal translucency" },
        { page: "appearance", target: "terminal_opacity",  label: I18n.lang === "es" ? "Opacidad de la terminal" : "Terminal opacity",                keywords: "opacidad terminal kitty opacity" },
        { page: "appearance", target: "reduce_motion",     label: I18n.lang === "es" ? "Reducir movimiento" : "Reduce motion",                         keywords: "reducir movimiento animaciones accesibilidad reduce motion animations" },
        { page: "appearance", target: "desktop_clock",     label: I18n.lang === "es" ? "Reloj en el fondo" : "Desktop clock",                           keywords: "reloj fondo escritorio fecha hora desktop clock wallpaper" },
        { page: "appearance", target: "desktop_widgets",       label: I18n.lang === "es" ? "Widgets de escritorio" : "Desktop widgets",                    keywords: "widgets escritorio musica sistema cpu ram desktop" },
        { page: "appearance", target: "desktop_waves",         label: I18n.lang === "es" ? "Ondas de sonido" : "Sound waves",                               keywords: "ondas sonido audio cava musica escritorio desktop waves" },
        { page: "appearance", target: "desktop_widgets_move",  label: I18n.lang === "es" ? "Mover widgets" : "Move widgets",                                keywords: "mover widgets arrastrar posicion rejilla escritorio drag move" },
        { page: "appearance", target: "desktop_widgets_reset", label: I18n.lang === "es" ? "Restablecer posiciones de widgets" : "Reset widget positions",  keywords: "restablecer posiciones widgets reset desktop" },
        { page: "appearance", target: "ui_font",           label: I18n.lang === "es" ? "Letra de la interfaz" : "Interface font",                     keywords: "letra fuente tipografia interfaz ui font" },
        { page: "appearance", target: "mono_font",         label: I18n.lang === "es" ? "Letra monoespaciada" : "Monospace font",                      keywords: "letra fuente monoespaciada codigo mono font" },
        { page: "appearance", target: "avatar",            label: I18n.lang === "es" ? "Foto de perfil" : "Profile photo",                  keywords: "avatar foto perfil imagen face profile" },
        // Ventanas
        { page: "windows", target: "gaps_in",       label: I18n.lang === "es" ? "Margen entre ventanas" : "Inner window gap",             keywords: "margen ventanas interior gaps_in gaps" },
        { page: "windows", target: "gaps_out",      label: I18n.lang === "es" ? "Margen exterior" : "Outer screen gap",                   keywords: "margen exterior pantalla gaps_out gaps" },
        { page: "windows", target: "rounding",      label: I18n.lang === "es" ? "Redondeo de esquinas" : "Corner rounding",               keywords: "redondeo esquinas rounding radius" },
        { page: "windows", target: "border_size",   label: I18n.lang === "es" ? "Grosor del borde" : "Border thickness",                  keywords: "grosor borde border size" },
        { page: "windows", target: "shadows",       label: I18n.lang === "es" ? "Sombras en ventanas" : "Window shadows",                 keywords: "sombras ventanas shadows" },
        { page: "windows", target: "shadow_range",  label: I18n.lang === "es" ? "Alcance de sombra" : "Shadow range",                     keywords: "alcance sombra shadow range" },
        { page: "windows", target: "blur_vibrancy", label: I18n.lang === "es" ? "Viveza del desenfoque" : "Blur vibrancy",                keywords: "viveza desenfoque blur vibrancy" },
        { page: "windows", target: "gpu_eco",       label: I18n.lang === "es" ? "Ahorro de gráfica" : "GPU power saving",                 keywords: "ahorro grafica gpu eco vfr" },
        { page: "windows", target: "focus_now",     label: I18n.lang === "es" ? "Modo Enfoque (activar ahora)" : "Focus Mode (enable now)", keywords: "modo enfoque focus ocultar barra" },
        { page: "windows", target: "focus_boot",    label: I18n.t("focus_boot"),                                                          keywords: "iniciar enfoque arranque boot focus" },
        { page: "windows", target: "focus_hover",   label: I18n.t("hover_notches"),                                                       keywords: "expandir muescas raton hover notches" },
        { page: "windows", target: "reset_visuals", label: I18n.lang === "es" ? "Restablecer ajustes de ventanas" : "Reset window settings", keywords: "restablecer overrides visuales reset windows" },
        // Pantalla
        { page: "display", target: "display_projection",      label: I18n.lang === "es" ? "Proyección de pantalla" : "Display projection",  keywords: "proyeccion pantalla monitor externo duplicar extender display monitor" },
        { page: "display", target: "night_light",             label: I18n.lang === "es" ? "Luz nocturna" : "Night light",                   keywords: "luz nocturna azul calido hyprsunset night light" },
        { page: "display", target: "night_light_temp",        label: I18n.t("night_light_temp_label"),                                      keywords: "temperatura kelvin luz nocturna color temperature" },
        { page: "display", target: "screen_filter",           label: I18n.lang === "es" ? "Filtro de pantalla" : "Screen filter",           keywords: "filtro pantalla shader chroma sepia hdr grises invertir filter" },
        { page: "display", target: "screen_filter_intensity", label: I18n.lang === "es" ? "Intensidad del filtro" : "Filter intensity",     keywords: "intensidad filtro shader intensity" },
        // Energía
        { page: "energy", target: "power_profile",      label: I18n.lang === "es" ? "Perfil de energía" : "Power profile",                keywords: "perfil energia ahorro equilibrado rendimiento power profile" },
        { page: "energy", target: "auto_power_profile", label: I18n.lang === "es" ? "Cambiar perfil al enchufar" : "Switch profile on charger", keywords: "perfil automatico enchufar cargador bateria auto power" },
        { page: "energy", target: "battery_limit",      label: I18n.t("sys_charge_limit"),                                                keywords: "limite carga 80 bateria cuidado asus battery care threshold" },
        { page: "energy", target: "gamer_mode",         label: I18n.lang === "es" ? "Modo Gamer" : "Gamer Mode",                          keywords: "modo gamer juego latencia rendimiento" },
        { page: "energy", target: "idle_dim",           label: I18n.t("idle_dim"),                                                        keywords: "atenuar pantalla brillo inactividad reposo dim idle" },
        { page: "energy", target: "idle_lock",          label: I18n.t("idle_lock"),                                                       keywords: "bloqueo sesion inactividad reposo lock idle" },
        { page: "energy", target: "idle_suspend",       label: I18n.t("idle_suspend"),                                                    keywords: "suspension dormir suspender reposo inactividad suspend sleep nunca" },
        // Bloqueo e inicio
        { page: "lockboot", target: "lockscreen_preset", label: I18n.lang === "es" ? "Estilo de pantalla de bloqueo" : "Lock screen layout", keywords: "bloqueo muesca estilo reloj hyprlock lockscreen notch" },
        { page: "lockboot", target: "sddm_wallpaper",    label: I18n.lang === "es" ? "Fondo de inicio de sesión" : "Login wallpaper",        keywords: "fondo inicio sesion sddm login wallpaper" },
        { page: "lockboot", target: "sddm_sync",         label: I18n.lang === "es" ? "Sincronizar pantalla de inicio" : "Sync login screen", keywords: "sincronizar sddm inicio sesion sync" },
        // Atajos
        { page: "keybinds", target: "", label: I18n.lang === "es" ? "Atajos de teclado" : "Keyboard shortcuts", keywords: "atajos teclas keybinds shortcuts hyprland" },
        // Sistema y Mantenimiento
        { page: "system", target: "language",            label: I18n.lang === "es" ? "Idioma de la interfaz" : "Interface language",       keywords: "idioma espanol ingles language es en" },
        { page: "system", target: "wipe_clipboard",      label: I18n.t("clipboard_history_label"),                                         keywords: "vaciar portapapeles historial clipboard wipe" },
        { page: "system", target: "clear_notifications", label: I18n.t("notifications_history_label"),                                     keywords: "purgar notificaciones historial notifications clear" },
        { page: "system", target: "purge_thumbnails",    label: I18n.t("thumbnails_cache_label"),                                          keywords: "purgar miniaturas cache thumbnails" },
        { page: "system", target: "ingest_wallpapers",   label: I18n.t("wallpaper_ingest_title"),                                          keywords: "importar optimizar fondos raw wallpaper ingest" },
        { page: "system", target: "rescan_wallpapers",   label: I18n.lang === "es" ? "Volver a analizar los fondos" : "Rescan wallpapers", keywords: "analizar escanear fondos catalogo wallpaper scan mantenimiento" },
        { page: "system", target: "restart_audio",       label: I18n.lang === "es" ? "Reiniciar el audio" : "Restart audio",               keywords: "reiniciar audio sonido pipewire wireplumber cava mantenimiento" },
        { page: "system", target: "update_twili",        label: I18n.lang === "es" ? "Actualizar Twili" : "Update Twili",                  keywords: "actualizar twili update dotfiles mantenimiento" },
        { page: "system", target: "copy_logs",           label: I18n.lang === "es" ? "Copiar registros" : "Copy logs",                     keywords: "copiar registros logs journalctl mantenimiento" },
        { page: "system", target: "diagnostics",         label: I18n.lang === "es" ? "Diagnóstico del sistema" : "System diagnostics",     keywords: "diagnostico doctor comprobar sistema salud" },
        { page: "system", target: "restart_shell",       label: I18n.t("shell_restart_label"),                                             keywords: "reiniciar shell quickshell restart" },
        { page: "system", target: "about_specs",         label: I18n.t("specs_title"),                                                     keywords: "acerca especificaciones hardware copiar about specs creditos" }
    ]

    function _norm(s: string): string {
        return (s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    }

    function _pageLabel(pageId: string): string {
        for (var i = 0; i < root.pages.length; i++) {
            if (root.pages[i].id === pageId) return root.pages[i].label;
        }
        return "";
    }

    readonly property var searchResults: {
        var q = root._norm(root.searchQuery.trim());
        if (!q) return [];
        var out = [];
        for (var i = 0; i < root.searchIndex.length; i++) {
            var entry = root.searchIndex[i];
            var pLabel = root._pageLabel(entry.page);
            var hay = root._norm(entry.label + " " + entry.keywords + " " + pLabel);
            if (hay.indexOf(q) !== -1) {
                out.push({
                    page: entry.page,
                    target: entry.target,
                    label: entry.label,
                    pageLabel: pLabel
                });
            }
        }
        return out;
    }

    readonly property string activePageSource: {
        for (var i = 0; i < root.pages.length; i++) {
            if (root.pages[i].id === root.activePageId) return root.pages[i].source;
        }
        return root.pages.length > 0 ? root.pages[0].source : "";
    }

    function _findTarget(obj, name) {
        if (!obj || !name) return null;
        if (obj.objectName === name) return obj;
        var kids = obj.children;
        if (!kids) return null;
        for (var i = 0; i < kids.length; i++) {
            var found = root._findTarget(kids[i], name);
            if (found) return found;
        }
        return null;
    }

    function _stopTracking(): void {
        settleTimer.stop();
        root._trackedNode = null;
        root._trackedFlick = null;
        root._lastProgrammaticY = -1;
        root._userScrolled = false;
    }

    function _scrollToTracked(rehighlight: bool): void {
        if (!root._trackedNode || !root._trackedFlick || root._userScrolled) return;
        root._programmaticScroll = true;
        ScrollHelper.ensureVisible(root._trackedNode, 20);
        root._lastProgrammaticY = root._trackedFlick.contentY;
        root._programmaticScroll = false;
        if (rehighlight && typeof root._trackedNode.pulseHighlight === "function") {
            root._trackedNode.pulseHighlight();
        }
    }

    Timer {
        id: settleTimer
        interval: 1000
        repeat: false
        onTriggered: root._stopTracking()
    }

    // Re-scroll target during the first second if async content (e.g. palettes) shifts layout
    Connections {
        target: root._trackedFlick
        function onContentYChanged() {
            if (!root._trackedFlick || root._programmaticScroll) return;
            if (Math.abs(root._trackedFlick.contentY - root._lastProgrammaticY) > 1) {
                root._userScrolled = true;
                root._stopTracking();
            }
        }
        function onContentHeightChanged() {
            if (!root._trackedNode || root._userScrolled) return;
            Qt.callLater(function() { root._scrollToTracked(true); });
        }
    }

    function _revealPendingTarget(): void {
        if (!root._pendingTarget || !pageLoader.item) return;
        var targetName = root._pendingTarget;
        root._pendingTarget = "";
        root._stopTracking();
        Qt.callLater(function() {
            if (!pageLoader.item) return;
            var node = root._findTarget(pageLoader.item, targetName);
            if (node) {
                var flick = ScrollHelper.findFlickable(node);
                root._trackedNode = node;
                root._trackedFlick = flick;
                root._userScrolled = false;
                if (flick) {
                    root._scrollToTracked(true);
                    settleTimer.restart();
                } else {
                    ScrollHelper.ensureVisible(node, 20);
                    if (typeof node.pulseHighlight === "function") node.pulseHighlight();
                }
            }
        });
    }

    function navigateToResult(item): void {
        if (!item) return;
        sidebar.clearSearch();
        root._stopTracking();
        var samePage = (root.activePageId === item.page);
        root._pendingTarget = item.target || "";
        root.activePageId = item.page;
        if (samePage && pageLoader.status === Loader.Ready) {
            root._revealPendingTarget();
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 4
        spacing: 12

        ConfigSidebar {
            id: sidebar
            Layout.preferredWidth: 210
            Layout.minimumWidth: 210
            Layout.maximumWidth: 210
            Layout.fillHeight: true
            pages: root.pages
            currentPageId: root.activePageId
            searchResults: root.searchResults
            onSearchQueryChanged: {
                root.searchQuery = searchQuery;
                selectedResultIndex = 0;
            }
            onPageSelected: function(pageId) {
                root.activePageId = pageId;
            }
            onResultActivated: function(item) {
                root.navigateToResult(item);
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            // Only the active page is loaded; stays loaded across Dashboard tab switches
            Loader {
                id: pageLoader
                anchors.fill: parent
                source: root.activePageSource
                onLoaded: root._revealPendingTarget()
            }
        }
    }
}
