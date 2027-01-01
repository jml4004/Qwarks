#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/distro.conf"

# Allow env overrides (e.g. DEBIAN_ARCH=arm64 ./iso/build-iso.sh)
ARCH="${DEBIAN_ARCH:-amd64}"
SUITE="${DEBIAN_SUITE:-trixie}"
MIRROR="${DEBIAN_MIRROR:-https://deb.debian.org/debian}"
WORK_DIR="$ROOT_DIR/iso/work"
OUT_DIR="$ROOT_DIR/dist"

if [[ $EUID -ne 0 ]]; then
    echo "Error: build-iso.sh must be run as root (try: sudo ./iso/build-iso.sh)" >&2
    exit 1
fi

HOST_ARCH="$(dpkg --print-architecture)"
if [[ "$HOST_ARCH" != "$ARCH" ]]; then
    if ! command -v qemu-x86_64-static >/dev/null 2>&1 && [[ "$ARCH" == "amd64" ]]; then
        echo "Notice: Host architecture is '$HOST_ARCH', but target ISO is '$ARCH'." >&2
        echo "Options:" >&2
        echo "  1. Install qemu-user-static + binfmt-support for cross-building" >&2
        echo "  2. Test a native $HOST_ARCH ISO locally: sudo DEBIAN_ARCH=$HOST_ARCH ./iso/build-iso.sh" >&2
        echo "  3. Build the amd64 ISO cleanly via GitHub Actions (.github/workflows/build-iso.yml)" >&2
        exit 1
    fi
fi

if ! command -v lb >/dev/null 2>&1; then
    echo "Error: 'live-build' (lb) is not installed. Run: make deps-iso" >&2
    exit 1
fi

# Ensure qwarks-shell, qwarks-apps & qwarks-desktop .deb packages exist for target arch
DEB_DIR="$OUT_DIR/debs"
if ! ls "$DEB_DIR"/qwarks-shell_*_"$ARCH".deb >/dev/null 2>&1 || ! ls "$DEB_DIR"/qwarks-apps_*_"$ARCH".deb >/dev/null 2>&1; then
    echo "==> Building qwarks-shell, qwarks-apps & qwarks-desktop .deb packages for $ARCH..."
    mkdir -p "$DEB_DIR"
    if [[ "$HOST_ARCH" == "$ARCH" ]]; then
        (cd "$ROOT_DIR/shell" && dpkg-buildpackage -us -uc -b)
        (cd "$ROOT_DIR/apps" && dpkg-buildpackage -us -uc -b)
        mv -f "$ROOT_DIR"/qwarks-*.deb "$ROOT_DIR"/qwarks-*.buildinfo "$ROOT_DIR"/qwarks-*.changes "$DEB_DIR"/ 2>/dev/null || true
    else
        echo "Error: Pre-built $ARCH .deb packages not found in $DEB_DIR." >&2
        echo "Build them on an $ARCH host or in CI first, then place them in $DEB_DIR." >&2
        exit 1
    fi
fi

echo "==> Preparing live-build workspace in $WORK_DIR..."
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR" "$OUT_DIR"
cd "$WORK_DIR"

BOOTLOADERS="grub-efi"
if [[ "$ARCH" == "amd64" ]]; then
    BOOTLOADERS="syslinux,grub-efi"
fi

lb config \
    --architecture "$ARCH" \
    --distribution "$SUITE" \
    --archive-areas "main contrib non-free-firmware" \
    --apt-recommends false \
    --mirror-bootstrap "$MIRROR" \
    --mirror-chroot "$MIRROR" \
    --mirror-binary "$MIRROR" \
    --binary-images iso-hybrid \
    --bootloaders "$BOOTLOADERS" \
    --debian-installer none \
    --iso-application "$DISTRO_NAME" \
    --iso-publisher "$DISTRO_NAME Project" \
    --iso-volume "${DISTRO_ID^^}_${DISTRO_VERSION}" \
    --bootappend-live "boot=live components quiet splash username=${LIVE_USERNAME} hostname=${LIVE_HOSTNAME} live-config.nocomponents=sddm"

# Copy custom package lists, chroot overlays, and hooks
cp -r "$ROOT_DIR/iso/config/"* "$WORK_DIR/config/"

