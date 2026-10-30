import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// ============================================================
// Twili Shell Dedicated Emoji & Nerd Font Glyph Picker
// - Centered modal overlay invoked via SUPER + . or `twili glyphs`.
// - 3 Categories: Emojis, Símbolos, Nerd Font.
// - Fast bilingual search (Spanish / English keywords).
// - One-click or Enter copy to clipboard via wl-copy with toast.
// - Strict mutual exclusion with DynamicIsland, QuickSettings & Launcher.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:glyphpicker"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.pickerVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.pickerVisible

    mask: Region {
        item: root.pickerVisible ? backdropArea : null
    }

    property bool pickerVisible: false
    property string activeCategory: "emojis" // "emojis" | "symbols" | "nerdfont"
    property string searchQuery: ""
    property int selectedIndex: 0

    property var dynamicIslandRef: null
    property var quickSettingsRef: null
    property var launcherRef: null

    function open(): void {
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState === "expanded") {
            root.dynamicIslandRef.collapseToIdle();
        }
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        root.pickerVisible = true;
        root.searchQuery = "";
        root.selectedIndex = 0;
        glyphSearchInput.text = "";
        glyphSearchInput.forceActiveFocus();
    }

    function close(): void {
        root.pickerVisible = false;
        root.searchQuery = "";
    }

    function toggle(): void {
        if (root.pickerVisible) root.close();
        else root.open();
    }

    function copyGlyph(char: string, name: string): void {
        Quickshell.execDetached([
            "bash", "-c",
            "printf '%s' " + JSON.stringify(char) + " | wl-copy 2>/dev/null || printf '%s' " + JSON.stringify(char) + " | wl-copy -n"
        ]);
        if (root.dynamicIslandRef && root.dynamicIslandRef.triggerToast) {
            root.dynamicIslandRef.triggerToast(char, "Glifo Copiado", name || char);
        }
        root.close();
    }

    // ── Local Catalog of Glyphs ──────────────────────────────
    readonly property var emojiCatalog: [
        { char: "😀", name: "Sonrisa alegre", keys: "smile happy feliz alegria carita" },
        { char: "😂", name: "Risa con lágrimas", keys: "laugh tear risa llorar divertido lol" },
        { char: "🤣", name: "Risa en el suelo", keys: "rofl rolling laughing jajaja" },
        { char: "😍", name: "Ojos de corazón", keys: "love heart amor enamorado gustar" },
        { char: "🥰", name: "Sonrisa con corazones", keys: "hearts in love carino tierno" },
        { char: "😎", name: "Gafas de sol", keys: "cool sunglasses gafas chulo pro" },
        { char: "🥳", name: "Fiesta y matasuegras", keys: "party celebration celebracion cumpleanos fiesta" },
        { char: "🤔", name: "Pensativo", keys: "think thinking pensar duda sospecha hmm" },
        { char: "🤫", name: "Silencio", keys: "shh quiet silencio secreto secreto" },
        { char: "😴", name: "Durmiendo", keys: "sleep sleeping dormir sueno zzz" },
        { char: "🔥", name: "Fuego", keys: "fire fuego flame caliente hot lit trending" },
        { char: "✨", name: "Brillos", keys: "sparkles stars destellos brillo magia magic" },
        { char: "🎉", name: "Matasuegras / Confeti", keys: "tada party fest confeti fiesta celebracion" },
        { char: "🚀", name: "Cohete", keys: "rocket cohete speed velocidad despegar launch" },
        { char: "💡", name: "Bombilla", keys: "bulb idea luz light pensar solucion" },
        { char: "💻", name: "Portátil", keys: "laptop computer pc computadora compu tech" },
        { char: "🎧", name: "Auriculares", keys: "headphones audio musica music escuchar cascos" },
        { char: "☕", name: "Café", keys: "coffee cafe taza bebida drink break" },
        { char: "🍕", name: "Pizza", keys: "pizza comida food dinner cena snack" },
        { char: "🌮", name: "Taco", keys: "taco comida mexicana food cena snack" },
        { char: "👍", name: "Pulgar arriba", keys: "thumbs up like bueno ok aprobado" },
        { char: "👎", name: "Pulgar abajo", keys: "thumbs down dislike malo rechazar no" },
        { char: "👏", name: "Aplausos", keys: "clap applause aplauso bravo genial" },
        { char: "🙏", name: "Manos juntas", keys: "pray please gracias thanks por favor ruego" },
        { char: "❤️", name: "Corazón rojo", keys: "heart red love amor rojo corazon" },
        { char: "💜", name: "Corazón morado", keys: "heart purple morado violeta love" },
        { char: "💙", name: "Corazón azul", keys: "heart blue azul love" },
        { char: "🟢", name: "Círculo verde", keys: "green circle online activo verde" },
        { char: "🔴", name: "Círculo rojo", keys: "red circle error stop rojo parar" },
        { char: "⭐", name: "Estrella", keys: "star estrella favorito favorite calificar" }
    ]

    readonly property var symbolCatalog: [
        { char: "→", name: "Flecha derecha", keys: "arrow right flecha derecha apuntar" },
        { char: "←", name: "Flecha izquierda", keys: "arrow left flecha izquierda retroceder" },
        { char: "↑", name: "Flecha arriba", keys: "arrow up flecha arriba subir" },
        { char: "↓", name: "Flecha abajo", keys: "arrow down flecha abajo bajar" },
        { char: "⇒", name: "Implica doble", keys: "implies double arrow logica matematicas" },
        { char: "⇔", name: "Si y solo si", keys: "equivalent si y solo si equivalence" },
        { char: "∑", name: "Sumatoria", keys: "sum sigma sumatoria total matematicas math" },
        { char: "∏", name: "Productoria", keys: "product pi productoria matematicas" },
        { char: "√", name: "Raíz cuadrada", keys: "sqrt root raiz cuadrada matematicas" },
        { char: "∞", name: "Infinito", keys: "infinity infinito math limite siempre" },
        { char: "≈", name: "Aproximadamente", keys: "approx approximately igual similar parecido" },
        { char: "≠", name: "No es igual", keys: "not equal desigual diferente distinto" },
        { char: "≤", name: "Menor o igual", keys: "less than or equal menor o igual math" },
        { char: "≥", name: "Mayor o igual", keys: "greater than or equal mayor o igual math" },
        { char: "±", name: "Más o menos", keys: "plus minus mas o menos tolerancia" },
        { char: "×", name: "Multiplicación", keys: "multiply veces cruz multiplicacion" },
        { char: "÷", name: "División", keys: "divide entre division matematicas" },
        { char: "π", name: "Número Pi", keys: "pi constante circulo 3.1416" },
        { char: "λ", name: "Lambda", keys: "lambda funcion calculo fisica" },
        { char: "μ", name: "Micro / Mu", keys: "mu micro pequeno unidad fisica" },
        { char: "Ω", name: "Ohmio / Omega", keys: "omega ohm resistencia electrica" },
        { char: "°", name: "Grados", keys: "degree grados temperatura angulo celsius" },
        { char: "©", name: "Copyright", keys: "copyright derecho reservado legal" },
        { char: "™", name: "Marca registrada", keys: "trademark marca registrada producto" },
        { char: "✓", name: "Marca de verificación", keys: "check checkmark visto bueno correcto listo" },
        { char: "✗", name: "Marca de cruz", keys: "cross ballot mark error tachado mal" }
    ]

    readonly property var nerdCatalog: [
        { char: "󰀻", name: "Launcher / Dashboard", keys: "launcher app dashboard menu inicio grid" },
        { char: "󰖯", name: "Scratchpad / Oculto", keys: "scratchpad folder package box paquete caja" },
        { char: "󰈹", name: "Firefox / Web", keys: "firefox web browser navegador internet" },
        { char: "󰓇", name: "Spotify / Música", keys: "spotify music audio sonido reproducir" },
        { char: "󰙯", name: "Discord", keys: "discord chat chat voz amigos" },
        { char: "󰏲", name: "Telegram", keys: "telegram chat mensaje comunicacion" },
        { char: "󰊴", name: "Steam / Juegos", keys: "steam game controller joystick juego jugar" },
        { char: "󰕼", name: "VLC / Reproductor", keys: "vlc cone player video media pelicula" },
        { char: "󰓃", name: "Altavoz / Audio", keys: "speaker volume audio altavoz parlante" },
        { char: "󰝟", name: "Silencio / Mute", keys: "mute silent volume off silenciado apagado" },
        { char: "󰖔", name: "Luz Nocturna / Luna", keys: "moon night light luna noche descanso" },
        { char: "󰅍", name: "Portapapeles", keys: "clipboard paste copy portapapeles copiar" },
        { char: "󰋋", name: "Auriculares / Headset", keys: "headphones cascos auriculares diadema" },
        { char: "󰂱", name: "Bluetooth", keys: "bluetooth bt inalambrico wireless" },
        { char: "󰤨", name: "Wi-Fi Excelente", keys: "wifi red network internet senal conexion" },
        { char: "󰤮", name: "Wi-Fi Desconectado", keys: "wifi off desconectado sin internet" },
        { char: "󰂄", name: "Batería Cargando", keys: "battery charging bateria cargando energia ac" },
        { char: "󰁹", name: "Batería Llena", keys: "battery full bateria 100 pila llena" },
        { char: "󰂃", name: "Batería Crítica", keys: "battery critical alert bateria baja vacia" },
        { char: "󰒓", name: "Configuración / Gear", keys: "settings gear tuerca herramientas ajuste config" },
        { char: "󰍹", name: "Monitor / Pantalla", keys: "monitor screen display pantalla escritorio" },
        { char: "󰌌", name: "Teclado", keys: "keyboard teclado escribir input" },
        { char: "󰍽", name: "Ratón / Mouse", keys: "mouse raton cursor puntero" },
        { char: "󰘳", name: "Terminal / Código", keys: "terminal prompt bash zsh fish consola cli" },
        { char: "󰘦", name: "Rama Git", keys: "git branch rama version commit" },
        { char: "󰊢", name: "Git Repo", keys: "git github repo repositorio codigo" }
    ]

    readonly property var activeList: {
        var baseList = [];
        if (root.activeCategory === "emojis") baseList = root.emojiCatalog;
        else if (root.activeCategory === "symbols") baseList = root.symbolCatalog;
        else if (root.activeCategory === "nerdfont") baseList = root.nerdCatalog;

        var q = root.searchQuery.trim().toLowerCase();
        if (!q) return baseList;

        return baseList.filter(function(item) {
            return item.char.indexOf(q) !== -1 ||
                   item.name.toLowerCase().indexOf(q) !== -1 ||
                   item.keys.toLowerCase().indexOf(q) !== -1;
        });
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "glyphpicker"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
    }

    // ── Full-Screen Backdrop Area for Outside Clicks ──────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── Centered Modal Card ───────────────────────────────────
    Rectangle {
        id: pickerCard
        anchors.centerIn: parent
        width: 440
        height: 380
        radius: 16
        clip: true

        color: Theme.surfaceContainer
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            // Top Header: Title & Category Tabs
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    font.family: root.iconFont
                    font.pixelSize: 16
                    color: Theme.accent
                    text: "󰀻"
                }

                Text {
                    text: "Selector de Glifos"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                // Category Tabs: Emojis, Símbolos, Nerd Font
                RowLayout {
                    spacing: 4

                    Rectangle {
                        implicitWidth: 70
                        implicitHeight: 26
                        radius: 8
                        color: root.activeCategory === "emojis" ? Theme.accent : (catMouse1.containsMouse ? Theme.itemHover : "transparent")

                        Text {
                            anchors.centerIn: parent
                            text: "😀 Emojis"
                            font.pixelSize: 11
                            font.bold: root.activeCategory === "emojis"
                            color: root.activeCategory === "emojis" ? Theme.textOnPrimary : Theme.textSecondary
                        }

                        MouseArea {
                            id: catMouse1
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.activeCategory = "emojis"; root.selectedIndex = 0; }
                        }
                    }

                    Rectangle {
                        implicitWidth: 80
                        implicitHeight: 26
                        radius: 8
                        color: root.activeCategory === "symbols" ? Theme.accent : (catMouse2.containsMouse ? Theme.itemHover : "transparent")

                        Text {
                            anchors.centerIn: parent
                            text: "∑ Símbolos"
                            font.pixelSize: 11
                            font.bold: root.activeCategory === "symbols"
                            color: root.activeCategory === "symbols" ? Theme.textOnPrimary : Theme.textSecondary
                        }

                        MouseArea {
                            id: catMouse2
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.activeCategory = "symbols"; root.selectedIndex = 0; }
                        }
                    }

                    Rectangle {
                        implicitWidth: 88
                        implicitHeight: 26
                        radius: 8
                        color: root.activeCategory === "nerdfont" ? Theme.accent : (catMouse3.containsMouse ? Theme.itemHover : "transparent")

                        Text {
                            anchors.centerIn: parent
                            text: "󰀻 Nerd Font"
                            font.pixelSize: 11
                            font.bold: root.activeCategory === "nerdfont"
                            color: root.activeCategory === "nerdfont" ? Theme.textOnPrimary : Theme.textSecondary
                        }

                        MouseArea {
                            id: catMouse3
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.activeCategory = "nerdfont"; root.selectedIndex = 0; }
                        }
                    }
                }
            }

            // Search Bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 10
                color: Theme.islandSurface
                border.color: glyphSearchInput.activeFocus ? Theme.accent : Theme.islandSurfaceBorder
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: Theme.textMuted
                        text: "󰍉"
                    }

                    TextInput {
                        id: glyphSearchInput
                        Layout.fillWidth: true
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        selectByMouse: true
                        focus: true
                        clip: true

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !glyphSearchInput.text && !glyphSearchInput.inputMethodComposing
                            text: "Buscar por nombre o palabra clave (ES/EN)..."
                            color: Theme.textMuted
                            font.pixelSize: 12
                        }

                        onTextChanged: {
                            root.searchQuery = text;
                            root.selectedIndex = 0;
                        }

                        Keys.onEscapePressed: root.close()
                        Keys.onReturnPressed: {
                            if (root.activeList.length > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.activeList.length) {
                                var sel = root.activeList[root.selectedIndex];
                                root.copyGlyph(sel.char, sel.name);
                            }
                        }
                        Keys.onDownPressed: {
                            if (root.selectedIndex + 6 < root.activeList.length) root.selectedIndex += 6;
                        }
                        Keys.onUpPressed: {
                            if (root.selectedIndex - 6 >= 0) root.selectedIndex -= 6;
                        }
                        Keys.onRightPressed: {
                            if (root.selectedIndex + 1 < root.activeList.length) root.selectedIndex += 1;
                        }
                        Keys.onLeftPressed: {
                            if (root.selectedIndex - 1 >= 0) root.selectedIndex -= 1;
                        }
                    }
                }
            }

            // Grid View of Glyphs
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 10
                color: Theme.islandSurface
                border.color: Theme.islandSurfaceBorder
                border.width: 1
                clip: true

                GridView {
                    id: glyphGrid
                    anchors.fill: parent
                    anchors.margins: 6
                    cellWidth: 68
                    cellHeight: 64
                    model: root.activeList

                    delegate: Rectangle {
                        width: 62
                        height: 58
                        radius: 8
                        color: (index === root.selectedIndex) ? Theme.itemSelected : (itemMouse.containsMouse ? Theme.itemHover : "transparent")
                        border.color: (index === root.selectedIndex) ? Theme.accent : "transparent"
                        border.width: 1

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                font.family: root.activeCategory === "nerdfont" ? root.iconFont : "sans-serif"
                                font.pixelSize: 22
                                color: Theme.textPrimary
                                text: modelData.char
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.maximumWidth: 56
                                text: modelData.name
                                color: Theme.textMuted
                                font.pixelSize: 8
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedIndex = index;
                                root.copyGlyph(modelData.char, modelData.name);
                            }
                        }
                    }

                    // Empty state message
                    Text {
                        anchors.centerIn: parent
                        visible: root.activeList.length === 0
                        text: "Sin glifos coincidentes"
                        color: Theme.textMuted
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
