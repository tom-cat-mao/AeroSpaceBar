# Fork Maintenance & Release Guide

This document defines the canonical fork setup, upstream sync workflow, signing/notarization modes, Sparkle update feed, Homebrew tap prerequisites, release procedure, and rollback steps for `tom-cat-mao/AeroSpaceBar`.

## 1. Canonical Fork & Identity

- **Origin (canonical fork)**: `https://github.com/tom-cat-mao/AeroSpaceBar` (default branch: `develop`)
- **Upstream**: `https://github.com/rdrkr/AeroSpaceBar`
- **Preserved App Identity**:
  - Release Bundle ID: `com.rdrkr.AeroSpaceBar`
  - CI Bundle ID: `com.rdrkr.AeroSpaceBar.CI`
  - Sparkle Keychain/XPC groups in `AeroSpaceBar/AeroSpaceBar.entitlements`: `com.rdrkr.AeroSpaceBar-spks`, `com.rdrkr.AeroSpaceBar-spki`

The bundle identifier and entitlements are intentionally preserved so existing macOS TCC permissions (Accessibility, Screen Recording), `UserDefaults` preferences, and application support directories remain compatible.

## 2. Upstream Sync

To sync changes from upstream without overwriting fork distribution configuration:

```bash
git fetch upstream
git checkout develop
git merge upstream/develop
```

When resolving merge conflicts, keep the fork's values in:
- `AeroSpaceBar/Info.plist` (`SUFeedURL`, `SUPublicEDKey`)
- `appcast.xml` (fork release channel)
- `.github/workflows/release.yaml`
- `Scripts/` (`release.sh`, `preflight-check.sh`, `prepare-release.sh`, `codesign-app.sh`, `update-appcast.sh`, `generate-appcast.sh`, `verify-appcast.sh`, `changelog-to-html.sh`)
- `README.md`, `CHANGELOG.md`, `Docs/fork.md`

## 3. Sparkle Keys & Update Feed

- **Feed URL (`SUFeedURL`)**: `https://raw.githubusercontent.com/tom-cat-mao/AeroSpaceBar/develop/appcast.xml`
- **Initial `appcast.xml` state**: Because this fork has no published releases yet, `appcast.xml` is initialized as a valid empty `<channel>` so Sparkle never points to non-existent fork assets or upstream releases.
- **Public Key (`SUPublicEDKey`)**: A dedicated key pair has been generated with Sparkle's `generate_keys` tool. The public key is stored in `AeroSpaceBar/Info.plist`; never fabricate keys or signatures.
- **Private Key Storage**:
  - **Local**: macOS Keychain item labeled `Private key for signing Sparkle updates` (or service `sparkle-private-key`), or `SPARKLE_PRIVATE_KEY` env var.
  - **GitHub Actions**: `SPARKLE_PRIVATE_KEY` repository secret is already configured in `tom-cat-mao/AeroSpaceBar`.

## 4. Code Signing & Notarization Modes

This fork is maintained for **self-use distribution via Nix + Homebrew**, so CI releases default to ad-hoc signing without Apple notarization and require **no Apple Developer account**. `Scripts/codesign-app.sh` and `Scripts/preflight-check.sh` still strictly require a `Developer ID Application` certificate when local non-ad-hoc signing is requested (no `Apple Development` fallback).

1. **CI Release (`.github/workflows/release.yaml`) — default, self-use ad-hoc**:
   - Restricted to `refs/heads/develop`.
   - Always passes `--ad-hoc` explicitly to `Scripts/release.sh`: the app is ad-hoc signed (`-`) and **not notarized**.
   - **No Developer ID or notarization secrets are required**: `CERTIFICATES_P12`, `CERTIFICATES_PASSWORD`, `NOTARIZATION_APPLE_ID`, `NOTARIZATION_PASSWORD`, and `NOTARIZATION_TEAM_ID` are not used, and CI does not import certificates.
   - Requires only `SPARKLE_PRIVATE_KEY` (unless `skip_appcast: true`) and `PUBLIC_REPO_TOKEN` (unless `skip_cask: true`) as explicit `workflow_dispatch` inputs/secrets (both skip inputs default to `false`).
2. **Local Developer ID without Notarization** (`./Scripts/release.sh --skip-notarize`, optional):
   - Requires a `Developer ID Application` certificate in Keychain.
3. **Local Ad-hoc / Self-Built Release** (`./Scripts/release.sh --ad-hoc`):
   - Signs the app bundle and embedded Sparkle frameworks/XPC services with `-` (ad-hoc identity) and skips notarization.
   - Matches the CI release behavior and needs no Apple Developer account.
4. **Gatekeeper & quarantine**:
   - Ad-hoc / unnotarized builds do not pass macOS Gatekeeper automatically. The Homebrew cask `postflight` removes `com.apple.quarantine` from the installed app so Homebrew installs work out of the box.
   - Manual installs may require right-click → Open, approval in System Settings → Privacy & Security, or `xattr -dr com.apple.quarantine "/Applications/AeroSpaceBar.app"`.

