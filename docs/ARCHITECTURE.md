# Twili — Arquitectura

> Este documento define **los límites de responsabilidad de cada componente y cómo se conectan entre sí**. Es la referencia antes de escribir cualquier spec individual — si una spec contradice esto, o este documento está desactualizado, o la spec está mal planteada.

## 1. Diagrama de componentes

```
┌──────────────────────────────────────────────────────────────────────┐
│                              USUARIO                                  │
└───────────────┬──────────────────────────────┬───────────────────────┘
                 │                              │
         (declara intención)            (interactúa en vivo)
                 │                              │
                 ▼                              ▼
      ┌─────────────────────┐        ┌─────────────────────────┐
      │   REPO twili (git)   │        │   SESIÓN EN VIVO          │
      │   fuente de verdad    │        │   (lo que corre ahora)   │
      └──────────┬───────────┘        └────────────┬─────────────┘
                 │                                  │
                 │  twili install / twili update     │
                 └──────────────┬───────────────────┘
                                ▼
                   ┌─────────────────────────┐
                   │      CLI `twili`          │
                   │  (único orquestador)      │
                   └────┬──────┬──────┬────────┘
                        │      │      │
          ┌─────────────┘      │      └──────────────┐
          ▼                    ▼                     ▼
  ┌───────────────┐  ┌──────────────────┐   ┌──────────────────┐
  │ Gestión de      │  │ Generación de      │   │ Gestión de         │
  │ paquetes        │  │ configs (dotfiles)  │   │ servicios systemd   │
  │ (pacman/paru)   │  │ desde templates     │   │ (--user units)      │
  └───────────────┘  └────────┬─────────┘   └──────────────────┘
                               │
                               ▼
                    ┌─────────────────────┐
                    │  Paths XDG reales     │
                    │  ~/.config/hypr/...   │
                    │  ~/.config/quickshell │
                    │  ~/.config/kitty ...  │
                    └──────────┬────────────┘
                               │ (leídos en runtime por)
       ┌───────────────────────┼───────────────────────┐
       ▼                       ▼                       ▼
┌─────────────┐      ┌──────────────────┐     ┌─────────────────┐
│  Hyprland     │      │   Quickshell        │     │  Kitty + Fish     │
│  (compositor) │◄────►│   (shell UI, QML)   │     │  (terminal)        │
└──────┬────────┘      └──────────┬─────────┘     └─────────────────┘
       │                          │
       │ exec-once                │ IPC / D-Bus
       ▼                          ▼
┌─────────────┐          ┌──────────────────┐
│ skwd-daemon   │◄────────►│  matugen           │
│ (wallpaper)   │  hook    │  (theme tokens)     │
└─────────────┘          └──────────────────┘
```

## 2. Responsabilidad de cada componente

### 2.1 CLI `twili` (Python + uv + Typer)
**Es el único punto de entrada autorizado para tocar el sistema.** Todo lo demás (agentes de código incluidos) declara intención en el repo; `twili` es quien la ejecuta.

Responsabilidades:
- Leer manifests/templates del repo.
- Instalar/actualizar paquetes de sistema (pacman/paru) de forma idempotente.
- Generar archivos de configuración reales a partir de templates + el tema activo, y depositarlos en paths XDG — con patrón híbrido: el archivo principal de cada app es **symlink** al repo (contenido humano: keybinds, gaps, layout), y solo el fragmento de colores es **generado** por `twili` en cada `theme apply` (nunca tocado a mano). Ver sección 5.
- Habilitar/recargar servicios `systemd --user` relevantes.
- Snapshots y rollback.

Lo que **no** hace: no contiene lógica de UI, no decide colores (eso es de matugen), no decide qué wallpaper mostrar (eso es de skwd-wall).

### 2.2 skwd-daemon + skwd-wall
Responsable únicamente de: elegir/mostrar wallpaper, transiciones visuales, y disparar un hook cuando el wallpaper cambia. No sabe nada de Hyprland, Quickshell, ni de Twili — es una dependencia externa que Twili orquesta, no un componente propio.

### 2.3 matugen
Responsable únicamente de: tomar una imagen (el wallpaper activo) y generar tokens de color (Material You). No escribe archivos de config finales de cada app — eso lo hacen los templates de `twili` que matugen alimenta con los tokens.

