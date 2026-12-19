# hello: signed software releases

CPSC 352 Final Project, Practical Skills #2: Signed Software Releases.

A tiny C++ program, plus a GitHub Actions workflow that publishes a release only when a trusted developer pushes a GPG-signed version tag. Each release includes a checksum file and a detached signature over it, so anyone can check that a download is authentic and unmodified.

## Team

| Name     | Contributions                  |
| -------- | ------------------------------ |
| Ian Gerodias | All components (sole author)   |

## Repository layout

```
hello.cpp                              the program
.github/workflows/release.yml          verify tag -> build -> sign -> publish
.github/keys/trusted-tag-signers.asc   PUBLIC keys of developers allowed to tag releases
keys/release-signing-key.asc           PUBLIC key users verify releases with
keys/release-signing-key.fpr           its fingerprint
scripts/setup-release-key.sh           maintainer: generate the CI release key
scripts/add-trusted-signer.sh          maintainer: trust a developer's tag key
scripts/verify-release.sh              user: verify a downloaded release
docs/developer-release-email.md        instructions emailed to developers
```

## How it works

```
developer                       GitHub Actions                                   user
---------                       --------------                                   ----
git tag -s v1.0.0  --push-->  [verify-tag]  signature valid?                     download hello,
                                            signer fpr in TRUSTED_TAG_SIGNER_FPRS?   SHA256SUMS,
                                   |                                             SHA256SUMS.asc
                              [build]       checkout tagged commit, build
                                            hello + hello.exe (no secrets)       gpg --verify  (authentic?)
                                   |                                             sha256sum -c  (unmodified?)
                              [release]     sha256sum > SHA256SUMS
                              env: release  gpg --armor --detach-sign  (secret key)
                                            verify against keys/*.asc
                                            gh release create
```

There are two separate trust anchors:

| Key | Who holds the private half | Public half lives in | Purpose |
| --- | --- | --- | --- |
| Developer tag keys | Each developer's laptop | `.github/keys/trusted-tag-signers.asc`, fingerprints pinned in repo variable `TRUSTED_TAG_SIGNER_FPRS` | Prove a release was requested by a trusted developer |
| Release signing key | GitHub encrypted secret in the `release` environment, plus an offline backup | `keys/release-signing-key.asc` | Prove release files came from our pipeline |

The pinned fingerprint variable matters. The key file is read from the tagged commit, so someone who can push could swap their own key into it. Only repository admins can change the variable.

## One-time setup (maintainer)

1. **Create the GitHub repo** and push this directory to it:
   ```bash
   git init -b main && git add . && git commit -m "Initial commit"
   git remote add origin git@github.com:OWNER/REPO.git && git push -u origin main
   ```
2. **Generate the release signing key.** This writes the public key into `keys/` and a passphrase-protected private-key backup outside the repo:
   ```bash
   scripts/setup-release-key.sh "hello release signing" releases@example.com
   ```
3. **Configure GitHub.** The script can do this for you with `gh`; otherwise use the web UI:
   - *Settings → Environments → New environment* `release`
     - secret `RELEASE_GPG_PRIVATE_KEY`: the armored private key from the backup file
     - secret `RELEASE_GPG_PASSPHRASE`: its passphrase
     - *Deployment branches and tags*: allow only tags matching `v*`. Optionally add required reviewers.
   - *Settings → Secrets and variables → Actions → Variables*
     - `RELEASE_SIGNING_KEY_FPR`: the release key fingerprint
     - `TRUSTED_TAG_SIGNER_FPRS`: comma-separated fingerprints of developers' tag-signing keys
   - *Settings → Rules → Rulesets*: add a tag ruleset for `v*` that blocks deletion and non-fast-forward updates. Optionally restrict who can create these tags.
4. **Trust each developer's key.** Import their public key first, after checking the fingerprint with them in person or by phone:
   ```bash
   gpg --import alice.asc
   scripts/add-trusted-signer.sh <ALICE_FINGERPRINT>
   ```
5. Commit `keys/` and `.github/keys/`, then push.
6. Send the developer instructions in [docs/developer-release-email.md](docs/developer-release-email.md).

## Creating a release (developer)

```bash
git tag -s v1.0.0 -m "Release v1.0.0"
git tag -v v1.0.0
git push origin v1.0.0
```

The full instructions are in [docs/developer-release-email.md](docs/developer-release-email.md).

## Verifying a release (user)

Download `hello` (or `hello.exe`), `SHA256SUMS` and `SHA256SUMS.asc` from the Releases page, then run:

```bash
gpg --import keys/release-signing-key.asc
gpg --fingerprint "$(cat keys/release-signing-key.fpr)"   # compare with the published fingerprint
gpg --verify SHA256SUMS.asc SHA256SUMS                    # expect: Good signature
sha256sum -c --ignore-missing SHA256SUMS                  # expect: hello: OK
```

Or use the script, which does the same thing in a throwaway keyring and also checks the signer's fingerprint:

```bash
scripts/verify-release.sh ~/Downloads/hello-v1.0.0
```

**Tamper test:** run `echo x >> hello`, then `sha256sum -c` reports `hello: FAILED`. If you edit `SHA256SUMS` to match the changed file, `gpg --verify` reports `BAD signature` instead.

## Building locally

```bash
g++ -std=c++17 -O2 -o hello hello.cpp && ./hello
```
