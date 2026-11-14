# Twili — Patrones de Diseño y Decisiones de Arquitectura

> Este documento registra los patrones técnicos de código y las decisiones visuales del ecosistema Twili. Su objetivo es evitar desviaciones, alucinaciones o inconsistencias en implementaciones futuras de agentes y desarrolladores.

---

## 1. Reglas Fundamentales del Ecosistema

1. **Declaración en el repositorio, aplicación por el CLI:** Ningún componente ni agente escribe configuraciones directamente en el sistema (`~/.config/`, `/etc/`). Toda modificación se define en el repositorio (manifiestos, plantillas, código fuente) y se aplica mediante `twili install` o `twili update`.
2. **Cero comandos privilegiados automáticos:** El código y los agentes nunca ejecutan `sudo` ni comandos root de forma desatendida. Cuando se requieran privilegios de administrador, se informa la acción y el comando exacto al usuario para su ejecución manual.
3. **Cero polling y bajo consumo en reposo:** Todo monitoreo debe basarse en eventos (inotify con `FileView`, sockets UNIX de Wayland/Hyprland, D-Bus o señales). No se permiten bucles de sondeo activo ni llamadas periódicas a subprocesos de shell.

---

## 2. Patrones de Código y Arquitectura

### 2.1 Backend CLI en Rust (`twili`)
El CLI de orquestación reside en `src/` y está escrito en Rust 2021:

* **Lectura directa de pseudo-sistemas:** Las lecturas de métricas en `src/stats.rs` consultan directamente `/proc/stat`, `/proc/meminfo`, `/sys/class/hwmon/` y `/sys/class/drm/` usando `std::fs::read_to_string` y parsers nativos. Queda prohibido recurrir a comandos shell tipo `awk`, `cut`, `sed` o pipelines para métricas.
* **Streaming de telemetría sin forks:** `twili stats --watch` emite un flujo continuo de JSON en stdout con flush inmediato (`std::io::stdout().flush()`). El servicio consumidor en Quickshell (`TelemetryService.qml`) mantiene un único proceso persistente y parsea cada línea entrante sin generar forks recurrentes.
* **Control atómico de compositor vía socket IPC:** El Modo Gamer (`src/gamer.rs`) se comunica directamente con el socket UNIX de Hyprland (`$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock`). Envía comandos empaquetados (`batch`) en un solo mensaje para alternar animaciones, blur, sombras y márgenes de forma atómica.
* **Validación cromática determinista:** `src/theme.rs` implementa el cálculo de luminancia relativa y contraste WCAG (ISO 9241-395), refinando los acentos y las superficies tonales para asegurar contrastes mínimos de 4.5:1 (AA) o 7.0:1 (AAA) antes de escribir plantillas.

### 2.2 Arquitectura de Interfaz en Quickshell (Qt6 / QML)
La interfaz de usuario corre sobre Quickshell en `src/quickshell/files/`:

* **Servicios Singleton Desacoplados:** Toda lógica de negocio y comunicación con el sistema se encapsula en singletons declarados en `src/quickshell/files/services/`:
  * `Theme.qml`: Paleta cromática HCT, tokens cinemáticos y dimensiones.
  * `ConfigService.qml`: Persistencia y sincronización de sobreescrituras en vivo.
  * `BatteryService.qml`: Gestión de umbral de carga Asus (80%), salud y telemetría.
  * `BrightnessService.qml`: Control de brillo mediante `brightnessctl`.
  * `WallpaperService.qml`: Catálogo determinista y selección de fondos estáticos y de video.
  * `TelemetryService.qml`: Consumo del stream de `twili stats --watch`.
* **Máscaras de Entrada Estrictas (`mask: Region`):** Cada ventana de tipo `PanelWindow` que cubra la pantalla completa (`anchors.fill: parent`) debe declarar una propiedad `mask: Region` asignada exclusivamente al elemento interactivo visible. Las áreas transparentes no deben interceptar eventos del ratón.
* **Suspensión de Timers y Animaciones:**
  * Los temporizadores que actualizan interfaces (`currentTime`, barras de reproducción, tacómetros) deben condicionar su ejecución a `root.visible` o `root.isOpen`.
  * Las animaciones continuas (bucles infinitos, rotaciones de carátulas o decoraciones) deben pausarse (`running: false`) mientras el componente no esté visible en pantalla.