### 2.4 Pipeline de theming (la pieza que conecta 2.2 y 2.3 con todo lo demás)
```
skwd-daemon detecta cambio de wallpaper
        → dispara hook (definido dentro del repo, no a mano en el sistema)
        → hook invoca `twili theme apply <wallpaper>` (NO invoca matugen directamente)
        → twili corre matugen, obtiene tokens
        → twili renderiza templates (Hyprland colors, Quickshell theme, Kitty colors, Fish colors, GTK/Qt)
        → twili escribe a paths XDG
        → twili notifica a cada componente vivo que recargue (IPC/reload, no restart completo)
```
**Decisión de arquitectura clave**: el hook de skwd-daemon nunca llama a matugen ni escribe archivos directamente — siempre pasa por `twili`, para que la regla de "todo cambio al sistema vía el CLI" también aplique en runtime, no solo en instalación.

### 2.5 Hyprland
Consume configs generadas por `twili` (colores, gaps, animations, keybinds). Arranca `skwd-daemon` y `quickshell` vía `exec-once`. No tiene lógica propia de Twili más allá de su `.conf`.

### 2.6 Quickshell (QML)
La capa de UI: Bar, Launcher, Dashboard, Control Center, Settings Window, Notifications, OSD, Context Menus. Cada componente QML es un módulo independiente que:
- Lee el tema activo (generado por `twili`) para pintarse.
- Se comunica con el sistema (volumen, brillo, red, batería) vía servicios D-Bus estándar — no reimplementa esa lógica, la consume.
- Cuando el usuario cambia algo desde la UI (ej. seleccionar un scheme en Control Center), **no escribe el cambio directamente** — invoca `twili theme <preset>` por subproceso asíncrono (`Quickshell.Process`), y `twili` es quien aplica el cambio real. Esto mantiene la regla de "un solo camino de escritura al sistema" incluso desde la UI.
- **Excepción — estado en tiempo real**: volumen, brillo y control de media (MPRIS) **no pasan por `twili`**. Son estado transitorio, no configuración reproducible: Quickshell los controla directo vía `pamixer` / `brightnessctl` / `playerctl`. Pasar cada movimiento de slider por un subproceso Python (`uv run`) introduciría lag sin ningún beneficio de reproducibilidad.

### 2.7 Kitty + Fish
Consumidores pasivos del theming — leen archivos de color generados por `twili`, se recargan cuando `twili` se lo indica (`kitty @ set-colors`, `fish` source).

## 3. Regla arquitectónica central (una sola vía de escritura para configuración)

No importa si el cambio viene de: un agente de código, el usuario desde Quickshell, o un hook de skwd-daemon — **todo cambio de configuración o theming real al sistema pasa por el CLI `twili`**. Ningún componente escribe configs de otro componente directamente, y ningún componente llama a pacman/systemctl por su cuenta.

Esta regla aplica a **configuración persistente y theming** (lo que tiene sentido reinstalar con `twili install`). **No** aplica a estado del sistema en tiempo real (volumen, brillo, media): eso lo maneja Quickshell directo, ver excepción en 2.6.

Esto es lo mismo que ya está en `AGENTS.md` sección 1, pero aplicado también a los componentes en *runtime*, no solo a los agentes de código. Vale la pena dejarlo explícito aquí porque es una decisión de diseño, no solo una regla de conducta.

## 4. Estructura de carpetas del repo (mapeo a componentes)

```
~/Twili/
├── AGENTS.md, CONTEXT.md, GEMINI.md                      ← gobernanza
├── bin/
│   ├── twili                                             ← lanzador uv run del CLI
│   └── skwd-wall                                         ← wrapper en espacio de usuario para skwd-daemon
├── specs/                                                ← especificaciones y contratos de features
│   ├── 001-twili-cli-core/
│   └── 002-cli-phase1-ops/
├── src/twili/                                            ← el CLI (única lógica de sistema)
│   ├── cli.py                                            ← puntos de entrada Typer (install, update, doctor, wallpaper, backup, restore)
│   ├── core/                                             ← subsistemas de bajo nivel y contratos
│   │   ├── config.py                                     ← parser TOML de manifiestos
│   │   ├── executor.py                                   ← ejecución segura de subprocesos (sin shell=True)
│   │   ├── logger.py                                     ← logging estructurado append-only JSON Lines
│   │   ├── paths.py                                      ← resolución dinámica de rutas XDG (State, Data, Config)
│   │   ├── privileged.py                                 ← orquestación verify-only de comandos con elevación
│   │   └── state.py                                      ← verificaciones de paquetes pacman y subvolúmenes btrfs
│   ├── modules/                                          ← lógica de negocio por dominio
│   │   ├── delta.py                                      ← cálculo de deltas y persistencia atómica de StateRecord
│   │   ├── doctor.py                                     ← auditoría diagnóstica integral de 4 categorías (read-only)
│   │   ├── dotfiles.py                                   ← gestión de symlinks y dotfiles
│   │   ├── packages.py                                   ← orquestación de paquetes pacman/aur
│   │   ├── services.py                                   ← gestión de unidades systemd --user
│   │   ├── snapshots.py                                  ← creación y restauración de snapshots btrfs
│   │   └── wallpaper.py                                  ← orquestación de wallpapers en espacio de usuario
│   └── utils/
│       └── xdg.py                                        ← utilidades XDG legadas (congeladas bajo FR-010)
├── config/                                               ← fuente de verdad de configs (templates)
│   ├── hypr/
│   ├── quickshell/
│   ├── kitty/
│   ├── fish/
│   └── matugen/
├── hooks/                                                ← hooks de skwd-daemon (llaman a `twili`, no a matugen directo)
├── scripts/
└── docs/
    └── ARCHITECTURE.md
```

