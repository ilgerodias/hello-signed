#!/usr/bin/env bash
# Add a developer's PUBLIC key to the list of keys allowed to sign release tags.
# Run from the repository root by a maintainer, with the developer's public key
# already imported into your keyring (gpg --import dev-pubkey.asc).
#
#   scripts/add-trusted-signer.sh <developer key fingerprint>
#
# Then commit .github/keys/trusted-tag-signers.asc and add the fingerprint to
# the TRUSTED_TAG_SIGNER_FPRS repository variable (comma-separated).
set -euo pipefail

fpr="$(printf '%s' "${1:?usage: $0 <fingerprint>}" | tr -d '[:space:]' | tr '[:lower:]' '[:upper:]')"
if ! [[ "$fpr" =~ ^[0-9A-F]{40}$ ]]; then
    echo "Expected a full 40-hex-digit fingerprint, got: $fpr" >&2
    exit 1
fi

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
keyfile="$repo_root/.github/keys/trusted-tag-signers.asc"
mkdir -p "$(dirname "$keyfile")"

gpg --list-keys "$fpr" >/dev/null
gpg --armor --export "$fpr" >> "$keyfile"

echo "Appended key $fpr to .github/keys/trusted-tag-signers.asc"
gpg --list-keys --keyid-format long "$fpr"
echo
echo "Now add $fpr to the TRUSTED_TAG_SIGNER_FPRS repository variable."
if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
    current="$(gh variable get TRUSTED_TAG_SIGNER_FPRS 2>/dev/null || true)"
    echo "Current value: ${current:-<unset>}"
    echo "e.g.  gh variable set TRUSTED_TAG_SIGNER_FPRS --body \"${current:+$current,}$fpr\""
fi
