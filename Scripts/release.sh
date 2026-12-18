#!/bin/bash
# Copyright (c) 2025 AeroSpaceBar by Ronen Druker.
# Complete automated release workflow

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Project paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Convert HOMEBREW_TAP_PATH to absolute path
HOMEBREW_TAP_PATH_DEFAULT="$PROJECT_ROOT/../homebrew-tap"
HOMEBREW_TAP_PATH="${HOMEBREW_TAP_PATH:-$HOMEBREW_TAP_PATH_DEFAULT}"

# Convert to absolute path if relative
if [[ "$HOMEBREW_TAP_PATH" != /* ]]; then
    HOMEBREW_TAP_PATH="$PROJECT_ROOT/$HOMEBREW_TAP_PATH"
fi

PUBLIC_REPO="tom-cat-mao/AeroSpaceBar"
HOMEBREW_TAP_REPO="tom-cat-mao/homebrew-tap"

# Options
SKIP_BUILD=false
SKIP_NOTARIZE=false
AD_HOC=false
SKIP_APPCAST=false
SKIP_CASK=false
CREATE_DMG=false
VERSION_ARG=""

# Usage information
usage() {
    cat << EOF
Usage: $(basename "$0") [options]

Complete automated release workflow for AeroSpaceBar

Options:
    --version <ver>   Version to release (e.g., 1.0.1) - will bump version before release
    --skip-build      Skip building the app
    --skip-notarize   Skip Apple notarization
    --ad-hoc          Sign with ad-hoc identity (-) and skip Apple notarization
    --skip-appcast    Skip Sparkle appcast signing and update
    --skip-cask       Skip Homebrew tap/cask update
    --dmg             Create DMG instead of ZIP (ZIP is default)
    -h, --help        Show this help message

Environment Variables:
    HOMEBREW_TAP_PATH     Path to homebrew-tap repo (default: ../homebrew-tap)
    SPARKLE_PRIVATE_KEY   Sparkle private key for signing updates

Examples:
    $(basename "$0")                        # Release current version with ZIP (default)
    $(basename "$0") --version 1.0.1        # Bump to 1.0.1 and release
    $(basename "$0") --skip-notarize        # Skip notarization (for testing)
    $(basename "$0") --ad-hoc --skip-cask   # Ad-hoc signed release without Homebrew tap
    $(basename "$0") --dmg                  # Create DMG instead of ZIP
    $(basename "$0") --version 1.0.1 --dmg  # Bump version and create DMG
EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --version)
            VERSION_ARG="$2"
            shift 2
            ;;
        --skip-build)
            SKIP_BUILD=true
            shift
            ;;
        --skip-notarize)
            SKIP_NOTARIZE=true
            shift
            ;;
        --ad-hoc)
            AD_HOC=true
            SKIP_NOTARIZE=true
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
        --dmg)
            CREATE_DMG=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo -e "${RED}Error: Unknown option: $1${NC}" >&2
            usage
            exit 1
            ;;
    esac
done

echo -e "${BOLD}${BLUE}========================================${NC}"
echo -e "${BOLD}${BLUE}AeroSpaceBar Automated Release${NC}"
echo -e "${BOLD}${BLUE}========================================${NC}"
echo ""

# Ensure we are on develop with a clean working tree and expected origin before any mutations
CURRENT_BRANCH=$(git -C "$PROJECT_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
if [ "$CURRENT_BRANCH" != "develop" ]; then
    echo -e "${RED}✗ Release must run on develop branch (current: ${CURRENT_BRANCH:-unknown})${NC}" >&2
    exit 1
fi
if [ -n "$(git -C "$PROJECT_ROOT" status --porcelain)" ]; then
    echo -e "${RED}✗ Working directory must be clean before starting a release${NC}" >&2
    exit 1
fi
ORIGIN_URL=$(git -C "$PROJECT_ROOT" remote get-url origin 2>/dev/null || echo "")
if [[ ! "$ORIGIN_URL" =~ github\.com[:/]tom-cat-mao/AeroSpaceBar(\.git)?$ ]]; then
    echo -e "${RED}✗ Origin remote must point to $PUBLIC_REPO (got: ${ORIGIN_URL:-none})${NC}" >&2
    exit 1
fi

# Ensure homebrew-tap repo is cloned (unless --skip-cask is set)
if [ "$SKIP_CASK" = true ]; then
    echo -e "${YELLOW}Skipping homebrew-tap check (--skip-cask)${NC}"
else
    echo -e "${BLUE}Checking homebrew-tap repository ($HOMEBREW_TAP_REPO)...${NC}"
    if [ ! -d "$HOMEBREW_TAP_PATH" ]; then
        echo -e "${YELLOW}Homebrew-tap repo not found at: $HOMEBREW_TAP_PATH${NC}"
        echo -e "${BLUE}Cloning homebrew-tap repository...${NC}"

        PARENT_DIR="$(dirname "$HOMEBREW_TAP_PATH")"
        mkdir -p "$PARENT_DIR"

        if git clone "https://github.com/${HOMEBREW_TAP_REPO}.git" "$HOMEBREW_TAP_PATH"; then
            echo -e "${GREEN}✓ Homebrew-tap repo cloned to: $HOMEBREW_TAP_PATH${NC}"
        else
            echo -e "${RED}✗ Failed to clone https://github.com/${HOMEBREW_TAP_REPO}.git${NC}" >&2
            echo -e "${YELLOW}  Ensure the repository exists, or re-run with --skip-cask.${NC}" >&2
            exit 1
        fi
    else
        echo -e "${GREEN}✓ Homebrew-tap repo found at: $HOMEBREW_TAP_PATH${NC}"

        # Pull latest changes
        echo -e "${BLUE}Pulling latest changes from homebrew-tap repo...${NC}"
        cd "$HOMEBREW_TAP_PATH"
        if git rev-parse --verify HEAD >/dev/null 2>&1 && git ls-remote --exit-code --heads origin main >/dev/null 2>&1; then
            if git pull origin main; then
                echo -e "${GREEN}✓ Homebrew-tap repo updated${NC}"
            else
                echo -e "${RED}✗ Failed to pull latest changes from homebrew-tap${NC}" >&2
                exit 1
            fi
        else
            echo -e "${YELLOW}Homebrew-tap has no main history yet; the first cask commit will initialize it.${NC}"
        fi
        cd "$PROJECT_ROOT"
    fi

fi
echo ""

# Step 1: Bump version and update changelog if specified
if [ -n "$VERSION_ARG" ]; then
    echo -e "${BLUE}Step 1a: Bumping version to $VERSION_ARG...${NC}"
    if ! bash "$SCRIPT_DIR/bump-version.sh" "$VERSION_ARG"; then
        echo -e "${RED}✗ Version bump failed${NC}"
        exit 1
    fi
    echo -e "${GREEN}✓ Version bumped to $VERSION_ARG${NC}"

    # Generate changelog entry
    echo -e "${BLUE}Step 1b: Updating changelog...${NC}"

    # Check if version already exists in CHANGELOG
    if grep -q "## \[${VERSION_ARG}\]" "$PROJECT_ROOT/CHANGELOG.md"; then
        echo -e "${YELLOW}⚠ Version ${VERSION_ARG} already exists in CHANGELOG.md, skipping generation${NC}"
        CHANGELOG_UPDATED=true
    else
        # Version doesn't exist, generate it
        LAST_TAG=$(git describe --tags --abbrev=0 2>/dev/null || echo "")
        TEMP_CHANGELOG=$(mktemp)

        if [ -n "$LAST_TAG" ]; then
            # Generate changelog from commits since last tag
            echo -e "${BLUE}Generating changelog from commits since $LAST_TAG...${NC}"
            if bash "$SCRIPT_DIR/generate-changelog.sh" --version "$VERSION_ARG" "$LAST_TAG" HEAD --output "$TEMP_CHANGELOG"; then
                echo -e "${GREEN}✓ Changelog generated from commits since $LAST_TAG${NC}"
            else
                echo -e "${RED}✗ Failed to generate changelog from commits${NC}"
                rm -f "$TEMP_CHANGELOG"
                exit 1
            fi
        else
            # First release - generate from beginning of repo
            echo -e "${YELLOW}⚠ No previous tag found - generating from beginning of repository${NC}"
            FIRST_COMMIT=$(git rev-list --max-parents=0 HEAD)
            if bash "$SCRIPT_DIR/generate-changelog.sh" --version "$VERSION_ARG" "$FIRST_COMMIT" HEAD --output "$TEMP_CHANGELOG"; then
                echo -e "${GREEN}✓ Changelog generated from repository history${NC}"
            else
                echo -e "${RED}✗ Failed to generate changelog${NC}"
                rm -f "$TEMP_CHANGELOG"
                exit 1
            fi
        fi

        CHANGELOG_UPDATED=false
    fi

    # Update CHANGELOG.md file (only if not already updated)
    if [ "$CHANGELOG_UPDATED" = false ] && [ -f "$PROJECT_ROOT/CHANGELOG.md" ]; then
        # Create backup
        cp "$PROJECT_ROOT/CHANGELOG.md" "$PROJECT_ROOT/CHANGELOG.md.backup"

        # Find the line number of [Unreleased] section
        UNRELEASED_LINE=$(grep -n "^## \[Unreleased\]" "$PROJECT_ROOT/CHANGELOG.md" | head -1 | cut -d: -f1 || echo "")

        if [ -n "$UNRELEASED_LINE" ]; then
            # Find the next version section line (relative to after Unreleased section)
            NEXT_VERSION_LINE=$(tail -n +$((UNRELEASED_LINE + 1)) "$PROJECT_ROOT/CHANGELOG.md" | grep -n "^## \[" | head -1 | cut -d: -f1 || echo "")

            if [ -n "$NEXT_VERSION_LINE" ]; then
                # Insert before next version section
                INSERT_LINE=$((UNRELEASED_LINE + NEXT_VERSION_LINE))

                # Insert new changelog entry before next version
                head -n $((INSERT_LINE - 1)) "$PROJECT_ROOT/CHANGELOG.md.backup" > "$PROJECT_ROOT/CHANGELOG.md"
                # shellcheck disable=SC2129
                echo "" >> "$PROJECT_ROOT/CHANGELOG.md"
                cat "$TEMP_CHANGELOG" >> "$PROJECT_ROOT/CHANGELOG.md"
                echo "" >> "$PROJECT_ROOT/CHANGELOG.md"
                tail -n +$INSERT_LINE "$PROJECT_ROOT/CHANGELOG.md.backup" >> "$PROJECT_ROOT/CHANGELOG.md"
            else
                # No next version, append at end of file
                # Find last line of Unreleased section content (skip empty lines at end)
                LAST_CONTENT_LINE=$(grep -n "^### " "$PROJECT_ROOT/CHANGELOG.md" | tail -1 | cut -d: -f1 || echo "")

                if [ -z "$LAST_CONTENT_LINE" ]; then
                    LAST_CONTENT_LINE=$UNRELEASED_LINE
                fi

                # Read until after Unreleased section, add new entry, then add rest
                # shellcheck disable=SC2086
                head -n $LAST_CONTENT_LINE "$PROJECT_ROOT/CHANGELOG.md.backup" > "$PROJECT_ROOT/CHANGELOG.md"

                # Add spacing and new entry
                # shellcheck disable=SC2129
                echo "" >> "$PROJECT_ROOT/CHANGELOG.md"
                echo "" >> "$PROJECT_ROOT/CHANGELOG.md"
                cat "$TEMP_CHANGELOG" >> "$PROJECT_ROOT/CHANGELOG.md"

                # Add remaining content if any
                TOTAL_LINES=$(wc -l < "$PROJECT_ROOT/CHANGELOG.md.backup" | tr -d ' ')
                if [ "$LAST_CONTENT_LINE" -lt "$TOTAL_LINES" ]; then
                    tail -n +$((LAST_CONTENT_LINE + 1)) "$PROJECT_ROOT/CHANGELOG.md.backup" >> "$PROJECT_ROOT/CHANGELOG.md"
                fi
            fi

            echo -e "${GREEN}✓ CHANGELOG.md updated${NC}"
        else
            echo -e "${YELLOW}⚠ No [Unreleased] section found, appending to end${NC}"
            echo "" >> "$PROJECT_ROOT/CHANGELOG.md"
            cat "$TEMP_CHANGELOG" >> "$PROJECT_ROOT/CHANGELOG.md"
            echo -e "${GREEN}✓ CHANGELOG.md updated${NC}"
        fi

        rm "$PROJECT_ROOT/CHANGELOG.md.backup"
        rm -f "$TEMP_CHANGELOG"
        CHANGELOG_UPDATED=true
    fi

    # Commit version and changelog changes (locally only, will push at end)
    echo -e "${BLUE}Step 1c: Committing version and changelog changes...${NC}"

    # Verify CHANGELOG.md has the new version
    if ! grep -q "## \[${VERSION_ARG}\]" "$PROJECT_ROOT/CHANGELOG.md"; then
        echo -e "${RED}✗ CHANGELOG.md does not contain entry for version ${VERSION_ARG}${NC}"
        exit 1
    fi

    git add "$PROJECT_ROOT/AeroSpaceBar.xcodeproj/project.pbxproj" "$PROJECT_ROOT/CHANGELOG.md"

    # Check if there are changes to commit
    if git diff --staged --quiet; then
        echo -e "${YELLOW}⚠ No changes to commit${NC}"
        VERSION_COMMITTED=false
    else
        git commit -m "chore :: bump version to $VERSION_ARG"
        echo -e "${GREEN}✓ Changes committed locally (will push after successful release)${NC}"
        VERSION_COMMITTED=true
    fi
    echo ""
else
    VERSION_COMMITTED=false
fi

# Resolve Sparkle's binary tools before preflight on clean CI runners.
if [ "$SKIP_APPCAST" = false ] && [ ! -f "$PROJECT_ROOT/build/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update" ] && ! command -v sign_update >/dev/null 2>&1; then
    RESOLVE_SUCCEEDED=false
    for attempt in 1 2 3; do
        echo -e "${BLUE}Resolving package dependencies for Sparkle signing tools (attempt $attempt/3)...${NC}"
        if xcodebuild \
            -project "$PROJECT_ROOT/AeroSpaceBar.xcodeproj" \
            -scheme AeroSpaceBar \
            -derivedDataPath "$PROJECT_ROOT/build" \
            -resolvePackageDependencies; then
            RESOLVE_SUCCEEDED=true
            break
        fi
        if [ "$attempt" -lt 3 ]; then
            sleep 15
        fi
    done
    if [ "$RESOLVE_SUCCEEDED" != true ]; then
        echo -e "${RED}✗ Failed to resolve Sparkle signing tools after 3 attempts${NC}" >&2
        exit 1
    fi
fi

# Step 2: Pre-flight checks
echo -e "${BLUE}Step 2: Running pre-flight checks...${NC}"
PREFLIGHT_ARGS=()
if [ "$AD_HOC" = true ]; then
    PREFLIGHT_ARGS+=(--ad-hoc)
fi
if [ "$SKIP_APPCAST" = true ]; then
    PREFLIGHT_ARGS+=(--skip-appcast)
fi
if [ "$SKIP_CASK" = true ]; then
    PREFLIGHT_ARGS+=(--skip-cask)
fi
if ! bash "$SCRIPT_DIR/preflight-check.sh" "${PREFLIGHT_ARGS[@]}"; then
    echo -e "${RED}✗ Pre-flight checks failed${NC}"
    exit 1
fi
echo ""

# Step 3: Get version information
echo -e "${BLUE}Step 3: Getting version information...${NC}"
VERSION=$(bash "$SCRIPT_DIR/version.sh" --version)
BUILD=$(bash "$SCRIPT_DIR/version.sh" --build)
echo -e "Version: ${GREEN}$VERSION${NC} (Build ${GREEN}$BUILD${NC})"
echo ""

# Step 4: Build the app
if [ "$SKIP_BUILD" = false ]; then
    echo -e "${BLUE}Step 4: Building AeroSpaceBar...${NC}"
    if ! bash "$SCRIPT_DIR/build.sh" --clean; then
        echo -e "${RED}✗ Build failed${NC}"
        exit 1
    fi
    echo ""
else
    echo -e "${YELLOW}Step 4: Skipping build (--skip-build)${NC}"
    echo ""
fi

# Determine app path
APP_PATH="$PROJECT_ROOT/build/Build/Products/Release/AeroSpaceBar.app"
if [ ! -d "$APP_PATH" ]; then
    echo -e "${RED}Error: App bundle not found at $APP_PATH${NC}"
    exit 1
fi

# Step 5: Code sign and notarize
if [ "$AD_HOC" = true ]; then
    echo -e "${BLUE}Step 5: Ad-hoc signing (--ad-hoc; notarization skipped)...${NC}"
    if bash "$SCRIPT_DIR/codesign-app.sh" --ad-hoc "$APP_PATH"; then
        echo -e "${GREEN}✓ App ad-hoc signed${NC}"
    else
        echo -e "${RED}✗ Ad-hoc signing failed${NC}"
        exit 1
    fi
elif [ "$SKIP_NOTARIZE" = false ]; then
    echo -e "${BLUE}Step 5: Signing and notarizing for distribution...${NC}"
    if ! bash "$SCRIPT_DIR/sign-and-notarize.sh" "$APP_PATH"; then
        echo -e "${RED}✗ Code signing/notarization failed${NC}"
        exit 1
    fi
    echo -e "${GREEN}✓ App signed and notarized${NC}"
else
    echo -e "${BLUE}Step 5: Signing with Developer ID (notarization skipped)...${NC}"
    if bash "$SCRIPT_DIR/codesign-app.sh" "$APP_PATH"; then
        echo -e "${GREEN}✓ App signed with Developer ID${NC}"
    else
        echo -e "${RED}✗ Signing with Developer ID failed${NC}"
        exit 1
    fi
fi

# Step 6: Create distribution packages (ZIP always for Sparkle/cask; optional DMG)
echo -e "${BLUE}Step 6a: Creating ZIP archive...${NC}"
ZIP_PATH="$PROJECT_ROOT/AeroSpaceBar-v${VERSION}.zip"
cd "$PROJECT_ROOT/build/Build/Products/Release"
ditto -c -k --keepParent "AeroSpaceBar.app" "$ZIP_PATH"
cd "$PROJECT_ROOT"
echo -e "${GREEN}✓ ZIP created: $ZIP_PATH${NC}"

DMG_PATH=""
if [ "$CREATE_DMG" = true ]; then
    echo -e "${BLUE}Step 6b: Creating DMG...${NC}"
    DMG_PATH="$PROJECT_ROOT/AeroSpaceBar-v${VERSION}.dmg"
    if ! bash "$SCRIPT_DIR/create-dmg.sh" "$APP_PATH" "$DMG_PATH"; then
        echo -e "${RED}✗ DMG creation failed${NC}"
        exit 1
    fi

    if [ "$AD_HOC" = true ]; then
        echo -e "${YELLOW}Step 6c: Skipping DMG Developer ID signing (--ad-hoc)${NC}"
    elif [ "$SKIP_NOTARIZE" = false ]; then
        echo -e "${BLUE}Step 6c: Signing and notarizing DMG for distribution...${NC}"
        if ! bash "$SCRIPT_DIR/sign-and-notarize.sh" "$DMG_PATH"; then
            echo -e "${RED}✗ DMG signing/notarization failed${NC}"
            exit 1
        fi
        echo -e "${GREEN}✓ DMG signed and notarized${NC}"
    else
        echo -e "${BLUE}Step 6c: Signing DMG with Developer ID (notarization skipped)...${NC}"
        if bash "$SCRIPT_DIR/codesign-app.sh" "$DMG_PATH"; then
            echo -e "${GREEN}✓ DMG signed with Developer ID${NC}"
        else
            echo -e "${RED}✗ DMG signing with Developer ID failed${NC}"
            exit 1
        fi
    fi
fi
echo ""

# Step 7: Update and verify appcast locally (before any tag/push/public release)
APPCAST_PATH="$PROJECT_ROOT/appcast.xml"
APPCAST_COMMITTED=false

if [ "$SKIP_APPCAST" = true ]; then
    echo -e "${YELLOW}Step 7: Skipping appcast update (--skip-appcast)${NC}"
else
    echo -e "${BLUE}Step 7a: Updating appcast.xml...${NC}"
    if ! bash "$SCRIPT_DIR/update-appcast.sh" "$VERSION" "$BUILD" "$ZIP_PATH" "$APPCAST_PATH"; then
        echo -e "${RED}✗ Failed to update appcast${NC}"
        exit 1
    fi

    echo -e "${BLUE}Step 7b: Verifying appcast.xml...${NC}"
    if ! bash "$SCRIPT_DIR/verify-appcast.sh" "$APPCAST_PATH"; then
        echo -e "${RED}✗ Appcast verification failed${NC}"
        exit 1
    fi

    echo -e "${BLUE}Step 7c: Committing appcast changes locally...${NC}"
    git add "$APPCAST_PATH"
    if git diff --staged --quiet; then
        echo -e "${YELLOW}⚠ No changes to commit in appcast${NC}"
    else
        git commit -m "Update appcast for v$VERSION"
        echo -e "${GREEN}✓ Appcast changes committed locally${NC}"
        APPCAST_COMMITTED=true
    fi
fi
echo ""

# Step 8: Update Homebrew cask formula locally (before pushing)
CASK_COMMITTED=false
if [ "$SKIP_CASK" = true ]; then
    echo -e "${YELLOW}Step 8: Skipping Homebrew cask update (--skip-cask)${NC}"
elif [ -d "$HOMEBREW_TAP_PATH" ]; then
    echo -e "${BLUE}Step 8: Updating Homebrew cask formula...${NC}"
    if ! bash "$SCRIPT_DIR/update-cask.sh" "$VERSION" "$ZIP_PATH" "$HOMEBREW_TAP_PATH"; then
        echo -e "${RED}✗ Failed to update cask formula${NC}"
        exit 1
    fi

    cd "$HOMEBREW_TAP_PATH"
    git checkout -B main
    git add Casks/aerospacebar.rb
    if git diff --staged --quiet; then
        echo -e "${YELLOW}⚠ No changes to commit in cask formula${NC}"
    else
        git commit -m "Update AeroSpaceBar to v$VERSION"
        echo -e "${GREEN}✓ Cask changes committed locally${NC}"
        CASK_COMMITTED=true
    fi
    cd "$PROJECT_ROOT"
else
    echo -e "${RED}✗ Homebrew-tap repository missing at $HOMEBREW_TAP_PATH (use --skip-cask to skip)${NC}"
    exit 1
fi
echo ""

# Step 9: Create local tag and push it to origin
echo -e "${BLUE}Step 9: Tagging and pushing tag to origin...${NC}"
if git rev-parse "v$VERSION" >/dev/null 2>&1; then
    echo -e "${YELLOW}⚠ Tag v$VERSION already exists locally${NC}"
else
    git tag -a "v$VERSION" -m "Release $VERSION"
    echo -e "${GREEN}✓ Created local tag v$VERSION${NC}"
fi

if ! git push origin "v$VERSION"; then
    echo -e "${RED}✗ Failed to push tag v$VERSION to origin${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Pushed tag v$VERSION to origin${NC}"
echo ""

# Step 10: Create draft GitHub release, upload assets, then publish
echo -e "${BLUE}Step 10: Creating draft GitHub release in $PUBLIC_REPO...${NC}"
RELEASE_NOTES=$(bash "$SCRIPT_DIR/changelog-to-html.sh" "$VERSION" 2>/dev/null || echo "Release $VERSION")

PUBLIC_GH_REPO_TOKEN=""
if PUBLIC_GH_REPO_TOKEN=$(security find-generic-password -s "AeroSpaceBar-github-token" -w 2>/dev/null); then
    :
elif PUBLIC_GH_REPO_TOKEN=$(security find-generic-password -s "PUBLIC_REPO_TOKEN" -w 2>/dev/null); then
    :
elif [ -n "${PUBLIC_REPO_TOKEN:-}" ]; then
    PUBLIC_GH_REPO_TOKEN="$PUBLIC_REPO_TOKEN"
elif [ -n "${GH_TOKEN:-}" ]; then
    PUBLIC_GH_REPO_TOKEN="$GH_TOKEN"
fi

if [ -z "${GH_TOKEN:-}" ] && [ -n "$PUBLIC_GH_REPO_TOKEN" ]; then
    export GH_TOKEN="$PUBLIC_GH_REPO_TOKEN"
fi

RELEASE_ARGS=(
    "v$VERSION"
    --repo "$PUBLIC_REPO"
    --title "v$VERSION"
    --notes "$RELEASE_NOTES"
    --draft
    "$ZIP_PATH"
)
if [ -n "$DMG_PATH" ] && [ -f "$DMG_PATH" ]; then
    RELEASE_ARGS+=("$DMG_PATH")
fi

if ! gh release create "${RELEASE_ARGS[@]}"; then
    echo -e "${RED}✗ Failed to create draft GitHub release${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Draft GitHub release created with assets${NC}"

if ! gh release edit "v$VERSION" --repo "$PUBLIC_REPO" --draft=false; then
    echo -e "${RED}✗ Failed to publish draft GitHub release v$VERSION${NC}"
    exit 1
fi
echo -e "${GREEN}✓ GitHub release v$VERSION published${NC}"

# Push the appcast only after its release assets are publicly available.
if ! git push origin develop; then
    echo -e "${RED}✗ Failed to push develop to origin${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Pushed develop to origin${NC}"
echo ""

# Step 11: Push cask changes to homebrew-tap repo
if [ "$CASK_COMMITTED" = true ]; then
    echo -e "${BLUE}Step 11: Pushing changes to homebrew-tap repo...${NC}"
    cd "$HOMEBREW_TAP_PATH"

    HOMEBREW_REMOTE_URL="https://${PUBLIC_GH_REPO_TOKEN}@github.com/${HOMEBREW_TAP_REPO}.git"

    if git push "$HOMEBREW_REMOTE_URL" main; then
        echo -e "${GREEN}✓ Cask formula pushed to homebrew-tap${NC}"
    else
        echo -e "${RED}✗ Failed to push cask changes to homebrew-tap${NC}"
        echo -e "${YELLOW}  You may need to push manually: cd $HOMEBREW_TAP_PATH && git push origin main${NC}"
        exit 1
    fi

    cd "$PROJECT_ROOT"
fi

echo ""

# Summary
echo -e "${BOLD}${GREEN}========================================${NC}"
echo -e "${BOLD}${GREEN}Release Complete!${NC}"
echo -e "${BOLD}${GREEN}========================================${NC}"
echo ""
echo -e "${GREEN}Version:${NC} $VERSION"
echo -e "${GREEN}Release URL:${NC} https://github.com/$PUBLIC_REPO/releases/tag/v$VERSION"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo -e "  1. Verify the release at: ${BLUE}https://github.com/$PUBLIC_REPO/releases/tag/v$VERSION${NC}"
echo -e "  2. Test the update from within the app"
echo -e "  3. Monitor Sparkle update feed: ${BLUE}$PROJECT_ROOT/appcast.xml${NC}"
echo ""
