#!/bin/bash
# RetroMi Ambilight — Universal installer for RetroArch
# Works on RetroPie, Lakka, Batocera, RetroArch standalone (Linux/macOS/Windows WSL)

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SHADER_SRC="$SCRIPT_DIR/shaders"

# ── Colors ──
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${CYAN}"
echo "  ╔══════════════════════════════════════════╗"
echo "  ║       RetroMi Ambilight Installer        ║"
echo "  ║   Dynamic glow — kills static bezels     ║"
echo "  ╚══════════════════════════════════════════╝"
echo -e "${NC}"

# ── Detect RetroArch shader directory ──
detect_shader_dir() {
    local candidates=(
        # RetroPie (Raspberry Pi, SmartPi, etc.)
        "/opt/retropie/configs/all/retroarch/shaders"
        # RetroArch Linux standard
        "$HOME/.config/retroarch/shaders"
        # Flatpak RetroArch
        "$HOME/.var/app/org.libretro.RetroArch/config/retroarch/shaders"
        # Snap RetroArch
        "$HOME/snap/retroarch/current/.config/retroarch/shaders"
        # Lakka
        "/tmp/shaders"
        "/storage/.config/retroarch/shaders"
        # Batocera
        "/userdata/shaders"
        # macOS
        "$HOME/Library/Application Support/RetroArch/shaders"
        # RetroArch portable (current dir)
        "./retroarch/shaders"
    )

    for dir in "${candidates[@]}"; do
        if [ -d "$dir" ]; then
            echo "$dir"
            return 0
        fi
    done

    # Try to find from retroarch.cfg
    local cfg_candidates=(
        "$HOME/.config/retroarch/retroarch.cfg"
        "/opt/retropie/configs/all/retroarch.cfg"
        "$HOME/Library/Application Support/RetroArch/retroarch.cfg"
        "/etc/retroarch.cfg"
    )

    for cfg in "${cfg_candidates[@]}"; do
        if [ -f "$cfg" ]; then
            local shader_dir
            shader_dir=$(grep -m1 'video_shader_dir' "$cfg" 2>/dev/null | cut -d'"' -f2)
            if [ -n "$shader_dir" ] && [ -d "$shader_dir" ]; then
                echo "$shader_dir"
                return 0
            fi
        fi
    done

    return 1
}

# ── Find shader dir ──
SHADER_DIR=""

if [ -n "$1" ]; then
    # User provided path as argument
    SHADER_DIR="$1"
else
    echo -e "${BOLD}Detecting RetroArch shader directory...${NC}"
    SHADER_DIR=$(detect_shader_dir 2>/dev/null || true)
fi

if [ -z "$SHADER_DIR" ]; then
    echo -e "${YELLOW}Could not auto-detect RetroArch shader directory.${NC}"
    echo ""
    echo "Common locations:"
    echo "  RetroPie:    /opt/retropie/configs/all/retroarch/shaders"
    echo "  Linux:       ~/.config/retroarch/shaders"
    echo "  macOS:       ~/Library/Application Support/RetroArch/shaders"
    echo "  Flatpak:     ~/.var/app/org.libretro.RetroArch/config/retroarch/shaders"
    echo ""
    echo -n "Enter your RetroArch shaders path: "
    read -r SHADER_DIR
fi

if [ -z "$SHADER_DIR" ]; then
    echo -e "${RED}No path provided. Aborting.${NC}"
    exit 1
fi

# ── Create target directory ──
INSTALL_DIR="$SHADER_DIR/retromi-ambilight"
mkdir -p "$INSTALL_DIR"

# ── Copy shader files ──
echo -e "${BOLD}Installing to: ${CYAN}$INSTALL_DIR${NC}"
cp "$SHADER_SRC/ambilight.glsl" "$INSTALL_DIR/"
cp "$SHADER_SRC/ambilight.glslp" "$INSTALL_DIR/"
cp "$SHADER_SRC/ambilight-arcade-neon.glslp" "$INSTALL_DIR/"
cp "$SHADER_SRC/ambilight-living-room.glslp" "$INSTALL_DIR/"
cp "$SHADER_SRC/ambilight-cinematic.glslp" "$INSTALL_DIR/"
cp "$SHADER_SRC/ambilight-hypnotic.glslp" "$INSTALL_DIR/"

# Fix shader path reference in presets (they reference ambilight.glsl in same dir)
echo ""
echo -e "${GREEN}✓ Installed 1 shader + 5 presets${NC}"

# ── Preset selection ──
echo ""
echo -e "${BOLD}Available presets:${NC}"
echo "  1) ambilight          — Balanced default (recommended)"
echo "  2) ambilight-arcade-neon  — Punchy, saturated, neon-lit"
echo "  3) ambilight-living-room  — Warm, diffuse, nostalgic"
echo "  4) ambilight-cinematic    — Deep, subtle, immersive"
echo "  5) ambilight-hypnotic     — Vivid, strong breathing, trippy"
echo ""
echo -e "${BOLD}How to activate:${NC}"
echo "  In RetroArch:"
echo "    Quick Menu → Shaders → Load Shader Preset"
echo "    Browse to: retromi-ambilight/"
echo "    Pick any preset (.glslp)"
echo ""
echo -e "${BOLD}Tip:${NC} Save as Game/Core/Directory preset to auto-load."
echo ""

# ── Auto-ratio info ──
echo -e "${CYAN}The shader auto-detects your game's aspect ratio.${NC}"
echo "  4:3 on 16:9 screen → pillarbox glow"
echo "  16:9 native         → subtle border glow"
echo "  Vertical TATE       → wide side glow"
echo "  No configuration needed."
echo ""
echo -e "${GREEN}${BOLD}Done! Enjoy the glow.${NC}"
