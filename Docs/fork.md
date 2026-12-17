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
- **Public Key (`SUPublicEDKey`)**: Must be generated with Sparkle's `generate_keys` tool and set in `AeroSpaceBar/Info.plist` by the coordinator/maintainer before publishing a Sparkle-enabled release. Never fabricate keys or signatures.
- **Private Key Storage**:
  - **Local**: macOS Keychain item labeled `Private key for signing Sparkle updates` (or service `sparkle-private-key`), or `SPARKLE_PRIVATE_KEY` env var.
  - **GitHub Actions**: `SPARKLE_PRIVATE_KEY` repository secret.

## 4. Code Signing & Notarization Modes

`.github/workflows/release.yaml` and `Scripts/release.sh` support three signing modes without silently ignoring partial/invalid secrets:

1. **Full Developer ID + Notarization**:
   - Requires `CERTIFICATES_P12`, `CERTIFICATES_PASSWORD`, `NOTARIZATION_APPLE_ID`, `NOTARIZATION_PASSWORD`, and `NOTARIZATION_TEAM_ID`.
2. **Developer ID without Notarization** (`--skip-notarize`):
   - Requires `CERTIFICATES_P12` and `CERTIFICATES_PASSWORD` (no notarization secrets).
3. **Ad-hoc / Unsigned Self-Built Release** (`--ad-hoc`):
   - Used automatically in `.github/workflows/release.yaml` when neither `CERTIFICATES_P12` nor `CERTIFICATES_PASSWORD` is configured.
   - Signs the app bundle and embedded Sparkle frameworks/XPC services with `-` (ad-hoc identity) and skips notarization.
   - Partial secret configurations (e.g., `CERTIFICATES_P12` without `CERTIFICATES_PASSWORD`, or partial `NOTARIZATION_*` vars) fail immediately with an explicit error.

## 5. Homebrew Tap Prerequisites (`tom-cat-mao/homebrew-tap`)

> [!IMPORTANT]
> `https://github.com/tom-cat-mao/homebrew-tap` does **not** exist yet. `brew install --cask tom-cat-mao/tap/aerospacebar` will not work until the tap repository and cask are created.

Before enabling Homebrew distribution:
1. Create the repository `tom-cat-mao/homebrew-tap` on GitHub (default branch `main`).
2. Add `Casks/aerospacebar.rb` pointing to `https://github.com/tom-cat-mao/AeroSpaceBar/releases/download/v#{version}/AeroSpaceBar-v#{version}.zip` (including `sha256` and quarantine removal if unnotarized).
3. Configure a `PUBLIC_REPO_TOKEN` secret in `tom-cat-mao/AeroSpaceBar` with write permissions to `tom-cat-mao/homebrew-tap`.

Until `tom-cat-mao/homebrew-tap` exists, run `./Scripts/release.sh --skip-cask` locally, or leave `PUBLIC_REPO_TOKEN` unset in GitHub Actions.

## 6. Release Procedure

### Local Release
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
   Omit `--ad-hoc` when Developer ID signing/notarization is configured, and omit `--skip-cask` once `tom-cat-mao/homebrew-tap` exists.

### GitHub Actions Release
1. Ensure `SPARKLE_PRIVATE_KEY` is configured in repository secrets (or pass `skip_appcast: true` on dispatch).
2. Go to **Actions → Release → Run workflow** on `develop` and enter the target version.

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
