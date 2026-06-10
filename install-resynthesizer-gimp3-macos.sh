#!/usr/bin/env bash
# Builds and installs the resynthesizer plugin for GIMP 3.x on macOS.
#
# No MacPorts required. Uses Homebrew for build-time deps and GIMP.app's
# own bundled libraries for linking, so nothing extra is needed at runtime.
#
# Usage:
#   bash install-resynthesizer-gimp3-macos.sh            # install
#   bash install-resynthesizer-gimp3-macos.sh uninstall  # remove plugin + build deps

set -e

GIMP_VERSION="3.2.4"
GIMP_DIR="gimp-${GIMP_VERSION}"
GIMP_TAR="${GIMP_DIR}.tar.xz"
GIMP_URL="https://download.gimp.org/gimp/v${GIMP_VERSION%.*}/${GIMP_TAR}"
GIMP_APP="/Applications/GIMP.app"
RESYNTH_BRANCH="resynthesizer3"
RESYNTH_DIR="resynthesizer"
BUILD_DIR="resynth-build"
PLUGIN_DIR="$HOME/Library/Application Support/GIMP/$(gimp --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)/plug-ins"
BUILD_DEPS="meson ninja babl gegl gexiv2"
HERE="$(cd "$(dirname "$0")" && pwd)"

# ---- Uninstall ---------------------------------------------------------------
if [[ "${1}" == "uninstall" ]]; then
    echo "==> Removing resynthesizer plugins..."
    rm -rf \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/resynthesizer \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/plug-in-heal-selection \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/plug-in-heal-transparency \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/plug-in-resynth-controls \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/plug-in-map-style \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/plug-in-render-texture \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/plug-in-uncrop \
        "$HOME/Library/Application Support/GIMP"/*/plug-ins/plug-in-resynth-fill-pattern
    echo "==> Removing build deps (skips anything used by other formulae)..."
    brew uninstall --ignore-dependencies $BUILD_DEPS 2>/dev/null || true
    rm -f /usr/local/lib/pkgconfig/gexiv2.pc
    echo "Done. Restart GIMP to confirm the plugins are gone."
    exit 0
fi

# ---- Preflight ---------------------------------------------------------------
if [[ ! -d "$GIMP_APP" ]]; then
    echo "Error: GIMP.app not found at $GIMP_APP"
    echo "Install GIMP 3.x first: brew install --cask gimp"
    exit 1
fi

# ---- Install build deps ------------------------------------------------------
echo "==> Installing build dependencies..."
newly_installed=()
for pkg in $BUILD_DEPS; do
    if ! brew list "$pkg" &>/dev/null; then
        brew install "$pkg"
        newly_installed+=("$pkg")
    fi
done

# gexiv2's Homebrew bottle names its .pc file gexiv2-0.xx.pc instead of
# gexiv2.pc, which breaks pkg-config lookups. Add a symlink if needed.
if ! pkg-config --exists gexiv2 2>/dev/null; then
    gexiv_pc="$(find /usr/local/lib/pkgconfig -name 'gexiv2-*.pc' | head -1)"
    if [[ -n "$gexiv_pc" ]]; then
        ln -sf "$gexiv_pc" /usr/local/lib/pkgconfig/gexiv2.pc
        echo "    (created gexiv2.pc symlink -> $gexiv_pc)"
    fi
fi

# ---- Download GIMP source (headers only, never built) ------------------------
cd "$HERE"
if [[ ! -d "$GIMP_DIR" ]]; then
    echo "==> Downloading GIMP ${GIMP_VERSION} source (headers only)..."
    curl -L -o "$GIMP_TAR" "$GIMP_URL"
    xzcat "$GIMP_TAR" | tar x
    rm "$GIMP_TAR"

    vmaj="${GIMP_VERSION%%.*}"
    vmin="${GIMP_VERSION#*.}"; vmin="${vmin%%.*}"
    vmic="${GIMP_VERSION##*.}"
    sed \
        -e "s/@GIMP_MAJOR_VERSION@/$vmaj/" \
        -e "s/@GIMP_MINOR_VERSION@/$vmin/" \
        -e "s/@GIMP_MICRO_VERSION@/$vmic/" \
        -e "s/@GIMP_API_VERSION@/$vmaj.$vmin/" \
        -e "s/@GIMP_VERSION@/$vmaj.$vmin.$vmic/" \
        "${GIMP_DIR}/libgimpbase/gimpversion.h.in" \
        > "${GIMP_DIR}/libgimpbase/gimpversion.h"
fi

# ---- Clone resynthesizer -----------------------------------------------------
if [[ ! -d "$RESYNTH_DIR" ]]; then
    echo "==> Cloning resynthesizer..."
    git clone https://github.com/bootchk/resynthesizer.git \
        --branch "$RESYNTH_BRANCH" \
        --depth 1 \
        "$RESYNTH_DIR"
fi

# ---- Build -------------------------------------------------------------------
echo "==> Building resynthesizer..."
rm -rf "$BUILD_DIR"
meson setup \
    --prefix="$HOME/.local" \
    -Dgimp-plugin-dir="$PLUGIN_DIR" \
    -Dgimp-source-dir="${HERE}/${GIMP_DIR}" \
    -Dmac-gimp-app="$GIMP_APP" \
    "$BUILD_DIR" "$RESYNTH_DIR"

meson compile -C "$BUILD_DIR"
meson install -C "$BUILD_DIR"

# ---- Remove build deps that were freshly installed ---------------------------
if [[ ${#newly_installed[@]} -gt 0 ]]; then
    echo "==> Removing build deps installed by this script: ${newly_installed[*]}"
    brew uninstall --ignore-dependencies "${newly_installed[@]}" 2>/dev/null || true
    rm -f /usr/local/lib/pkgconfig/gexiv2.pc
fi

echo ""
echo "Done. Restart GIMP — look under Filters > Enhance and Filters > Map."
echo "To uninstall the plugins later: bash $(basename "$0") uninstall"
