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

sed -i "s/^DISTRO_VERSION=.*/DISTRO_VERSION=\"$NEW_VER\"/" "$ROOT_DIR/distro.conf"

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
