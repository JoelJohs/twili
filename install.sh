#!/usr/bin/env bash
# ==============================================================================
# Twili Bootstrap Script
# Valida el entorno Arch Linux, compila el CLI en Rust y enlaza el ejecutable.
# ==============================================================================
set -euo pipefail

BOLD="\033[1m"
GREEN="\033[32m"
CYAN="\033[36m"
YELLOW="\033[33m"
RED="\033[31m"
RESET="\033[0m"

echo -e "${BOLD}${CYAN}🌌 Iniciando Bootstrap del entorno Twili...${RESET}\n"

# 1. Comprobar que nos encontramos en Arch Linux
if [ -f /etc/os-release ]; then
    # shellcheck source=/dev/null
    . /etc/os-release
    if [ "${ID:-}" != "arch" ] && [ "${ID_LIKE:-}" != "arch" ]; then
        echo -e "${YELLOW}Advertencia: Twili está diseñado y optimizado para Arch Linux.${RESET}"
    fi
else
    echo -e "${YELLOW}Advertencia: No se detectó /etc/os-release.${RESET}"
fi

# 2. Comprobar pacman
if ! command -v pacman &>/dev/null; then
    echo -e "${RED}Error: 'pacman' no se encuentra disponible. Se requiere Arch Linux.${RESET}"
    exit 1
fi

# 3. Comprobar cargo y rustc
if ! command -v cargo &>/dev/null || ! command -v rustc &>/dev/null; then
    echo -e "${RED}Error: 'cargo' o 'rustc' no encontrados en el sistema.${RESET}"
    echo -e "Instálalos antes de continuar: ${BOLD}sudo pacman -S --needed rust cargo${RESET}"
    exit 1
fi

echo -e "${GREEN}✓ Rust detectado:${RESET} $(rustc --version) | $(cargo --version)"

# 4. Compilar Twili CLI en release
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

echo -e "${CYAN}→ Compilando Twili CLI nativo en modo release...${RESET}"
cargo build --release

# 5. Enlazar CLI en ~/.local/bin si no está presente
mkdir -p "$HOME/.local/bin"
BIN_TARGET="$REPO_DIR/target/release/twili"

if [ -f "$BIN_TARGET" ]; then
    ln -sf "$BIN_TARGET" "$HOME/.local/bin/twili"
    echo -e "${GREEN}✓ Enlace simbólico creado:${RESET} ~/.local/bin/twili -> $BIN_TARGET"
fi

# 6. Ejecutar diagnóstico preventivo
echo -e "\n${CYAN}→ Ejecutando diagnóstico inicial de salud (twili doctor)...${RESET}"
"$BIN_TARGET" doctor || true

echo -e "\n${BOLD}${GREEN}✓ Bootstrap finalizado con éxito.${RESET}"
echo -e "Asegúrate de tener ~/.local/bin en tu PATH."
echo -e "Para desplegar el entorno completo ejecuta:"
echo -e "  ${BOLD}twili install --verify-only${RESET}   # Para previsualizar los cambios"
echo -e "  ${BOLD}twili install${RESET}                 # Para aplicar la configuración al sistema"