* **Persistencia Atómica de Estado:**
  * Todo archivo de estado se guarda bajo `$XDG_STATE_HOME/twili/` (con fallback a `~/.local/state/twili/`).
  * Las escrituras desde QML o scripts deben escribirse primero a un archivo temporal (`.tmp`) y reemplazarse atómicamente para prevenir corrupción de datos en lecturas concurrentes.

---

## 3. Patrones y Decisiones Visuales (UI / UX / Theming)

### 3.1 Geometría del Chasis: Tríptico y Dynamic Island
La barra superior no es una franja rectangular plana; implementa la arquitectura de muescas orgánicas inspirada en `Brain_Shell`:

* **Tríptico Perimetral (`Bar.qml`):** Tres bloques geométricos anclados al borde superior:
  * **Muesca Izquierda (`lNotch`):** Indicador de espacios de trabajo, pastilla de scratchpad flotante y selector de modo.
  * **Muesca Central (`cNotch`):** Dynamic Island en reposo que morphing hacia el Dashboard Bento completo.
  * **Muesca Derecha (`rNotch`):** Reloj display, pastillas de audio PipeWire, nivel de batería Asus y accesos directos.
* **Continuidad de Chasis (`SeamlessBarShape.qml`):** El fondo físico del Dashboard (900 x 520 px) es renderizado por la propia muesca central de `Bar.qml` expandiendo su geometría en Y. `Dashboard.qml` actúa como la capa de contenido interactivo sobre esa superficie, evitando bordes dobles o desalineaciones.

### 3.2 Liquid Glass y Translucidez Calibrada
Twili utiliza un sistema de cristal líquido con dos motores desacoplados:

* **Motor Shell (`Theme.shellLiquidEnabled`):**
  * `shellLiquidOpacity: 0.75` (75% de opacidad base sobre superficies).
  * `shellCrystalIntensity: 0.22` (borde especular superior de 1 px para delimitar contornos).
* **Motor Terminal (`Theme.terminalLiquidEnabled`):**
  * `terminalLiquidOpacity: 0.88` (88% de opacidad en Kitty para garantizar lectura de código).
* **Regla de Opacidad No Cascada:** La opacidad translúcida se aplica exclusivamente al canal alfa del color de fondo (`Rectangle.color: Qt.rgba(base.r, base.g, base.b, opacity)`). Los textos, iconos, botones y sliders deben conservar opacidad sólida (1.0) para mantener nitidez tipográfica y contraste.

### 3.3 Jerarquía Cromática HCT (Material M3 / Caelestia)
La paleta se estructura en cinco niveles de elevación tonal HCT extraídos mediante Matugen y refinados en Rust:

| Rol de Token | Propósito | Nivel Tonal |
| :--- | :--- | :--- |
| `surfaceLowest` | Fondos de pantalla bloqueada y base más profunda | Tonal 4 |
| `surfaceLow` | Fondo de ventanas contenedoras | Tonal 10 |
| `surfaceContainer` | Chasis principal de la barra y Dynamic Island | Tonal 12 |
| `surfaceHigh` | Tarjetas interiores Bento (`cardBackground`) | Tonal 17 |
| `surfaceHighest` | Elementos flotantes elevados, chips y tooltips | Tonal 22 |

* **Contrastes Garantizados:** Los textos principales (`textPrimary`) usan `textOnSurface` con ratio mayor a 7:1 contra el fondo. Los textos secundarios (`textSecondary` y `textMuted`) mantienen un mínimo de 4.5:1.

### 3.4 Cinemática y Curvas Bézier
Quedan prohibidas las animaciones lineales (`Easing.Linear`) o movimientos bruscos sin desaceleración física:

