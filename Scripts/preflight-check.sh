#!/bin/bash
# Copyright (c) 2025 AeroSpaceBar by Ronen Druker.
# Pre-release validation checks

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Project paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

AD_HOC=false
SKIP_APPCAST=false
SKIP_CASK=false
EXPECTED_FEED_URL="https://raw.githubusercontent.com/tom-cat-mao/AeroSpaceBar/develop/appcast.xml"
EXPECTED_REPO="tom-cat-mao/AeroSpaceBar"
HOMEBREW_TAP_REPO="tom-cat-mao/homebrew-tap"
HOMEBREW_TAP_PATH="${HOMEBREW_TAP_PATH:-$PROJECT_ROOT/../homebrew-tap}"
if [[ "$HOMEBREW_TAP_PATH" != /* ]]; then
    HOMEBREW_TAP_PATH="$PROJECT_ROOT/$HOMEBREW_TAP_PATH"
fi

while [[ $# -gt 0 ]]; do
    case $1 in
        --ad-hoc)
            AD_HOC=true
            shift
            ;;
        --skip-appcast)
            SKIP_APPCAST=true
            shift
            ;;
        --skip-cask)
            SKIP_CASK=true
            shift
            ;;
        -h|--help)
            echo "Usage: $(basename "$0") [--ad-hoc] [--skip-appcast] [--skip-cask]"
            exit 0
            ;;
        *)
            echo -e "${RED}Error: Unknown option: $1${NC}" >&2
            exit 1
            ;;
    esac
done

# Check counters
CHECKS_PASSED=0
CHECKS_FAILED=0
CHECKS_WARNED=0

# Helper functions
check_pass() {
    echo -e "${GREEN}✓${NC} $1"
    CHECKS_PASSED=$((CHECKS_PASSED + 1))
}

check_fail() {
    echo -e "${RED}✗${NC} $1"
    CHECKS_FAILED=$((CHECKS_FAILED + 1))
}

check_warn() {
    echo -e "${YELLOW}⚠${NC} $1"
    CHECKS_WARNED=$((CHECKS_WARNED + 1))
}

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Pre-Release Validation${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Check 1: Git repository status, branch, and origin remote
echo -e "${BLUE}1. Checking git repository status, branch, and origin...${NC}"
cd "$PROJECT_ROOT"

if [ -z "$(git status --porcelain)" ]; then
    check_pass "Working directory is clean"
else
    CHANGES=$(git status --porcelain | wc -l | tr -d ' ')
    check_fail "Working directory has uncommitted/untracked changes ($CHANGES files)"
fi

CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
if [ "$CURRENT_BRANCH" = "develop" ]; then
    check_pass "On develop branch"
else
    check_fail "Must be on develop branch (current: ${CURRENT_BRANCH:-unknown})"
fi

ORIGIN_URL=$(git remote get-url origin 2>/dev/null || echo "")
if [[ "$ORIGIN_URL" =~ github\.com[:/]tom-cat-mao/AeroSpaceBar(\.git)?$ ]]; then
    check_pass "Origin remote matches $EXPECTED_REPO ($ORIGIN_URL)"
else
    check_fail "Origin remote must point to $EXPECTED_REPO (got: ${ORIGIN_URL:-none})"
fi

echo ""

# Check 2: Version information
echo -e "${BLUE}2. Checking version information...${NC}"

if [ -f "Scripts/version.sh" ]; then
    VERSION=$(bash Scripts/version.sh --version 2>/dev/null || echo "")
    BUILD=$(bash Scripts/version.sh --build 2>/dev/null || echo "")

    if [ -n "$VERSION" ] && [ -n "$BUILD" ]; then
        check_pass "Version: $VERSION, Build: $BUILD"
    else
        check_fail "Could not read version information"
    fi
else
    check_fail "Scripts/version.sh not found"
fi

# Check CHANGELOG.md
if [ -f "$PROJECT_ROOT/CHANGELOG.md" ]; then
    if [ -n "$VERSION" ]; then
        if grep -q "\[${VERSION}\]" "$PROJECT_ROOT/CHANGELOG.md"; then
            check_pass "CHANGELOG.md contains entry for version $VERSION"
        else
            check_warn "CHANGELOG.md missing entry for version $VERSION"
        fi
    else
        check_warn "CHANGELOG.md check skipped (version not available)"
    fi
else
    check_fail "CHANGELOG.md not found"
fi

echo ""

# Check 3: Required tools and shell compatibility
echo -e "${BLUE}3. Checking required development tools...${NC}"

if xcode-select -p >/dev/null 2>&1; then
    XCODE_VERSION=$(xcodebuild -version 2>/dev/null | grep -m 1 "Xcode" || echo "Xcode (version unknown)")
    check_pass "$XCODE_VERSION"
else
    check_fail "Xcode not found or not selected"
fi

if command -v xcodebuild >/dev/null 2>&1; then
    check_pass "xcodebuild available"
else
    check_fail "xcodebuild not found"
fi

if command -v gh >/dev/null 2>&1; then
    GH_VERSION=$(gh --version 2>&1 | grep -m 1 "gh version" || echo "gh (version unknown)")
    check_pass "$GH_VERSION"
else
    check_warn "GitHub CLI (gh) not found - needed for release automation"
fi

if [ -f "$SCRIPT_DIR/generate-changelog.sh" ]; then
    if /bin/bash -n "$SCRIPT_DIR/generate-changelog.sh" 2>/dev/null && ! grep -q "^[[:space:]]*declare -A" "$SCRIPT_DIR/generate-changelog.sh"; then
        check_pass "generate-changelog.sh is compatible with macOS /bin/bash"
    else
        check_fail "generate-changelog.sh is not compatible with macOS /bin/bash"
    fi
fi

echo ""

# Check 4: Code signing
echo -e "${BLUE}4. Checking code signing configuration...${NC}"

if [ "$AD_HOC" = true ]; then
    check_pass "Ad-hoc signing mode enabled (Developer ID certificate not required)"
elif security find-identity -v -p codesigning | grep -q "Developer ID Application"; then
    CERT_NAME=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -n 1 | sed 's/.*"\(.*\)"/\1/')
    check_pass "Developer ID Application certificate found"
    echo -e "   ${BLUE}→${NC} $CERT_NAME"
else
    check_fail "Developer ID Application certificate not found (Apple Development fallback is disabled; use --ad-hoc for local unsigned builds)"
fi

if security find-identity -v -p codesigning | grep -q "Developer ID Installer"; then
    check_pass "Developer ID Installer certificate found"
else
    check_warn "Developer ID Installer certificate not found (optional)"
fi

echo ""

# Check 5: Sparkle configuration
echo -e "${BLUE}5. Checking Sparkle update configuration...${NC}"

INFO_PLIST="$PROJECT_ROOT/AeroSpaceBar/Info.plist"
if [ -f "$INFO_PLIST" ]; then
    if /usr/libexec/PlistBuddy -c "Print SUFeedURL" "$INFO_PLIST" >/dev/null 2>&1; then
        FEED_URL=$(/usr/libexec/PlistBuddy -c "Print SUFeedURL" "$INFO_PLIST")
        if [ "$FEED_URL" = "$EXPECTED_FEED_URL" ]; then
            check_pass "SUFeedURL matches $EXPECTED_FEED_URL"
        else
            check_fail "SUFeedURL must be $EXPECTED_FEED_URL (got: $FEED_URL)"
        fi
    else
        check_fail "SUFeedURL not found in Info.plist"
    fi

    if /usr/libexec/PlistBuddy -c "Print SUPublicEDKey" "$INFO_PLIST" >/dev/null 2>&1; then
        PUBLIC_KEY=$(/usr/libexec/PlistBuddy -c "Print SUPublicEDKey" "$INFO_PLIST")
        KEY_BYTES=$(printf '%s' "$PUBLIC_KEY" | base64 -d 2>/dev/null | wc -c | tr -d ' ' || echo "0")
        if [ -n "$PUBLIC_KEY" ] && [ "$KEY_BYTES" = "32" ]; then
            check_pass "SUPublicEDKey is a valid 32-byte Ed25519 base64 key"
        else
            check_fail "SUPublicEDKey must be a 32-byte Ed25519 base64 key (decoded bytes: ${KEY_BYTES:-0})"
        fi
    else
        check_fail "SUPublicEDKey not found in Info.plist"
    fi
else
    check_fail "Info.plist not found"
fi

echo ""

# Check 6: Environment variables and Sparkle signing credentials
echo -e "${BLUE}6. Checking Sparkle signing & GitHub credentials...${NC}"

if [ "$SKIP_APPCAST" = true ]; then
    check_warn "Sparkle key and sign_update checks skipped (--skip-appcast)"
else
    SPARKLE_KEY_FOUND=false
    if security find-generic-password -l "Private key for signing Sparkle updates" -w >/dev/null 2>&1; then
        check_pass "Sparkle private key found in keychain (label: Private key for signing Sparkle updates)"
        SPARKLE_KEY_FOUND=true
    elif security find-generic-password -s "sparkle-private-key" -w >/dev/null 2>&1; then
        check_pass "Sparkle private key found in keychain (service: sparkle-private-key)"
        SPARKLE_KEY_FOUND=true
    elif security find-generic-password -s "SPARKLE_PRIVATE_KEY" -w >/dev/null 2>&1; then
        check_pass "Sparkle private key found in keychain (service: SPARKLE_PRIVATE_KEY)"
        SPARKLE_KEY_FOUND=true
    elif [ -n "${SPARKLE_PRIVATE_KEY:-}" ]; then
        check_pass "SPARKLE_PRIVATE_KEY environment variable set"
        SPARKLE_KEY_FOUND=true
    fi

    if [ "$SPARKLE_KEY_FOUND" = false ]; then
        check_fail "Sparkle private key not found (required unless --skip-appcast is set)"
    fi

    if [ -x "$PROJECT_ROOT/build/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update" ] || command -v sign_update >/dev/null 2>&1; then
        check_pass "Sparkle sign_update tool found"
    else
        check_fail "Sparkle sign_update tool not found in build/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update or PATH (required unless --skip-appcast is set)"
    fi
fi

GITHUB_TOKEN_FOUND=false
if security find-generic-password -s "AeroSpaceBar-github-token" -w >/dev/null 2>&1; then
    check_pass "GitHub token found in keychain"
    GITHUB_TOKEN_FOUND=true
elif security find-generic-password -s "PUBLIC_REPO_TOKEN" -w >/dev/null 2>&1; then
    check_pass "GitHub token found in keychain"
    GITHUB_TOKEN_FOUND=true
elif [ -n "${PUBLIC_REPO_TOKEN:-}" ] || [ -n "${GITHUB_TOKEN:-}" ] || [ -n "${GH_TOKEN:-}" ]; then
    check_pass "GitHub token available in environment"
    GITHUB_TOKEN_FOUND=true
fi

if [ "$GITHUB_TOKEN_FOUND" = false ]; then
    check_warn "GitHub token not found in keychain/env (gh auth may still be used)"
fi

echo ""

# Check 7: Homebrew tap availability
echo -e "${BLUE}7. Checking Homebrew tap configuration ($HOMEBREW_TAP_REPO)...${NC}"
if [ "$SKIP_CASK" = true ]; then
    check_warn "Homebrew tap check skipped (--skip-cask)"
elif [ -d "$HOMEBREW_TAP_PATH" ] && [ -f "$HOMEBREW_TAP_PATH/Casks/aerospacebar.rb" ]; then
    check_pass "Local homebrew-tap and Casks/aerospacebar.rb found at $HOMEBREW_TAP_PATH"
elif [ -d "$HOMEBREW_TAP_PATH" ]; then
    check_pass "Local homebrew-tap repo found at $HOMEBREW_TAP_PATH (Casks/aerospacebar.rb will be created by update-cask.sh)"
elif command -v gh >/dev/null 2>&1 && gh repo view "$HOMEBREW_TAP_REPO" >/dev/null 2>&1; then
    check_pass "Remote $HOMEBREW_TAP_REPO repository exists on GitHub"
else
    check_fail "Homebrew tap $HOMEBREW_TAP_REPO does not exist or is not accessible (pass --skip-cask to release without a tap)"
fi

echo ""

# Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Validation Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}Passed:${NC}  $CHECKS_PASSED"
echo -e "${YELLOW}Warnings:${NC} $CHECKS_WARNED"
echo -e "${RED}Failed:${NC}  $CHECKS_FAILED"
echo ""

if [ $CHECKS_FAILED -gt 0 ]; then
    echo -e "${RED}❌ Pre-flight checks failed${NC}"
    echo -e "${YELLOW}Please fix the failed checks before proceeding with release${NC}"
    exit 1
else
    echo -e "${GREEN}✅ All critical checks passed!${NC}"
    if [ $CHECKS_WARNED -gt 0 ]; then
        echo -e "${YELLOW}⚠️  Some warnings present - review before proceeding${NC}"
    fi
    exit 0
fi
