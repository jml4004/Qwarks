#!/usr/bin/env bash
set -euo pipefail

# Builds qwarks-shell, qwarks-apps, and qwarks-desktop .deb packages inside a
# clean Debian chroot matching DEBIAN_SUITE in distro.conf (default: trixie),
# so the packages always have exact target ABI compatibility regardless of host OS.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/distro.conf"

ARCH="${DEBIAN_ARCH:-amd64}"
SUITE="${DEBIAN_SUITE:-trixie}"
MIRROR="${DEBIAN_MIRROR:-https://deb.debian.org/debian}"
CHROOT_DIR="$ROOT_DIR/iso/build-chroot-${SUITE}-${ARCH}"
DEB_DIR="$ROOT_DIR/dist/debs"
SHELL_ONLY=0
if [[ "${1:-}" == "--shell-only" ]]; then
    SHELL_ONLY=1
fi

if [[ $EUID -ne 0 ]]; then
    echo "Error: run as root (sudo ./iso/build-debs-chroot.sh)" >&2
    exit 1
fi

cleanup() {
    set +e
    umount -lf "$CHROOT_DIR/work" 2>/dev/null || true
    umount -lf "$CHROOT_DIR/dev/pts" 2>/dev/null || true
    umount -lf "$CHROOT_DIR/dev" 2>/dev/null || true
    umount -lf "$CHROOT_DIR/sys" 2>/dev/null || true
    umount -lf "$CHROOT_DIR/proc" 2>/dev/null || true
}
trap cleanup EXIT

if [[ ! -f "$CHROOT_DIR/etc/debian_version" ]]; then
    echo "==> Bootstrapping clean Debian $SUITE ($ARCH) build chroot..."
    mkdir -p "$CHROOT_DIR"
    debootstrap --arch="$ARCH" --include=ca-certificates "$SUITE" "$CHROOT_DIR" "$MIRROR"
fi

cp -f /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf"
mkdir -p "$CHROOT_DIR/work" "$DEB_DIR"

mount --bind /proc "$CHROOT_DIR/proc"
mount --bind /sys "$CHROOT_DIR/sys"
mount --bind /dev "$CHROOT_DIR/dev"
mount --bind /dev/pts "$CHROOT_DIR/dev/pts"
mount --bind "$ROOT_DIR" "$CHROOT_DIR/work"

echo "==> Building Qwarks .deb packages inside Debian $SUITE chroot..."
chroot "$CHROOT_DIR" /usr/bin/env \
    PATH="/usr/sbin:/usr/bin:/sbin:/bin" \
    DEBIAN_FRONTEND=noninteractive \
    DEB_BUILD_OPTIONS=nocheck \
    SHELL_ONLY="$SHELL_ONLY" \
    DISTRO_VERSION="$DISTRO_VERSION" \
    ARCH="$ARCH" \
    bash -euo pipefail -c '
        apt-get update
        apt-get install -y --no-install-recommends \
            build-essential cmake ninja-build meson git pkgconf debhelper devscripts fakeroot \
            qt6-base-dev qt6-declarative-dev qt6-wayland-dev qt6-svg-dev \
            qt6-multimedia-dev liblayershellqtinterface-dev \
            wayfire-dev libglm-dev wayland-protocols libegl-dev libgles-dev

        cd /work
        chmod +x shell/debian/rules apps/debian/rules
        rm -f /work/qwarks-*.deb /work/qwarks-*.buildinfo /work/qwarks-*.changes
        (cd shell && dpkg-buildpackage -us -uc -b)
        if [[ "$SHELL_ONLY" != "1" ]]; then
            (cd apps && JOBS=$(nproc) dpkg-buildpackage -us -uc -b)
        fi
        mkdir -p /work/dist/debs /work/dist/debs/extra
        rm -f /work/dist/debs/qwarks-shell_*.deb /work/dist/debs/qwarks-desktop_*.deb /work/dist/debs/qwarks-shell-dbgsym_*.deb
        if [[ "$SHELL_ONLY" != "1" ]]; then
            rm -f /work/dist/debs/qwarks-apps_*.deb /work/dist/debs/qwarks-apps-dbgsym_*.deb
        fi
        mv -f /work/qwarks-*.deb /work/qwarks-*.buildinfo /work/qwarks-*.changes /work/dist/debs/

        # Build Wayfire 0.9 pixdecor plugin (rounded corners + shadows for all windows) into a .deb
        PIXDECOR_DEB="/work/dist/debs/extra/qwarks-pixdecor_${DISTRO_VERSION}_${ARCH}.deb"
        if [[ ! -f "$PIXDECOR_DEB" ]]; then
            echo "==> Building qwarks-pixdecor (Wayfire 0.9 rounded corners plugin)..."
            (
                set -e
                TMP_PD="/tmp/pixdecor-build"
                rm -rf "$TMP_PD"
                mkdir -p "$TMP_PD/src" "$TMP_PD/pkg/DEBIAN"
                git clone https://github.com/soreau/pixdecor.git "$TMP_PD/src"
                cd "$TMP_PD/src"
                # Pin to the proven Wayfire 0.9.0-compatible commit (fallback to HEAD if unavailable)
                git checkout -q d172e84 2>/dev/null || true
                meson setup build --prefix=/usr --buildtype=release
                ninja -C build
                DESTDIR="$TMP_PD/pkg" ninja -C build install
                cat > "$TMP_PD/pkg/DEBIAN/control" <<EOF
Package: qwarks-pixdecor
Version: ${DISTRO_VERSION}
Architecture: ${ARCH}
Maintainer: Qwarks OS <dev@qwarks.local>
Depends: wayfire (>= 0.9.0), libcairo2, libpango-1.0-0, libpangocairo-1.0-0
Section: x11
Priority: optional
Description: Wayfire rounded corners and drop shadow window decorator for Qwarks OS
 Compiled against Debian Trixie Wayfire 0.9.0 to provide anti-aliased rounded
 window corners and soft drop shadows across all desktop applications.
EOF
                rm -f /work/dist/debs/extra/qwarks-pixdecor_*_"${ARCH}".deb
                dpkg-deb --build "$TMP_PD/pkg" "$PIXDECOR_DEB"
                rm -rf "$TMP_PD"
            ) || echo "Warning: Could not build qwarks-pixdecor; Wayfire will fall back to default decoration." >&2
        fi

        ls -lh /work/dist/debs/ /work/dist/debs/extra/
    '

echo "==> Debian $SUITE .deb packages ready in $DEB_DIR"
