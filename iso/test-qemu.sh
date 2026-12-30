#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/distro.conf"

ARCH="${DEBIAN_ARCH:-amd64}"
ISO_FILE="${1:-$ROOT_DIR/dist/${DISTRO_ID}-${DISTRO_VERSION}-${DEBIAN_SUITE}-${ARCH}.iso}"

if [[ ! -f "$ISO_FILE" ]]; then
    echo "ISO not found: $ISO_FILE" >&2
    echo "Build it first with: make build-iso" >&2
    exit 1
fi

QEMU_BIN="qemu-system-x86_64"
OVMF_CODE="/usr/share/OVMF/OVMF_CODE_4M.fd"
[[ -f "$OVMF_CODE" ]] || OVMF_CODE="/usr/share/OVMF/OVMF_CODE.fd"

if ! command -v "$QEMU_BIN" >/dev/null 2>&1; then
    echo "Error: $QEMU_BIN is not installed. Run: make deps-iso" >&2
    exit 1
fi

ACCEL_ARGS=()
if [[ -r /dev/kvm && -w /dev/kvm && "$(uname -m)" == "x86_64" ]]; then
    ACCEL_ARGS=(-enable-kvm -cpu host)
else
    ACCEL_ARGS=(-cpu qemu64)
fi

FIRMWARE_ARGS=()
if [[ -f "$OVMF_CODE" ]]; then
    FIRMWARE_ARGS=(-bios "$OVMF_CODE")
fi

echo "==> Booting $ISO_FILE in QEMU..."
exec "$QEMU_BIN" \
    "${ACCEL_ARGS[@]}" \
    "${FIRMWARE_ARGS[@]}" \
    -m 4096 \
    -smp 4 \
    -vga virtio \
    -display sdl,gl=on \
    -device virtio-net-pci,netdev=net0 \
    -netdev user,id=net0 \
    -cdrom "$ISO_FILE" \
    -boot d
