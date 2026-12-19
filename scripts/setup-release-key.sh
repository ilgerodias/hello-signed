#!/usr/bin/env bash
# Generate the CI release-signing key (used ONLY by GitHub Actions to sign
# SHA256SUMS). Run once, by a maintainer, from the repository root.
#
#   scripts/setup-release-key.sh "Project Name Releases" releases@example.com
#
# Produces:
#   keys/release-signing-key.asc   public key  (commit this)
#   keys/release-signing-key.fpr   fingerprint (commit this)
#   <backup dir>/release-signing-key.secret.asc  passphrase-protected private
#                                                key (NEVER commit; store offline)
#
# If the GitHub CLI (gh) is installed and authenticated, it can also create the
# "release" environment and upload the secrets/variables for you.
set -euo pipefail

name="${1:?usage: $0 \"Key name\" email [backup-dir]}"
email="${2:?usage: $0 \"Key name\" email [backup-dir]}"
backup_dir="${3:-$HOME/release-key-backup}"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
mkdir -p "$repo_root/keys"

# Keep this key out of your personal keyring. The passphrase is passed on
# file descriptor 3 so it never appears in the process list.
GNUPGHOME="$(mktemp -d)"
export GNUPGHOME
trap 'gpgconf --kill gpg-agent 2>/dev/null || true; rm -rf "$GNUPGHOME"' EXIT

read -rsp "Passphrase for the release signing key: " pass; echo
read -rsp "Repeat passphrase: " pass2; echo
[ "$pass" = "$pass2" ] || { echo "Passphrases do not match" >&2; exit 1; }
[ -n "$pass" ] || { echo "Empty passphrase not allowed" >&2; exit 1; }

gpg --batch --pinentry-mode loopback --passphrase-fd 3 \
    --quick-generate-key "$name <$email>" ed25519 sign 2y 3<<<"$pass"

fpr="$(gpg --list-secret-keys --with-colons | awk -F: '$1 == "fpr" { print $10; exit }')"

gpg --armor --export "$fpr" > "$repo_root/keys/release-signing-key.asc"
echo "$fpr" > "$repo_root/keys/release-signing-key.fpr"

umask 077
mkdir -p "$backup_dir"
secret_file="$backup_dir/release-signing-key.secret.asc"
gpg --batch --pinentry-mode loopback --passphrase-fd 3 \
    --armor --export-secret-keys "$fpr" > "$secret_file" 3<<<"$pass"

echo
echo "Release signing key fingerprint: $fpr"
echo "Public key written to:  keys/release-signing-key.asc (commit it)"
echo "Private key backup:     $secret_file (keep offline, never commit)"
echo

if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
    read -rp "Upload secrets and variables to GitHub with gh now? [y/N] " ans
    if [[ "$ans" =~ ^[Yy]$ ]]; then
        gh api -X PUT "repos/{owner}/{repo}/environments/release" >/dev/null
        gh secret set RELEASE_GPG_PRIVATE_KEY --env release < "$secret_file"
        printf '%s' "$pass" | gh secret set RELEASE_GPG_PASSPHRASE --env release
        gh variable set RELEASE_SIGNING_KEY_FPR --body "$fpr"
        echo "Done. Now add protection rules to the 'release' environment in the repo settings."
        exit 0
    fi
fi

cat <<EOF
Next, in GitHub (Settings -> Environments -> New environment "release"):
  secret   RELEASE_GPG_PRIVATE_KEY  = contents of $secret_file
  secret   RELEASE_GPG_PASSPHRASE   = the passphrase you just entered
Settings -> Secrets and variables -> Actions -> Variables:
  variable RELEASE_SIGNING_KEY_FPR  = $fpr
EOF
