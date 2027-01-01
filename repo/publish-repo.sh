#!/usr/bin/env bash
set -euo pipefail

# Publishes all Qwarks .deb packages from dist/debs/ (plus dist/debs/extra/)
# into a signed Debian APT repository suitable for GitHub Pages:
#   https://jml4004.github.io/qwarks-repo
#
# Usage:
#   ./repo/publish-repo.sh [repo-output-dir]
#   PUSH_REMOTE=https://github.com/jml4004/qwarks-repo.git ./repo/publish-repo.sh

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/distro.conf"

KEY_EMAIL="${QWARKS_GPG_EMAIL:-packages@qwarks.local}"
SUITE="${DISTRO_CODENAME:-charm}"
COMPONENT="main"
ARCH="${DEBIAN_ARCH:-amd64}"
DEB_DIR="$ROOT_DIR/dist/debs"
OUT_DIR="${1:-$ROOT_DIR/dist/apt-repo}"

for tool in gpg dpkg-scanpackages apt-ftparchive gzip; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Error: '$tool' not found. Run: sudo apt-get install -y gnupg dpkg-dev apt-utils" >&2
        exit 1
    fi
done

if ! gpg --list-secret-keys "$KEY_EMAIL" >/dev/null 2>&1; then
    echo "Error: GPG signing key for $KEY_EMAIL not found. Run ./repo/init-gpg-key.sh first." >&2
    exit 1
fi

mkdir -p "$OUT_DIR/pool/$COMPONENT" "$OUT_DIR/dists/$SUITE/$COMPONENT/binary-$ARCH"

# Copy non-dbgsym .deb packages into pool/main/ (keep prior versions or replace same filename)
FOUND=0
for dir in "$DEB_DIR" "$DEB_DIR/extra"; do
    [[ -d "$dir" ]] || continue
    for deb in "$dir"/*.deb; do
        [[ -e "$deb" ]] || continue
        base="$(basename "$deb")"
        [[ "$base" == *-dbgsym_* ]] && continue
        cp -f "$deb" "$OUT_DIR/pool/$COMPONENT/$base"
        echo "  + $base"
        FOUND=1
    done
done

if [[ "$FOUND" -eq 0 ]]; then
    echo "Error: No .deb packages found in $DEB_DIR" >&2
    exit 1
fi

# Export public key into repo root
gpg --export "$KEY_EMAIL" > "$OUT_DIR/qwarks-archive-keyring.gpg"
gpg --armor --export "$KEY_EMAIL" > "$OUT_DIR/qwarks-archive-keyring.asc"

echo "==> Generating Packages index for $SUITE/$COMPONENT ($ARCH)..."
(
    cd "$OUT_DIR"
    dpkg-scanpackages --multiversion "pool/$COMPONENT" > "dists/$SUITE/$COMPONENT/binary-$ARCH/Packages"
    gzip -9c "dists/$SUITE/$COMPONENT/binary-$ARCH/Packages" > "dists/$SUITE/$COMPONENT/binary-$ARCH/Packages.gz"

    apt-ftparchive \
        -o "APT::FTPArchive::Release::Origin=Qwarks" \
        -o "APT::FTPArchive::Release::Label=Qwarks OS Repository" \
        -o "APT::FTPArchive::Release::Suite=$SUITE" \
        -o "APT::FTPArchive::Release::Codename=$SUITE" \
        -o "APT::FTPArchive::Release::Architectures=$ARCH all" \
        -o "APT::FTPArchive::Release::Components=$COMPONENT" \
        -o "APT::FTPArchive::Release::Description=Official Qwarks OS desktop shell and native applications" \
        release "dists/$SUITE" > "dists/$SUITE/Release"

    rm -f "dists/$SUITE/Release.gpg" "dists/$SUITE/InRelease"
    gpg --batch --yes --default-key "$KEY_EMAIL" -abs -o "dists/$SUITE/Release.gpg" "dists/$SUITE/Release"
    gpg --batch --yes --default-key "$KEY_EMAIL" --clearsign -o "dists/$SUITE/InRelease" "dists/$SUITE/Release"
)

# Prevent GitHub Pages Jekyll from ignoring files
touch "$OUT_DIR/.nojekyll"

cat <<'EOF' > "$OUT_DIR/index.html"
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>Qwarks OS APT Repository</title>
  <style>
    body { font-family: Inter, system-ui, sans-serif; background: #0e1628; color: #eef4ff; max-width: 720px; margin: 48px auto; padding: 0 20px; line-height: 1.6; }
    code, pre { background: #19243d; padding: 2px 6px; border-radius: 6px; }
    pre { padding: 14px; overflow-x: auto; }
    a { color: #38a8ff; }
  </style>
</head>
<body>
  <h1>Qwarks OS Official APT Repository</h1>
  <p>This repository delivers updates for <code>qwarks-shell</code>, <code>qwarks-apps</code>, <code>qwarks-desktop</code>, and bundled apps.</p>
  <pre>sudo curl -fsSL https://jml4004.github.io/qwarks-repo/qwarks-archive-keyring.gpg -o /usr/share/keyrings/qwarks-archive-keyring.gpg
sudo apt update && sudo apt upgrade</pre>
</body>
</html>
EOF

echo "==> Signed APT repository ready in $OUT_DIR"

if [[ -n "${PUSH_REMOTE:-}" ]]; then
    echo "==> Pushing signed APT repository to $PUSH_REMOTE (branch: main)..."
    (
        cd "$OUT_DIR"
        if [[ ! -d .git ]]; then
            git init -b main
            git remote add origin "$PUSH_REMOTE"
        fi
        git add -A
        git commit -m "Publish Qwarks APT repo ($DISTRO_VERSION)" || true
        git push -u --force origin main
    )
    echo "==> Published! Enable GitHub Pages (Source: main / root) on your qwarks-repo repository."
fi
