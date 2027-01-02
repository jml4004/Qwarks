#!/usr/bin/env bash
set -euo pipefail

# Bumps the Qwarks version across distro.conf, shell/debian/changelog, and apps/debian/changelog
# so `apt upgrade` automatically picks up your new build.
#
# Usage: ./repo/bump-version.sh 0.1.1 "Short summary of changes"

if [[ $# -lt 2 ]]; then
    echo "Usage: $0 <new-version> \"<changelog message>\"" >&2
    exit 1
fi

NEW_VER="$1"
MSG="$2"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATE_RFC="$(date -R)"

OLD_VER="$(grep '^DISTRO_VERSION=' "$ROOT_DIR/distro.conf" | cut -d'"' -f2)"
sed -i "s/^DISTRO_VERSION=.*/DISTRO_VERSION=\"$NEW_VER\"/" "$ROOT_DIR/distro.conf"

# Sync user-visible version strings across OS hooks, SDDM, Shell, Calamares & Apps
for f in \
    "$ROOT_DIR/iso/config/hooks/live/0100-qwarks-branding.hook.chroot" \
    "$ROOT_DIR/iso/config/includes.chroot/usr/share/applications/install-qwarks.desktop" \
    "$ROOT_DIR/iso/calamares/branding/qwarks/branding.desc" \
    "$ROOT_DIR/iso/calamares/branding/qwarks/show.qml" \
    "$ROOT_DIR/shell/qml/ControlCenter.qml" \
    "$ROOT_DIR/shell/sddm-theme/theme.conf" \
    "$ROOT_DIR/shell/sddm-theme/Main.qml" \
    "$ROOT_DIR/shell/sddm-theme/metadata.desktop" \
    "$ROOT_DIR/shell/src/main.cpp" \
    "$ROOT_DIR/apps/settings/src/SettingsBackend.cpp" \
    "$ROOT_DIR/apps/welcome/src/WelcomeBackend.h"
do
    if [[ -f "$f" && -n "$OLD_VER" ]]; then
        sed -i "s/${OLD_VER}/${NEW_VER}/g" "$f"
    fi
done

prepend_changelog() {
    local pkg="$1"
    local file="$2"
    local tmp
    tmp="$(mktemp)"
    cat <<EOF > "$tmp"
$pkg ($NEW_VER) charm; urgency=medium

  * $MSG

 -- Qwarks Maintainers <maintainers@qwarks.local>  $DATE_RFC

EOF
    cat "$file" >> "$tmp"
    mv "$tmp" "$file"
}

prepend_changelog "qwarks-shell" "$ROOT_DIR/shell/debian/changelog"
prepend_changelog "qwarks-apps" "$ROOT_DIR/apps/debian/changelog"

echo "==> Bumped Qwarks version to $NEW_VER"
echo "Next:"
echo "  1. Build updated .deb packages: sudo ./iso/build-debs-chroot.sh"
echo "  2. Publish to your APT repo:    PUSH_REMOTE=https://github.com/jml4004/qwarks-repo.git ./repo/publish-repo.sh"
echo "  3. On any Qwarks PC:            sudo apt update && sudo apt upgrade"