## 5. Decisiones de arquitectura (resueltas — la spec de `twili install` parte de aquí)

- **Symlinks vs. generación directa a XDG → patrón híbrido (resuelto)**. El archivo principal de cada app en destino es **symlink** al repo (contenido humano: keybinds, gaps, layout, general — lo edita una persona, no un generador), e incluye una línea que importa el fragmento de colores (ej. `source = ~/.config/hypr/colors.conf` en `hyprland.conf`). Solo el fragmento de colores es **generado** por `twili` en cada `theme apply` y nunca se toca a mano. Mismo patrón para Quickshell/Kitty/Fish: principal por symlink, colores generados aparte. Así un cambio de wallpaper jamás pisa ediciones manuales, y el repo solo versiona la fuente + los templates de los fragmentos (los archivos generados en destino no se versionan, por lo que git no se ensucia con cada cambio de tema).
- **Cómo la UI (Quickshell) invoca a `twili` → subproceso asíncrono `Quickshell.Process` (resuelto)**. Vale para cambios de configuración/tema (reproducibles). Excepción: controles en tiempo real (volumen, brillo, MPRIS) van directo a `pamixer`/`brightnessctl`/`playerctl`, sin pasar por `twili` — ver 2.6.
- **Formato de manifest de paquetes → TOML declarativo `packages.toml` (resuelto)**. Python 3.11+ trae `tomllib` en stdlib, cero dependencias extra. El esquema exacto (grupos pacman vs AUR, opcionales) se define en la spec de `twili install`.

## 6. Comandos Privilegiados: Modelo Verify-Only (Opción 2 / Principio IV / FR-009)

`twili` **NUNCA ejecuta comandos que requieran privilegios elevados (`sudo`, `root`) de forma automática**, ni de forma directa ni a través de credenciales en caché. 

La ejecución de comandos privilegiados es responsabilidad exclusiva del usuario humano en una terminal externa independiente. El CLI `twili` opera bajo un contrato estricto **verify-only**:

1. **Detect**: Módulos como `packages.py` o `snapshots.py` no ejecutan subprocesos con `sudo`. En su lugar, construyen instancias de `PrivilegedCommand(cmd, reason, verify)` con callables de verificación de solo lectura (read-only queries como `pacman -Qq`, `btrfs subvolume get-default`, o existencia de rutas en disco).
2. **Display**: El CLI muestra de forma clara e interactiva con Rich el propósito y el comando exacto al usuario.
3. **Confirm**: El CLI solicita confirmación explícita mediante `Confirm.ask("¿Ya ejecutaste este comando en otra terminal?")`.
4. **Verify (`verify_confirmed`)**: En vez de ejecutar el comando, `twili` invoca exclusivamente la función de verificación de efecto real (`priv_cmd.verify()`).
5. **Continuar o Fallar**: Si la verificación falla o el usuario no confirma, el CLI cancela la operación y sale con código de error (`!= 0`).

**Ventajas clave del modelo:**
- **Seguridad y auditoría:** `privileged.py` no importa ni llama a `run_command` (garantizado por test estructural). Es físicamente imposible que un llamador automatizado ejecute `sudo` a través de `twili`.
- **Inmunidad al caché de credenciales:** Evita que comandos hijos se ejecuten sin supervisión cuando hay credenciales de `sudo` activas en memoria (`tty_tickets`).
- **Compatibilidad con entornos sin TTY:** Funciona de forma segura y predecible en subprocesos lanzados desde entornos gráficos como Quickshell o CI.

**Excepción declarada**: `services.py` ejecuta `systemctl --user` directamente (sin pasar por `privileged.py`), porque no requiere `sudo`/privilegios elevados — está fuera del alcance de FR-009 por diseño, no por descuido. Sí propaga y verifica su código de retorno como cualquier operación con efecto real.

## 7. Nuevos Módulos y Comandos de Operaciones (Fase 1 Ops / 002)

### 7.1 Módulos Core y de Negocio

