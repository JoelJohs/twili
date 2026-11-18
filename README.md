# Twili

Shell de escritorio en **Quickshell (Qt6 QML)**, tema **SDDM** y fondos base para **Hyprland** en Arch Linux, optimizado con presupuesto cero-FBO para **AMD Ryzen 3 / Radeon Vega 3**.

## Repositorios del ecosistema

| Repo | Rol |
| --- | --- |
| [`twili`](https://github.com/JoelJohs/twili) | UI Quickshell (`quickshell/`), tema SDDM (`sddm/twili/`), `manifest.toml` e `install.sh` |
| [`twili-cli`](https://github.com/JoelJohs/twili-cli) | Binario `twili` en Rust (instalador, `update`, `doctor`, theming M3, captura, resizer, modo gamer) |
| [`twili-dots`](https://github.com/JoelJohs/twili-dots) | Configuración Lua de Hyprland, Kitty, `twili/cli.json`, servicios `systemd --user` y `packages.toml` |

## Descarga e instalación

Los 3 repositorios son **privados**, así que requiere **Arch Linux** (`pacman`), `git`, `base-devel`, `rustup` (`rustup default stable`) y acceso SSH a GitHub configurado (`ssh -T git@github.com` o `gh auth login`).

```bash
mkdir -p ~/Twili && cd ~/Twili
git clone git@github.com:JoelJohs/twili.git
git clone git@github.com:JoelJohs/twili-cli.git
git clone git@github.com:JoelJohs/twili-dots.git

cd twili
./install.sh
```

> `install.sh` compila `twili-cli` en `~/.local/bin/twili`, inicializa los clones de estado en `$XDG_STATE_HOME/twili/repos/`, despliega dotfiles/Quickshell/SDDM (pide `sudo` para `/usr/share/sddm/themes/twili`) y aplica el tema inicial.

Para instalar paquetes del manifiesto (`packages.toml`), habilitar servicios de usuario y verificar el sistema:

```bash
~/.local/bin/twili install
systemctl --user daemon-reload
systemctl --user enable --now twili-shell.service twili-wallpaper-guard.service twili-resizer.service
~/.local/bin/twili doctor --json
```

### Guía rápida si lo instala un agente (IA) en una máquina limpia

1. Verificar que el usuario ya tenga SSH con GitHub (`ssh -T git@github.com`); si no, pedirle que configure su llave SSH o `gh auth login`.
2. Clonar los 3 repos por SSH en `~/Twili/` (`twili`, `twili-cli`, `twili-dots`).
3. No ejecutar comandos con `sudo` por cuenta propia: pedirle al usuario que corra manualmente `./install.sh` (copia `sddm/twili` a `/usr/share/sddm/themes/twili`) y `~/.local/bin/twili install` (instala paquetes `pacman`/AUR y `/etc/NetworkManager/conf.d/wifi-powersave-off.conf`).
4. Tras confirmar, habilitar los 3 servicios `--user` y certificar `failed: 0` con `~/.local/bin/twili doctor --json`.

## Actualización

```bash
~/.local/bin/twili update
```

## Estructura

- `quickshell/`: barra, Dynamic Island, launcher, dashboard, lockscreen y servicios (`FileView` sin polling).
- `sddm/twili/`: tema SDDM con fondos pre-renderizados (`sddm_wallpaper_blurred.png`) y presets de layout.
- `wallpapers/`: fondos por defecto desplegados en `$XDG_DATA_HOME/twili/wallpapers`.
- `manifest.toml`: manifiesto de despliegue consumido por `twili update` y `twili doctor`.
