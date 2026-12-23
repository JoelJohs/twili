#!/usr/bin/env bash
# ==============================================================================
# Twili Master Installer
# Orquesta la instalación de twili-cli (~/.local/bin/twili), twili-dots,
# quickshell, sddm, wallpapers y estado inicial en $XDG_STATE_HOME/twili/.
# ==============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TWILI_CLI_DIR="${TWILI_CLI_DIR:-$REPO_DIR/../twili-cli}"
TWILI_DOTS_DIR="${TWILI_DOTS_DIR:-$REPO_DIR/../twili-dots}"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE_REPOS="$XDG_STATE_HOME/twili/repos"
LOCAL_BIN="$HOME/.local/bin"
WALLPAPER_DEST="$XDG_DATA_HOME/twili/wallpapers"

if ! command -v pacman &>/dev/null; then
    echo "Error: se requiere Arch Linux (pacman)." >&2
    exit 1
fi

# 1. Compilar e instalar twili-cli en ~/.local/bin/twili
mkdir -p "$LOCAL_BIN"
if [ -d "$TWILI_CLI_DIR" ]; then
    echo "→ Compilando twili-cli..."
    (cd "$TWILI_CLI_DIR" && cargo build --release)
    install -Dm755 "$TWILI_CLI_DIR/target/release/twili" "$LOCAL_BIN/twili"
elif ! command -v twili &>/dev/null; then
    echo "Error: twili no está en PATH y no se encontró $TWILI_CLI_DIR" >&2
    exit 1
fi

# 2. Inicializar clones de estado en $XDG_STATE_HOME/twili/repos/
mkdir -p "$STATE_REPOS"
init_state_repo() {
    local name="$1" src_dir="$2" remote_url="$3"
    local dest="$STATE_REPOS/$name"
    if [ ! -d "$dest/.git" ]; then
        if [ -d "$src_dir/.git" ]; then
            git clone "$src_dir" "$dest"
            local origin_url
            origin_url="$(git -C "$src_dir" remote get-url origin 2>/dev/null || echo "$remote_url")"
            git -C "$dest" remote set-url origin "$origin_url"
        else
            git clone --depth=1 "$remote_url" "$dest"
        fi
    fi
}

init_state_repo "twili-cli" "$TWILI_CLI_DIR" "${TWILI_CLI_REPO:-git@github.com:JoelJohs/twili-cli.git}"
init_state_repo "twili-dots" "$TWILI_DOTS_DIR" "${TWILI_DOTS_REPO:-git@github.com:JoelJohs/twili-dots.git}"
init_state_repo "twili" "$REPO_DIR" "${TWILI_REPO:-git@github.com:JoelJohs/twili.git}"

# 3. Desplegar twili-dots (si existe el repo hermano)
if [ -d "$TWILI_DOTS_DIR" ]; then
    echo "→ Aplicando dotfiles desde $TWILI_DOTS_DIR..."
    mkdir -p "$XDG_CONFIG_HOME/hypr" "$XDG_CONFIG_HOME/kitty" "$XDG_CONFIG_HOME/qt6ct" "$XDG_CONFIG_HOME/fish/conf.d"
    cp -a "$TWILI_DOTS_DIR/hyprland/." "$XDG_CONFIG_HOME/hypr/"
    cp -a "$TWILI_DOTS_DIR/kitty/." "$XDG_CONFIG_HOME/kitty/"
    [ -d "$TWILI_DOTS_DIR/qt6ct" ] && cp -a "$TWILI_DOTS_DIR/qt6ct/." "$XDG_CONFIG_HOME/qt6ct/"
    [ -f "$TWILI_DOTS_DIR/starship/starship.toml" ] && cp -a "$TWILI_DOTS_DIR/starship/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
    [ -d "$TWILI_DOTS_DIR/fish/conf.d" ] && cp -a "$TWILI_DOTS_DIR/fish/conf.d/." "$XDG_CONFIG_HOME/fish/conf.d/"
fi

# 4. Desplegar Quickshell, SDDM y Wallpapers
echo "→ Desplegando Quickshell en $XDG_CONFIG_HOME/quickshell..."
mkdir -p "$XDG_CONFIG_HOME/quickshell"
cp -a "$REPO_DIR/quickshell/." "$XDG_CONFIG_HOME/quickshell/"

mkdir -p "$WALLPAPER_DEST"
find "$REPO_DIR/wallpapers" -maxdepth 1 -type f ! -name 'README.md' ! -name '.gitkeep' -exec cp -n {} "$WALLPAPER_DEST/" \;

# 5. Guardar sync-state.json inicial
cat > "$XDG_STATE_HOME/twili/sync-state.json" <<EOF
{
  "cli_rev": "$(git -C "$STATE_REPOS/twili-cli" rev-parse HEAD)",
  "dots_rev": "$(git -C "$STATE_REPOS/twili-dots" rev-parse HEAD)",
  "shell_rev": "$(git -C "$STATE_REPOS/twili" rev-parse HEAD)"
}
EOF

# 6. Aplicar tema inicial (genera sddm_theme.conf y fondo difuminado)
echo "→ Inicializando tema Twili..."
DEFAULT_WP="$WALLPAPER_DEST/twili-default.png"
[ -f "$DEFAULT_WP" ] || DEFAULT_WP="$REPO_DIR/wallpapers/twili-default.png"
"$LOCAL_BIN/twili" theme apply --wallpaper "$DEFAULT_WP"

# 7. Desplegar tema SDDM completo y activarlo
if [ -d "$REPO_DIR/sddm/twili" ]; then
    SDDM_CONF="$XDG_STATE_HOME/twili/sddm_theme.conf"
    SDDM_BLUR="${XDG_CACHE_HOME:-$HOME/.cache}/twili/sddm_wallpaper_blurred.png"
    [ -f "$SDDM_BLUR" ] || SDDM_BLUR="${XDG_CACHE_HOME:-$HOME/.cache}/twili/lock_wallpaper_blurred.png"
    if [ ! -f "$SDDM_CONF" ] || [ ! -f "$SDDM_BLUR" ]; then
        echo "Error: twili theme apply no generó $SDDM_CONF o $SDDM_BLUR" >&2
        exit 1
    fi
    echo "→ Desplegando tema SDDM en /usr/share/sddm/themes/twili..."
    sudo mkdir -p /usr/share/sddm/themes/twili /etc/sddm.conf.d
    sudo install -m 0644 "$REPO_DIR/sddm/twili/Main.qml" /usr/share/sddm/themes/twili/Main.qml
    sudo install -m 0644 "$REPO_DIR/sddm/twili/metadata.desktop" /usr/share/sddm/themes/twili/metadata.desktop
    sudo install -m 0644 "$SDDM_CONF" /usr/share/sddm/themes/twili/theme.conf
    sudo install -m 0644 "$SDDM_BLUR" /usr/share/sddm/themes/twili/background_blurred.png
    [ -f "$REPO_DIR/wallpapers/twili-default.png" ] && sudo install -m 0644 "$REPO_DIR/wallpapers/twili-default.png" /usr/share/sddm/themes/twili/background.png
    sudo install -m 0644 "$REPO_DIR/sddm/10-twili.conf" /etc/sddm.conf.d/10-twili.conf
fi
echo "✓ Instalación de Twili completada."
