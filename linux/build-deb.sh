#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${VERSION:-0.1.2}"
ARCH="${DEB_ARCH:-amd64}"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/flipper-zero-emulator-deb.XXXXXX")"
OUT="$ROOT/dist/flipper-zero-emulator_${VERSION}_${ARCH}.deb"
trap 'rm -rf "$STAGE"' EXIT

if [[ "$ARCH" != amd64 ]]; then
    echo "QEMU 11 requires a 64-bit host; build this package with DEB_ARCH=amd64." >&2
    exit 2
fi
command -v dpkg-deb >/dev/null || { echo "Install dpkg-deb (dpkg package)." >&2; exit 2; }
APP_STAGE="$STAGE/opt/flipper-zero-emulator"
mkdir -p "$APP_STAGE" "$STAGE/usr/bin" \
    "$STAGE/usr/share/applications" "$STAGE/DEBIAN"
PAYLOAD="$ROOT/dist/FlipperZeroEmu-Debian-payload.tar"
if [[ -f "$PAYLOAD" ]]; then
    tar -C "$APP_STAGE" -xf "$PAYLOAD"
else
    tar -C "$ROOT" \
        --exclude=__pycache__ --exclude='*.pyc' \
        -cf - assets scripts qemu linux flipperemu keystores LICENSE README.md \
        windows/hex_to_bin.py docs/ARCHITECTURE.md docs/PANEL_LINK.md \
        | tar -C "$APP_STAGE" -xf -
fi

# The first run downloads the pinned QEMU source from upstream; keep the Debian
# installer compact instead of embedding the 136 MiB source archive.
rm -f "$APP_STAGE/third_party/qemu-11.1.3.tar.xz" \
      "$APP_STAGE/third_party/qemu-11.1.3.tar.xz.sig"
if [[ -d "$APP_STAGE/third_party" ]] && [[ -z "$(ls -A "$APP_STAGE/third_party")" ]]; then
    rmdir "$APP_STAGE/third_party"
fi

install -m 0755 "$ROOT/linux/run_flipper_zero_emu.sh" "$STAGE/usr/bin/flipper-zero-emu"
install -m 0644 "$ROOT/linux/flipper-zero-emu.desktop" "$STAGE/usr/share/applications/flipper-zero-emu.desktop"
mkdir -p "$STAGE/usr/share/icons/hicolor/256x256/apps"
install -m 0644 "$ROOT/assets/icons/FlipperZeroEmu.png" \
    "$STAGE/usr/share/icons/hicolor/256x256/apps/flipper-zero-emu.png"
sed "s/^Version: .*/Version: $VERSION/; s/^Architecture: .*/Architecture: $ARCH/" \
    "$ROOT/linux/debian-control" > "$STAGE/DEBIAN/control"
chmod 0755 "$APP_STAGE/scripts/setup_qemu.sh"
mkdir -p "$ROOT/dist"
dpkg-deb --root-owner-group --build "$STAGE" "$OUT"
rm -f "$PAYLOAD"
echo "Built: $OUT"
