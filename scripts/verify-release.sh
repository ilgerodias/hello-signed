#!/usr/bin/env bash
# Verify a downloaded release, the way an end user would.
#
#   scripts/verify-release.sh <download-dir> [public-key.asc] [expected-fingerprint]
#
# <download-dir> must contain SHA256SUMS, SHA256SUMS.asc and the file(s) you
# downloaded. Defaults: keys/release-signing-key.asc and keys/release-signing-key.fpr.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/.." && pwd)"

dir="${1:?usage: $0 <download-dir> [public-key.asc] [expected-fingerprint]}"
pubkey="${2:-$repo_root/keys/release-signing-key.asc}"
expected="${3:-$(cat "$repo_root/keys/release-signing-key.fpr")}"
expected="$(printf '%s' "$expected" | tr -d '[:space:]' | tr '[:lower:]' '[:upper:]')"

# Throwaway keyring holding only the release public key.
GNUPGHOME="$(mktemp -d)"
export GNUPGHOME
trap 'gpgconf --kill gpg-agent 2>/dev/null || true; rm -rf "$GNUPGHOME"' EXIT
gpg --batch --quiet --import "$pubkey"

echo "== 1. Checking the signature on SHA256SUMS"
if ! status="$(gpg --batch --status-fd 1 --verify "$dir/SHA256SUMS.asc" "$dir/SHA256SUMS")"; then
    echo "FAIL: SHA256SUMS.asc is not a valid signature over SHA256SUMS" >&2
    exit 1
fi
signer="$(printf '%s\n' "$status" | awk '$2 == "VALIDSIG" { print $12; exit }')"
if [ "$signer" != "$expected" ]; then
    echo "FAIL: signed by $signer, expected $expected" >&2
    exit 1
fi
echo "OK: good signature from release key $signer"

echo "== 2. Checking downloaded files against SHA256SUMS"
if ! (cd "$dir" && sha256sum -c --ignore-missing --strict SHA256SUMS); then
    echo "FAIL: a downloaded file does not match the signed checksum" >&2
    exit 1
fi
echo "OK: release is authentic and unmodified"