## 5. Homebrew Tap Bootstrap (`tom-cat-mao/homebrew-tap`)

> [!IMPORTANT]
> `tom-cat-mao/homebrew-tap` is already created on GitHub (`main`) as an empty repository containing only a README, and `PUBLIC_REPO_TOKEN` is configured in `tom-cat-mao/AeroSpaceBar`. On the first release, `Scripts/update-cask.sh` creates `Casks/aerospacebar.rb` automatically and writes the real version and SHA-256, so no cask needs to be committed beforehand.

On release:
1. `Scripts/update-cask.sh` bootstraps `Casks/aerospacebar.rb` if missing, pointing to `https://github.com/tom-cat-mao/AeroSpaceBar/releases/download/v#{version}/AeroSpaceBar-v#{version}.zip`, with quarantine removal and `com.rdrkr.AeroSpaceBar` zap paths.
2. `Scripts/release.sh` commits and pushes the new cask to `tom-cat-mao/homebrew-tap`.
3. `--skip-cask` / `skip_cask: true` remains available only when intentionally disabling the Homebrew channel.

## 6. Release Procedure

### Release Prerequisites & Order
`preflight-check.sh` and `release.sh` enforce a clean git working tree (uncommitted/untracked changes must not be released), branch `develop`, `origin` pointing to `tom-cat-mao/AeroSpaceBar`, `SUFeedURL` pointing to `develop/appcast.xml`, a 32-byte base64 `SUPublicEDKey`, and `generate-changelog.sh` compatibility with macOS `/bin/bash`.

`release.sh` executes in safe order so failed builds or signatures never leave a public release:
1. Pre-flight checks → build → sign (ad-hoc by default in CI) → package `.zip` (plus `.dmg` when `--dmg` is set).
2. Update and strictly verify `appcast.xml` (`verify-appcast.sh`), then commit locally.
3. Update `homebrew-tap` cask locally (unless `--skip-cask`), creating `Casks/aerospacebar.rb` on first release if the tap is empty.
4. Create local tag `v<version>` and push it to `origin`; create a **draft** GitHub Release with assets and publish it.
5. Push `develop` so the Sparkle feed becomes visible only after its release assets are available, then push `homebrew-tap`.

### GitHub Actions Release (Preferred for self-use)
1. Push the release-ready `develop` branch; the runner performs the build and uploads all release assets, so no local build upload is needed.
2. Ensure `SPARKLE_PRIVATE_KEY` (or `skip_appcast: true`) and `PUBLIC_REPO_TOKEN` (or `skip_cask: true`) are configured. No Apple Developer account, Developer ID certificate, or notarization secrets are needed.
3. Go to **Actions → Release → Run workflow** on `develop` and enter the target version. The workflow always builds, ad-hoc signs, and publishes without notarization; the Homebrew cask `postflight` removes quarantine on install.

**Build artifact vs Release**: the **Build** workflow is a separate, temporary test channel. It uploads a seven-day `AeroSpaceBar-macos-arm64-debug.zip` artifact (debug build, `com.rdrkr.AeroSpaceBar.CI`, ad-hoc signed, not notarized) that is not a GitHub Release, is not signed for Sparkle, and does not update the Homebrew tap. The **Release** workflow creates the actual versioned GitHub Release assets consumed by Sparkle and the Homebrew cask.

### Local Release (Fallback)
1. Run pre-flight checks:
   ```bash
   ./Scripts/preflight-check.sh --ad-hoc --skip-cask
   ```
2. Prepare version and `CHANGELOG.md` (optional if passing `--version` to `release.sh`):
   ```bash
   ./Scripts/prepare-release.sh <version>
   ```
3. Run release:
   ```bash
   ./Scripts/release.sh --version <version> --ad-hoc --skip-cask
   ```
   Local `release.sh` retains the optional Developer ID modes (`--skip-notarize` or default notarization) when a certificate is available and `--ad-hoc` is omitted; omit `--skip-cask` once `tom-cat-mao/homebrew-tap` exists. The self-use path does not require an Apple Developer account.

## 7. Rollback

If a release has a critical issue:
1. **GitHub Release & Tag**: Delete or mark the faulty release as pre-release on GitHub, and remove/retag if necessary (`git tag -d v<ver>` / `git push origin :refs/tags/v<ver>`).
2. **Appcast**: Revert the `appcast.xml` commit on `develop` and push so Sparkle stops offering the broken version:
   ```bash
   git revert <appcast-commit-hash>
   git push origin develop
   ```
3. **Homebrew Tap** (once active): Revert the cask commit in `tom-cat-mao/homebrew-tap` `main`.
4. **Emergency Feed/Identity Fallback**: Update `SUFeedURL` in `AeroSpaceBar/Info.plist` only if changing the feed branch/host is required.