# Customize GRUB & Syslinux live boot menus with Qwarks branding and splash art
mkdir -p "$WORK_DIR/config/bootloaders"
for bl in grub-pc isolinux syslinux; do
    if [[ -d "/usr/share/live/build/bootloaders/$bl" ]]; then
        cp -r "/usr/share/live/build/bootloaders/$bl" "$WORK_DIR/config/bootloaders/$bl"
    fi
done
if [[ -f "$ROOT_DIR/iso/branding/boot-splash-hd.png" && -d "$WORK_DIR/config/bootloaders/grub-pc" ]]; then
    cp -f "$ROOT_DIR/iso/branding/boot-splash-hd.png" "$WORK_DIR/config/bootloaders/grub-pc/splash.png"
    find "$WORK_DIR/config/bootloaders/grub-pc" -type f \( -name '*.cfg' -o -name '*.in' \) -exec \
        sed -i "s/Debian GNU\/Linux/${DISTRO_NAME} ${DISTRO_VERSION}/g; s/Debian Live/${DISTRO_NAME} Live/g; s/Debian/${DISTRO_NAME}/g" {} +
fi
for bl in isolinux syslinux; do
    if [[ -f "$ROOT_DIR/iso/branding/boot-splash-640.png" && -d "$WORK_DIR/config/bootloaders/$bl" ]]; then
        cp -f "$ROOT_DIR/iso/branding/boot-splash-640.png" "$WORK_DIR/config/bootloaders/$bl/splash.png"
        find "$WORK_DIR/config/bootloaders/$bl" -type f \( -name '*.cfg' -o -name '*.in' -o -name '*.svg' \) -exec \
            sed -i "s/Debian GNU\/Linux/${DISTRO_NAME} ${DISTRO_VERSION}/g; s/Debian Live/${DISTRO_NAME} Live/g; s/Debian/${DISTRO_NAME}/g" {} +
    fi
done

# Include Calamares Qwarks branding inside the live image
mkdir -p "$WORK_DIR/config/includes.chroot/etc/calamares/branding"
cp -r "$ROOT_DIR/iso/calamares/branding/"* "$WORK_DIR/config/includes.chroot/etc/calamares/branding/"
if [[ -f "$ROOT_DIR/iso/branding/boot-splash-hd.png" ]]; then
    cp -f "$ROOT_DIR/iso/branding/boot-splash-hd.png" "$WORK_DIR/config/includes.chroot/etc/calamares/branding/qwarks/welcome.png"
fi
if [[ -f "$ROOT_DIR/iso/config/includes.chroot/usr/share/plymouth/themes/qwarks/logo.png" ]]; then
    cp -f "$ROOT_DIR/iso/config/includes.chroot/usr/share/plymouth/themes/qwarks/logo.png" "$WORK_DIR/config/includes.chroot/etc/calamares/branding/qwarks/logo.png"
fi

# Adjust kernel metapackage if building for arm64
if [[ "$ARCH" == "arm64" ]]; then
    sed -i 's/linux-image-amd64/linux-image-arm64/g' "$WORK_DIR/config/package-lists/core.list.chroot"
fi

# Inject locally built Qwarks .deb packages (and any extra .deb apps like Horizon Mail) into live-build chroot
mkdir -p "$WORK_DIR/config/packages.chroot"
cp "$DEB_DIR"/qwarks-shell_*_"$ARCH".deb "$WORK_DIR/config/packages.chroot/"
cp "$DEB_DIR"/qwarks-apps_*_"$ARCH".deb "$WORK_DIR/config/packages.chroot/"
cp "$DEB_DIR"/qwarks-desktop_*_all.deb "$WORK_DIR/config/packages.chroot/"
if [[ -d "$DEB_DIR/extra" ]]; then
    cp -f "$DEB_DIR/extra/"*.deb "$WORK_DIR/config/packages.chroot/" 2>/dev/null || true
fi

chmod +x "$WORK_DIR/config/hooks/live/"*.hook.chroot

echo "==> Building Debian $SUITE ($ARCH) Live ISO..."
lb build

ISO_OUT="$OUT_DIR/${DISTRO_ID}-${DISTRO_VERSION}-${DISTRO_CODENAME}-${ARCH}.iso"
mv -f "$WORK_DIR"/live-image-*.hybrid.iso "$ISO_OUT"

echo "==> Build complete!"
ls -lh "$ISO_OUT"
