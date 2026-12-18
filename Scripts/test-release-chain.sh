#!/bin/bash
# Copyright (c) 2025 AeroSpaceBar by Ronen Druker.
# Regression tests for the fork release chain scripts and workflow.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PASS_COUNT=0
FAIL_COUNT=0

TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT

assert_ok() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "PASS: $desc"
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        echo "FAIL: $desc" >&2
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

assert_fail() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "FAIL (expected non-zero): $desc" >&2
        FAIL_COUNT=$((FAIL_COUNT + 1))
    else
        echo "PASS: $desc"
        PASS_COUNT=$((PASS_COUNT + 1))
    fi
}

echo "=== 1. Static checks ==="
assert_ok "Info.plist plutil" plutil -lint "$PROJECT_ROOT/AeroSpaceBar/Info.plist"
assert_ok "appcast.xml xmllint" xmllint --noout "$PROJECT_ROOT/appcast.xml"
EMPTY_APPCAST="$TMP_ROOT/empty-appcast.xml"
cat > "$EMPTY_APPCAST" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel><title>AeroSpaceBar Changelog</title></channel>
</rss>
EOF
assert_ok "verify-appcast --allow-empty passes on empty appcast" bash "$SCRIPT_DIR/verify-appcast.sh" --allow-empty "$EMPTY_APPCAST"
assert_fail "verify-appcast fails without --allow-empty on empty appcast" bash "$SCRIPT_DIR/verify-appcast.sh" "$EMPTY_APPCAST"
assert_ok "repository appcast passes strict verification" bash "$SCRIPT_DIR/verify-appcast.sh" "$PROJECT_ROOT/appcast.xml"
assert_ok "release.yaml valid YAML" ruby -ryaml -e 'YAML.load_file(ARGV[0])' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "build and release use the Icon Composer-compatible macOS 26 runner pool" bash -c "grep -q 'runs-on: macos-26' '$PROJECT_ROOT/.github/workflows/build.yaml' && grep -q 'runs-on: macos-26' '$PROJECT_ROOT/.github/workflows/release.yaml'"
assert_ok "build and release use the validated Xcode 26.3 tools" bash -c "grep -q 'Xcode_26.3.app' '$PROJECT_ROOT/.github/workflows/build.yaml' && grep -q 'Xcode_26.3.app' '$PROJECT_ROOT/.github/workflows/release.yaml'"
assert_ok "release.yaml restricts job to develop" grep -q "github.ref == 'refs/heads/develop'" "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "release.yaml has skip_appcast input" grep -q "skip_appcast:" "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "release.yaml has skip_cask input" grep -q "skip_cask:" "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "release.yaml always passes explicit --ad-hoc to release.sh" grep -q 'RELEASE_ARGS=(--version "${{ github.event.inputs.version }}" --ad-hoc)' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_fail "release.yaml must not require Developer ID certificate secrets" grep -q 'CERTIFICATES_P12' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_fail "release.yaml must not require notarization secrets" grep -q 'NOTARIZATION_' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_fail "release.yaml must not import code signing certificates" grep -q -E 'security (import|create-keychain|find-identity)' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "release.yaml validates SPARKLE_PRIVATE_KEY" grep -q 'SPARKLE_PRIVATE_KEY secret is required' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "release.yaml validates PUBLIC_REPO_TOKEN" grep -q 'PUBLIC_REPO_TOKEN secret is required' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "release.yaml configures shared git identity for main and tap repositories" grep -q 'git config --global user.name "github-actions\[bot\]"' "$PROJECT_ROOT/.github/workflows/release.yaml"
assert_ok "nested CI homebrew-tap checkout is ignored" grep -q '^/homebrew-tap/$' "$PROJECT_ROOT/.gitignore"

