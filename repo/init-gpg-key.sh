#!/usr/bin/env bash
set -euo pipefail

# One-time setup: generates the Qwarks APT GPG signing keypair.
# - Public keyring is committed into the ISO & repo (safe to share publicly).
# - Private key stays ONLY in your local GPG keyring (never committed to Git).

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KEY_NAME="Qwarks Archive Signing Key"
KEY_EMAIL="packages@qwarks.local"
KEYRING_ISO="$ROOT_DIR/iso/config/includes.chroot/usr/share/keyrings/qwarks-archive-keyring.gpg"
KEYRING_PUB="$ROOT_DIR/repo/qwarks-archive-keyring.gpg"

if ! command -v gpg >/dev/null 2>&1; then
    echo "Error: 'gpg' is not installed. Run: sudo apt-get install -y gnupg" >&2
    exit 1
fi

if gpg --list-secret-keys "$KEY_EMAIL" >/dev/null 2>&1; then
    echo "==> Existing GPG signing key found for $KEY_EMAIL"
else
    echo "==> Generating 4096-bit RSA GPG signing key for $KEY_NAME <$KEY_EMAIL>..."
    gpg --batch --passphrase '' --quick-generate-key "$KEY_NAME <$KEY_EMAIL>" rsa4096 sign 0
fi

mkdir -p "$(dirname "$KEYRING_ISO")" "$(dirname "$KEYRING_PUB")"
gpg --export "$KEY_EMAIL" > "$KEYRING_ISO"
cp -f "$KEYRING_ISO" "$KEYRING_PUB"

FPR="$(gpg --with-colons --fingerprint "$KEY_EMAIL" | awk -F: '/^fpr:/ {print $10; exit}')"
echo "==> Exported public keyring:"
echo "    $KEYRING_ISO"
echo "    $KEYRING_PUB"
echo "==> Key fingerprint: $FPR"
echo ""
echo "IMPORTANT: Back up your private key safely if you want to sign from another PC:"
echo "    gpg --export-secret-keys --armor $KEY_EMAIL > ~/qwarks-private-signing-key.asc"