- **`twili.core.paths`**: Resolución centralizada y dinámica de rutas de estado y configuración XDG (`get_xdg_state_home`, `get_xdg_data_home`, `get_xdg_config_home`). Implementado de forma aislada para preservar los módulos de `001-twili-cli-core` congelados bajo `FR-010`.
- **`twili.core.logger`**: Logger estructurado append-only en formato JSON Lines (`OperationLog`, `log_operation`). Registra en `$XDG_STATE_HOME/twili/logs/twili.log` cada corrida de `install` y `update` con timestamp ISO-8601 UTC, duración en segundos, comando, argumentos, estado (`SUCCESS`/`FAILED`) y detalles del delta o causas de error.
- **`twili.modules.delta`**: Orquestación del estado del sistema:
  - `StateRecord`: Modelo serializable del estado aplicado (paquetes, servicios, dotfiles, hash del manifiesto).
  - Persistencia atómica de `state.json`: Implementada mediante el patrón POSIX seguro `write-tmp + flush + fsync + os.replace()` para prevenir corrupción de estado ante cortes abruptos.
  - `DeltaSet` y `compute_delta()`: Cálculo en memoria de diferencias exactas entre el manifiesto deseado y el último estado persistido. Permite fast-exit en < 0.5s si no hay cambios, o focalizar las acciones exclusivamente en los componentes nuevos o modificados.
- **`twili.modules.doctor`**: Motor de auditoría integral del sistema (`DoctorAuditor`, `DoctorReport`, `DiagnosticCheck`). Opera de forma 100% solo lectura frente al manifiesto declarado.
- **`twili.modules.wallpaper`**: Orquestación de fondos de pantalla en espacio de usuario. Valida archivos y directorios y delega en el backend `skwd-wall` sin requerir elevación de privilegios ni disparar el pipeline de theming completo.

### 7.2 Comando `twili doctor`

Proporciona diagnóstico integral e interactivo auditando 4 categorías:
1. **Paquetes**: Presencia física de cada paquete pacman y AUR vía `is_package_installed`.
2. **Servicios de Usuario**: Estado `active` y `enabled` de unidades `systemd --user` declaradas vía `systemctl --user is-active/is-enabled`.
3. **Dotfiles**: Existencia de enlaces simbólicos y validez de sus destinos hacia el repositorio.
4. **Almacenamiento / Snapshots**: Existencia y accesibilidad del directorio `/.snapshots`.

Salida visual formateada mediante tabla Rich. Retorna estrictamente código de salida `0` si el 100% de las verificaciones son conformes, o código `1` ante cualquier divergencia.

---

## 8. A Futuro / Backlog de Optimizaciones

> **Convención del Proyecto**: Cualquier hallazgo de optimización, mejora de rendimiento o refinamiento técnico que no afecte la correctitud ni bloquee la funcionalidad de Twili se documenta en esta sección. Estos hallazgos no bloquean la fase o spec en curso y sirven de insumo para iteraciones dedicadas.

### 8.1 Optimización de Latencia en Wallpaper Set (SC-004)

- **Target Provisional Inicial**: `< 0.30s` (definido sin medición base en spec 002).
- **Medición Real en Sistema Físico**: `~1.012s` total wall-clock.
- **Desglose de la Medición**:
  - **Inicialización de CPython + CLI Typer**: `~0.25s` (arranque del intérprete, carga de librerías Typer/Rich/Click y validación previa de la ruta de imagen).
  - **IPC con skwd-daemon y Transición Wayland**: `~0.75s` (invocación de `skwd wall apply` que se comunica con `/run/user/1000/skwd/daemon.sock` y aguarda la animación visual de fade en Quickshell/Wayland).
- **Vías de Optimización para el Backlog**:
  1. **IPC directo por UNIX Domain Socket**: Comunicar `twili` directamente con `$XDG_RUNTIME_DIR/skwd/daemon.sock` usando `socket` de la librería estándar de Python, evitando la sobrecarga de dos niveles de fork/exec de subprocesos (`skwd-wall` -> `skwd`). Ahorro estimado: `~30-50ms`.
  2. **Modo No Bloqueante (Fire-and-Forget)**: Si el CLI solo necesita solicitar el cambio sin esperar a que `skwd-daemon` concluya la animación visual en pantalla, despachar la solicitud y retornar de inmediato. Ahorro estimado: `~0.70s` (respuesta del comando en `~0.25s`).
  3. **Proceso Residente / Daemon de Twili**: Mantener un proceso de Twili caliente (servicio de usuario `systemd` o socket activation) o compilar el CLI con PyInstaller/Nuitka para eliminar el tiempo de inicialización del runtime de CPython (`~0.25s`). Combinado con el modo no bloqueante, permitiría tiempos de respuesta inferiores a `20ms`.

