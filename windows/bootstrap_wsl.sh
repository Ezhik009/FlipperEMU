#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" != 0 ]]; then
    echo "First-run dependency setup must run as WSL root." >&2
    exit 2
fi
if ! command -v apt-get >/dev/null 2>&1; then
    echo "No Debian/Ubuntu WSL distribution is available. Install one with: wsl --install -d Debian" >&2
    exit 2
fi

packages=(
    build-essential ninja-build pkg-config python3 python3-venv python3-pip git
    libglib2.0-dev libpixman-1-dev libgtk-3-dev libslirp-dev libfdt-dev
    zlib1g-dev libusb-1.0-0-dev libcapstone-dev libepoxy-dev curl xz-utils
    dosfstools mtools libva-drm2 libpulse0 libasound2
)
missing=()
for package in "${packages[@]}"; do
    status="$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)"
    # Debian 13 renamed the ALSA runtime package while retaining libasound2
    # as a transitional name. Treat the t64 package as satisfying this need.
    if [[ "$package" == libasound2 && "$status" != installed ]]; then
        status="$(dpkg-query -W -f='${db:Status-Status}' libasound2t64 2>/dev/null || true)"
    fi
    [[ "$status" == installed ]] || missing+=("$package")
done
if ((${#missing[@]} == 0)); then
    echo "WSL build and audio dependencies are ready."
    exit 0
fi

echo "Installing missing WSL build, SD-card and audio dependencies..."
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing[@]}"