* `Theme.curveFastSpatial` (`[0.42, 1.67, 0.21, 0.90, 1.0, 1.0]`): Despliegues elásticos con ligero rebote (overshoot) para apertura de islas, toasts y modales.
* `Theme.curveDefaultSpatial` (`[0.38, 1.21, 0.22, 1.00, 1.0, 1.0]`): Transiciones fluidas entre pestañas del Dashboard y redimensionamiento de contenedores.
* `Theme.curveAccel` (`[0.30, 0.00, 0.80, 0.15, 1.0, 1.0]`): Repliegue rápido de menús y colapso de OSDs.
* `Theme.curveDecel` (`[0.05, 0.70, 0.10, 1.00, 1.0, 1.0]`): Entradas direccionales inmediatas.
* **Feedback Táctil:** Los botones interactivos aplican micro-escalas (`scale: pressed ? 0.96 : (hovered ? 1.02 : 1.0)`) con animaciones de 120 ms.

### 3.5 Perfil de Renderizado y Preservación de GPU (Vega 3)
El entorno está calibrado para funcionar fluido en APUs de bajo consumo (AMD Radeon Vega 3 con memoria DDR4 compartida):

* **Configuración Base de Hyprland (`decorations.lua`):**
  * `blur: passes = 2`, `size = 6`, `vibrancy = 0.40`, `contrast = 0.95`, `xray = true`, `new_optimizations = true`.
  * `shadow: enabled = true`, `range = 15`, `render_power = 2`.
* **Layer Rules Focalizadas (`layer_rules.lua`):**
  * Desactivar animaciones del compositor (`no_anim = true`) en `^twili:.*` para permitir que QML controle su propia cinemática interna sin efecto doble-zoom.
  * Aplicar `blur = true` únicamente a las superficies que flotan sobre el escritorio (`twili:bar`, `twili:launcher`, `twili:session`, `twili:quicksettings`, `twili:notifications`, `twili:wallpaper-drawer`, `twili:dynamic-island`).
  * **Prohibido blur en `twili:dashboard`:** El fondo del Dashboard ya lo dibuja la muesca expandida de `twili:bar`. Aplicar blur a `twili:dashboard` duplica las pasadas de Kawase sobre el área de 900x520 px, saturando el ancho de banda de VRAM.
  * **Prohibido blur en `twili:visualizer`:** Las barras de espectro CAVA se actualizan a 60 FPS; aplicarles blur satura la GPU innecesariamente.
  * `ignore_alpha = 0.35`: Ignora bordes antialiasing y efectos hover translúcidos sin cortar el cuerpo del panel.

---

## 4. Tipografía del Sistema

| Rol | Familia Tipográfica | Uso |
| :--- | :--- | :--- |
| **Display** | `Outfit` / `Inter` / Fuente Sans del sistema | Títulos, reloj principal, cabeceras del Dashboard |
| **UI** | Fuente de interfaz del sistema (Medium / SemiBold) | Botones, pestañas, etiquetas de configuración |
| **Monospace** | `JetBrains Mono` / `Fira Code` | Terminales, métricas numéricas, IPs, badges de hardware |
| **Iconos** | `Symbols Nerd Font` | Glifos del sistema en barra, menú y tarjetas |

---

## 5. Criterios de Verificación y No Regresión

Antes de dar por válida cualquier nueva característica o refactorización:

1. **Pruebas en Rust:** Ejecutar `cargo test` asegurando que los 49 tests (unitarios y de integración) pasen al 100%.
2. **Validación de Sintaxis QML:** Comprobar que `qmllint` valide sin errores de sintaxis sobre los archivos en `src/quickshell/files/`.
3. **Ausencia de Rutas Absolutas:** Ningún archivo debe contener rutas fijas como `/home/usuario`. Utilizar variables de entorno (`$HOME`, `$XDG_CONFIG_HOME`, `$XDG_STATE_HOME`, `$XDG_RUNTIME_DIR`).
4. **Verificación de Clics:** Probar que hacer clic fuera de las tarjetas no sea bloqueado por rectángulos transparentes sin máscara.
