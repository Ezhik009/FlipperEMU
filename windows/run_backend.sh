#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."

export FLIPPEREMU_DATA_DIR="${FLIPPEREMU_DATA_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/FlipperEmu}"

if [[ ! -x build/qemu/qemu-system-arm ]]; then
    echo "Building FlipperEmu QEMU backend (first run may take several minutes)..."
    bash scripts/setup_qemu.sh
fi

VENV="${FLIPPEREMU_VENV:-${XDG_CACHE_HOME:-$HOME/.cache}/FlipperEmu/venv}"
if [[ ! -x "$VENV/bin/python" ]]; then
    python3 -m venv "$VENV" || {
        echo "Could not create Python venv. Install python3-venv in your WSL distribution."
        exit 2
    }
fi
source "$VENV/bin/activate"
if ! python -c 'import PySide6' >/dev/null 2>&1; then
    echo "Installing the Qt 6 front panel dependencies into the WSL cache..."
    python -m pip install PySide6 Pillow numpy
fi

if [[ "${1:-}" == "flash" && "${2:-}" == *.hex ]]; then
    temp_bin="$(mktemp --suffix=.bin)"
    trap 'rm -f "$temp_bin"' EXIT
    python windows/hex_to_bin.py "$2" "$temp_bin"
    shift 2
    set -- flash "$temp_bin" "$@"
fi

python3 flipperemu "$@"
