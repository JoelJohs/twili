#!/usr/bin/env bash
# ==============================================================================
# Twili Bootstrap Script
# Valida el entorno Arch Linux, resuelve dependencias y sincroniza el entorno uv.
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

# 3. Comprobar o instalar 'uv'
if ! command -v uv &>/dev/null; then
    echo -e "${CYAN}→ 'uv' no encontrado en el sistema. Instalando uv en espacio de usuario...${RESET}"
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
fi

if ! command -v uv &>/dev/null; then
    echo -e "${RED}Error: No fue posible inicializar 'uv'. Por favor instálalo manualmente.${RESET}"
    exit 1
fi

echo -e "${GREEN}✓ uv detectado:${RESET} $(uv --version)"

# 4. Sincronizar dependencias del proyecto Python con uv
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

echo -e "${CYAN}→ Sincronizando entorno virtual y dependencias de Twili...${RESET}"
uv sync

# 5. Enlazar CLI en ~/.local/bin si no está presente
mkdir -p "$HOME/.local/bin"
if [ ! -L "$HOME/.local/bin/twili" ] && [ ! -f "$HOME/.local/bin/twili" ]; then
    ln -s "$REPO_DIR/.venv/bin/twili" "$HOME/.local/bin/twili"
    echo -e "${GREEN}✓ Enlace simbólico creado:${RESET} ~/.local/bin/twili -> $REPO_DIR/.venv/bin/twili"
fi

# 6. Ejecutar diagnóstico preventivo
echo -e "\n${CYAN}→ Ejecutando diagnóstico inicial de salud (twili doctor)...${RESET}"
uv run twili doctor || true

echo -e "\n${BOLD}${GREEN}✓ Bootstrap finalizado con éxito.${RESET}"
echo -e "Para desplegar el entorno completo ejecuta:"
echo -e "  ${BOLD}twili install --verify-only${RESET}   # Para previsualizar los cambios"
echo -e "  ${BOLD}twili install${RESET}                 # Para aplicar la configuración al sistema"
