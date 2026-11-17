#!/usr/bin/env bash
# ==============================================================================
# Twili Master Installer
# Orquesta la instalación de twili-cli, twili-dots, quickshell, sddm y wallpapers.
# ==============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TWILI_CLI_DIR="${TWILI_CLI_DIR:-$REPO_DIR/../twili-cli}"
TWILI_DOTS_DIR="${TWILI_DOTS_DIR:-$REPO_DIR/../twili-dots}"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
WALLPAPER_DEST="$XDG_DATA_HOME/twili/wallpapers"

if ! command -v pacman &>/dev/null; then
    echo "Error: se requiere Arch Linux (pacman)." >&2
    exit 1
fi

# 1. Instalar o verificar twili-cli
if ! command -v twili &>/dev/null; then
    if [ -d "$TWILI_CLI_DIR" ]; then
        echo "→ Compilando twili-cli..."
        (cd "$TWILI_CLI_DIR" && cargo build --release)
        sudo install -Dm755 "$TWILI_CLI_DIR/target/release/twili" /usr/local/bin/twili
    else
        echo "Error: twili no está en PATH y no se encontró $TWILI_CLI_DIR" >&2
        exit 1
    fi
fi

# 2. Desplegar twili-dots (si existe el repo hermano)
if [ -d "$TWILI_DOTS_DIR" ]; then
    echo "→ Aplicando dotfiles desde $TWILI_DOTS_DIR..."
    mkdir -p "$XDG_CONFIG_HOME/hypr" "$XDG_CONFIG_HOME/kitty"
    cp -a "$TWILI_DOTS_DIR/hyprland/." "$XDG_CONFIG_HOME/hypr/"
    cp -a "$TWILI_DOTS_DIR/kitty/." "$XDG_CONFIG_HOME/kitty/"
    [ -f "$TWILI_DOTS_DIR/bin/skwd-wall" ] && sudo install -Dm755 "$TWILI_DOTS_DIR/bin/skwd-wall" /usr/local/bin/skwd-wall
fi

# 3. Desplegar Quickshell, SDDM y Wallpapers
echo "→ Desplegando Quickshell en $XDG_CONFIG_HOME/quickshell..."
mkdir -p "$XDG_CONFIG_HOME/quickshell"
cp -a "$REPO_DIR/quickshell/." "$XDG_CONFIG_HOME/quickshell/"

if [ -d "$REPO_DIR/sddm/twili" ]; then
    echo "→ Desplegando tema SDDM en /usr/share/sddm/themes/twili..."
    sudo mkdir -p /usr/share/sddm/themes/twili
    sudo cp -a "$REPO_DIR/sddm/twili/." /usr/share/sddm/themes/twili/
fi

mkdir -p "$WALLPAPER_DEST"
find "$REPO_DIR/wallpapers" -maxdepth 1 -type f ! -name 'README.md' ! -name '.gitkeep' -exec cp -n {} "$WALLPAPER_DEST/" \;

# 4. Aplicar tema inicial
echo "→ Inicializando tema Twili..."
twili theme apply || true
echo "✓ Instalación de Twili completada."
