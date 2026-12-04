#!/usr/bin/env bash
set -euo pipefail

APP_ROOT="/opt/flipper-zero-emulator"
CACHE_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/FlipperEmu"
DATA_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/FlipperZeroEmu"

export FLIPPEREMU_QEMU_CACHE="${FLIPPEREMU_QEMU_CACHE:-$CACHE_ROOT}"
export FLIPPEREMU_QEMU_BINARY="${FLIPPEREMU_QEMU_BINARY:-$CACHE_ROOT/build/qemu/qemu-system-arm}"
export FLIPPEREMU_PLUGIN_DIR="${FLIPPEREMU_PLUGIN_DIR:-$CACHE_ROOT/build/plugins}"
export FLIPPEREMU_DATA_DIR="${FLIPPEREMU_DATA_DIR:-$DATA_ROOT}"
export FLIPPEREMU_GUI_CONFIG="${FLIPPEREMU_GUI_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/FlipperEmu/gui.ini}"
export PYTHONPATH="$APP_ROOT/linux/pyqt6_compat${PYTHONPATH:+:$PYTHONPATH}"

if ! python3 -c 'from PySide6 import QtWidgets, QtNetwork, QtMultimedia; import PIL, numpy' >/dev/null 2>&1; then
    echo "Missing GUI dependencies. Repair the flipper-zero-emulator package dependencies with: sudo apt --fix-broken install" >&2
    exit 2
fi

if [[ ! -x "$FLIPPEREMU_QEMU_BINARY" ]]; then
    echo "Building FlipperEmu QEMU backend for this Debian machine (first run takes several minutes)..."
    bash "$APP_ROOT/scripts/setup_qemu.sh"
fi

exec python3 "$APP_ROOT/flipperemu" run \
    -f "$APP_ROOT/assets/firmware/momentum-mntm-012.zip" \
    --device default "$@"
