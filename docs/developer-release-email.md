**To:** developers@ORG
**Subject:** How to publish a signed release of `hello`

Hi all,

Our GitHub repository, `ilgerodias/hello-signed` (https://github.com/ilgerodias/hello-signed), now publishes releases automatically. Each release is signed. A release is built only when someone pushes a **GPG-signed version tag**, and the signer must be on our list of trusted developers. Below are the steps.

---

### One-time setup (each developer)

1. **Create a signing key.** Skip this if you already have one.
   ```bash
   gpg --quick-generate-key "Your Name <you@ORG>" ed25519 sign 2y
   gpg --list-secret-keys --keyid-format long      # note the 40-character fingerprint
   ```
   Use a strong passphrase. Your private key stays on your machine. Never email it or commit it.

2. **Send your public key to the maintainer** so it can be added to the trusted signer list:
   ```bash
   gpg --armor --export <YOUR_FINGERPRINT> > yourname.asc
   ```
   Send `yourname.asc` and read your fingerprint out over a separate channel (in person or by phone). That way the maintainer can confirm the key really belongs to you.

3. **Tell Git to use the key:**
   ```bash
   git config --global user.signingkey <YOUR_FINGERPRINT>
   git config --global tag.gpgSign true
   ```

### Creating a release

1. Make sure `main` is up to date and contains everything for this release:
   ```bash
   git switch main && git pull --ff-only
   ```
2. Create a **signed, annotated** tag. Use semantic versioning: `vMAJOR.MINOR.PATCH`.
   ```bash
   git tag -s v1.2.0 -m "Release v1.2.0"
   ```
3. Check the signature locally:
   ```bash
   git tag -v v1.2.0          # must say: Good signature from "Your Name ..."
   ```
4. Push **only that tag**:
   ```bash
   git push origin v1.2.0
   ```
5. Watch the run under **Actions → Signed release**. The workflow:
   - checks the tag's signature against the trusted developer keys, and stops if it is unsigned or signed by an unknown key
   - builds `hello` (Linux) and `hello.exe` (Windows) from the tagged commit
   - writes `SHA256SUMS` and signs it with the project release key, producing `SHA256SUMS.asc`
   - publishes a GitHub Release with all four files

   A maintainer may need to approve the `release` environment before the signing step runs.

### Rules

- **Do not** use lightweight tags (`git tag v1.2.0` without `-s`). The workflow rejects them.
- **Do not** delete and re-push a tag that has been released. If something is wrong, release the next patch version.
- **Never** commit private keys or passphrases. The release signing key exists only as an encrypted GitHub secret.
- If your key is lost or compromised, tell a maintainer right away so it can be removed from the trusted list.

### Telling users how to verify a download

Every release's notes include these steps. The release key fingerprint is `980208D173DE1E054342809D5C62D2C325B608E4`.
```bash
gpg --import release-signing-key.asc          # from keys/ in the repo
gpg --verify SHA256SUMS.asc SHA256SUMS        # "Good signature" from the fingerprint above
sha256sum -c --ignore-missing SHA256SUMS      # "hello: OK"
```

Thanks,
Ian Gerodias