for f in "$SCRIPT_DIR"/*.sh; do
    assert_ok "bash -n $(basename "$f")" bash -n "$f"
done

echo "=== 2. verify-appcast unsigned item rejection ==="
UNSIGNED_APPCAST="$TMP_ROOT/unsigned-appcast.xml"
cat > "$UNSIGNED_APPCAST" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>AeroSpaceBar Changelog</title>
    <link>https://github.com/tom-cat-mao/AeroSpaceBar</link>
    <language>en</language>
    <item>
      <title>Version 1.1.1</title>
      <sparkle:version>20</sparkle:version>
      <sparkle:shortVersionString>1.1.1</sparkle:shortVersionString>
      <enclosure url="https://github.com/tom-cat-mao/AeroSpaceBar/releases/download/v1.1.1/AeroSpaceBar-v1.1.1.zip" type="application/octet-stream" length="1234" />
    </item>
  </channel>
</rss>
EOF
assert_fail "verify-appcast fails on missing EdDSA signature" bash "$SCRIPT_DIR/verify-appcast.sh" "$UNSIGNED_APPCAST"
BAD_BUILD_APPCAST="$TMP_ROOT/bad-build-appcast.xml"
sed 's#<sparkle:version>20</sparkle:version>#<sparkle:version>not-a-number</sparkle:version>#' \
    "$UNSIGNED_APPCAST" > "$BAD_BUILD_APPCAST"
assert_fail "verify-appcast fails on non-numeric build number" bash "$SCRIPT_DIR/verify-appcast.sh" "$BAD_BUILD_APPCAST"
BAD_URL_APPCAST="$TMP_ROOT/bad-url-appcast.xml"
sed 's/url="[^"]*"//' "$UNSIGNED_APPCAST" > "$BAD_URL_APPCAST"
assert_fail "verify-appcast fails on missing enclosure url" bash "$SCRIPT_DIR/verify-appcast.sh" "$BAD_URL_APPCAST"

echo "=== 3. generate-changelog.sh under macOS /bin/bash (bash 3.2) ==="
CHANGELOG_REPO="$TMP_ROOT/changelog-repo"
mkdir -p "$CHANGELOG_REPO"
git -C "$CHANGELOG_REPO" init -q
git -C "$CHANGELOG_REPO" config user.email "test@example.com"
git -C "$CHANGELOG_REPO" config user.name "Test"
echo "a" > "$CHANGELOG_REPO/a.txt"
git -C "$CHANGELOG_REPO" add a.txt
git -C "$CHANGELOG_REPO" commit -q -m "init"
git -C "$CHANGELOG_REPO" tag v1.0.0
echo "b" > "$CHANGELOG_REPO/b.txt"
git -C "$CHANGELOG_REPO" add b.txt
git -C "$CHANGELOG_REPO" commit -q -m "feat :: add feature"
assert_ok "generate-changelog.sh runs under /bin/bash" bash -c "cd '$CHANGELOG_REPO' && /bin/bash '$SCRIPT_DIR/generate-changelog.sh' --version 1.0.1 v1.0.0 HEAD --output '$TMP_ROOT/changelog.md' && grep -q 'add feature' '$TMP_ROOT/changelog.md'"

echo "=== 4. preflight-check.sh & codesign-app.sh failure paths ==="
MOCK_BIN="$TMP_ROOT/mock-bin"
mkdir -p "$MOCK_BIN"
cat > "$MOCK_BIN/security" << 'EOF'
#!/bin/bash
if [[ "$*" == *"find-identity"* ]]; then
    echo '  1) 1234567890ABCDEF "Apple Development: Test User (TEAMID)"'
    echo '     1 valid identities found'
    exit 0
fi
exit 1
EOF
cat > "$MOCK_BIN/xcodebuild" << 'EOF'
#!/bin/bash
echo "Xcode 26.3"
EOF
cat > "$MOCK_BIN/gh" << 'EOF'
#!/bin/bash
echo "gh version 2.0.0"
exit 1
EOF
chmod +x "$MOCK_BIN/security" "$MOCK_BIN/xcodebuild" "$MOCK_BIN/gh"

assert_fail "codesign-app.sh rejects Apple Development fallback" env PATH="$MOCK_BIN:$PATH" bash "$SCRIPT_DIR/codesign-app.sh" "$TMP_ROOT/NonExistent.app"

# Build isolated repo copy for preflight-check.sh
PREFLIGHT_REPO="$TMP_ROOT/preflight-repo"
mkdir -p "$PREFLIGHT_REPO/Scripts" "$PREFLIGHT_REPO/AeroSpaceBar" "$PREFLIGHT_REPO/AeroSpaceBar.xcodeproj"
cp "$SCRIPT_DIR"/*.sh "$PREFLIGHT_REPO/Scripts/"
cp "$PROJECT_ROOT/AeroSpaceBar/Info.plist" "$PREFLIGHT_REPO/AeroSpaceBar/Info.plist"
cp "$PROJECT_ROOT/AeroSpaceBar.xcodeproj/project.pbxproj" "$PREFLIGHT_REPO/AeroSpaceBar.xcodeproj/project.pbxproj"
cp "$PROJECT_ROOT/CHANGELOG.md" "$PREFLIGHT_REPO/CHANGELOG.md"

git -C "$PREFLIGHT_REPO" init -q -b develop
git -C "$PREFLIGHT_REPO" config user.email "test@example.com"
git -C "$PREFLIGHT_REPO" config user.name "Test"
git -C "$PREFLIGHT_REPO" remote add origin "https://github.com/tom-cat-mao/AeroSpaceBar.git"
git -C "$PREFLIGHT_REPO" add -A
git -C "$PREFLIGHT_REPO" commit -q -m "init"

assert_ok "preflight-check passes on clean develop with --ad-hoc --skip-appcast --skip-cask" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-appcast --skip-cask

assert_fail "preflight-check fails without --ad-hoc when only Apple Development cert exists" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --skip-appcast --skip-cask

assert_fail "preflight-check fails without --skip-appcast when sign_update/key missing" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-cask

assert_fail "preflight-check fails without --skip-cask when homebrew-tap missing" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-appcast

# Empty tap repository (README only) is valid and will be bootstrapped by update-cask.sh
EMPTY_TAP="$TMP_ROOT/empty-tap"
mkdir -p "$EMPTY_TAP"
git -C "$EMPTY_TAP" init -q -b main
git -C "$EMPTY_TAP" config user.email "test@example.com"
git -C "$EMPTY_TAP" config user.name "Test"
echo "# homebrew-tap" > "$EMPTY_TAP/README.md"
git -C "$EMPTY_TAP" add README.md
git -C "$EMPTY_TAP" commit -q -m "init"
assert_ok "preflight-check accepts an empty homebrew-tap repo (README only)" \
    env PATH="$MOCK_BIN:$PATH" HOMEBREW_TAP_PATH="$EMPTY_TAP" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-appcast

# Dirty working tree
echo "dirty" > "$PREFLIGHT_REPO/untracked.txt"
assert_fail "preflight-check fails on untracked/dirty file" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-appcast --skip-cask
rm -f "$PREFLIGHT_REPO/untracked.txt"

# Wrong branch
git -C "$PREFLIGHT_REPO" checkout -q -b main
assert_fail "preflight-check fails on non-develop branch" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-appcast --skip-cask
git -C "$PREFLIGHT_REPO" checkout -q develop

# Wrong origin
git -C "$PREFLIGHT_REPO" remote set-url origin "https://github.com/rdrkr/AeroSpaceBar.git"
assert_fail "preflight-check fails on wrong origin" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-appcast --skip-cask
git -C "$PREFLIGHT_REPO" remote set-url origin "https://github.com/tom-cat-mao/AeroSpaceBar.git"

# Wrong SUPublicEDKey (not 32 bytes)
/usr/libexec/PlistBuddy -c "Set :SUPublicEDKey invalidkey" "$PREFLIGHT_REPO/AeroSpaceBar/Info.plist"
git -C "$PREFLIGHT_REPO" commit -q -am "bad key"
assert_fail "preflight-check fails on non-32-byte SUPublicEDKey" \
    env PATH="$MOCK_BIN:$PATH" bash "$PREFLIGHT_REPO/Scripts/preflight-check.sh" --ad-hoc --skip-appcast --skip-cask

echo "=== 5. update-appcast.sh cleanup & signature failure ==="
DUMMY_ZIP="$TMP_ROOT/AeroSpaceBar-v1.1.1.zip"
echo "zip" > "$DUMMY_ZIP"
cat > "$MOCK_BIN/sign_update" << 'EOF'
#!/bin/bash
echo "bad output without signature"
exit 1
EOF
chmod +x "$MOCK_BIN/sign_update"
assert_fail "update-appcast fails when sign_update fails" \
    env PATH="$MOCK_BIN:$PATH" SIGN_UPDATE="$MOCK_BIN/sign_update" SPARKLE_PRIVATE_KEY="dummykey" bash "$SCRIPT_DIR/update-appcast.sh" "1.1.1" "20" "$DUMMY_ZIP" "$TMP_ROOT/appcast.xml"

cat > "$MOCK_BIN/sign_update" << 'EOF'
#!/bin/bash
echo 'sparkle:edSignature="dGVzdA=="'
EOF
chmod +x "$MOCK_BIN/sign_update"
UPDATE_APPCAST="$TMP_ROOT/update-appcast.xml"
cp "$PROJECT_ROOT/appcast.xml" "$UPDATE_APPCAST"
assert_ok "update-appcast signs and updates an existing feed" \
    env PATH="$MOCK_BIN:$PATH" SIGN_UPDATE="$MOCK_BIN/sign_update" SPARKLE_PRIVATE_KEY="dummykey" bash "$SCRIPT_DIR/update-appcast.sh" "1.1.1" "20" "$DUMMY_ZIP" "$UPDATE_APPCAST"
assert_ok "updated appcast passes strict verification" bash "$SCRIPT_DIR/verify-appcast.sh" "$UPDATE_APPCAST"
assert_ok "update-appcast removes its backup file" test ! -e "$UPDATE_APPCAST.backup"

echo "=== 6. update-cask.sh bootstraps an empty tap ==="
CASK_TAP="$TMP_ROOT/cask-tap"
mkdir -p "$CASK_TAP"
git -C "$CASK_TAP" init -q -b main
git -C "$CASK_TAP" config user.email "test@example.com"
git -C "$CASK_TAP" config user.name "Test"
echo "# homebrew-tap" > "$CASK_TAP/README.md"
git -C "$CASK_TAP" add README.md
git -C "$CASK_TAP" commit -q -m "init"
CASK_ZIP="$TMP_ROOT/AeroSpaceBar-v1.2.3.zip"
echo "fake zip content v1.2.3" > "$CASK_ZIP"
CASK_SHA=$(shasum -a 256 "$CASK_ZIP" | awk '{print $1}')
assert_ok "update-cask.sh creates Casks/aerospacebar.rb in an empty tap" \
    bash "$SCRIPT_DIR/update-cask.sh" "1.2.3" "$CASK_ZIP" "$CASK_TAP"
CASK_FILE="$CASK_TAP/Casks/aerospacebar.rb"
assert_ok "bootstrapped cask has URL with real version" \
    grep -qF 'url "https://github.com/tom-cat-mao/AeroSpaceBar/releases/download/v#{version}/AeroSpaceBar-v#{version}.zip"' "$CASK_FILE"
assert_ok "bootstrapped cask has real version" \
    grep -qF '  version "1.2.3"' "$CASK_FILE"
assert_ok "bootstrapped cask has real sha256" \
    grep -qF "  sha256 \"$CASK_SHA\"" "$CASK_FILE"
assert_ok "bootstrapped cask preserves com.rdrkr.AeroSpaceBar zap paths" \
    grep -qF '~/Library/Application Support/com.rdrkr.AeroSpaceBar' "$CASK_FILE"
assert_ok "bootstrapped cask postflight removes quarantine" \
    grep -qF 'args: ["-dr", "com.apple.quarantine"' "$CASK_FILE"
assert_fail "update-cask.sh fails clearly when tap repository is missing" \
    bash "$SCRIPT_DIR/update-cask.sh" "1.2.3" "$CASK_ZIP" "$TMP_ROOT/missing-tap"

DRAFT_LINE=$(grep -n 'gh release create' "$SCRIPT_DIR/release.sh" | head -n 1 | cut -d: -f1)
PUSH_DEVELOP_LINE=$(grep -n 'git push origin develop' "$SCRIPT_DIR/release.sh" | head -n 1 | cut -d: -f1)
assert_ok "release assets are published before the appcast feed" test "$DRAFT_LINE" -lt "$PUSH_DEVELOP_LINE"
RESOLVE_DEPENDENCIES_LINE=$(grep -n -- '-resolvePackageDependencies' "$SCRIPT_DIR/release.sh" | head -n 1 | cut -d: -f1)
PREFLIGHT_LINE=$(grep -n 'Step 2: Running pre-flight checks' "$SCRIPT_DIR/release.sh" | head -n 1 | cut -d: -f1)
assert_ok "Sparkle tools are resolved before release preflight" test "$RESOLVE_DEPENDENCIES_LINE" -lt "$PREFLIGHT_LINE"

echo ""
echo "Summary: $PASS_COUNT passed, $FAIL_COUNT failed"
[ "$FAIL_COUNT" -eq 0 ]
