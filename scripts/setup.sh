#!/usr/bin/env bash
set -e

# setup.sh — Install Swift lint/format tools and configure git hooks for LearnBook
# Idempotent: safe to run multiple times.

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

case "${1:-}" in
    "" | --tools-only) ;;
    *) echo "Usage: bash scripts/setup.sh [--tools-only]" >&2; exit 2 ;;
esac

echo -e "${BLUE}==> LearnBook setup: SwiftLint + SwiftFormat${NC}"

# Check Homebrew
if ! command -v brew >/dev/null 2>&1; then
    echo -e "${RED}Homebrew not found. Install from https://brew.sh then re-run this script.${NC}"
    exit 1
fi
echo -e "${GREEN}  brew found: $(brew --version | head -n1)${NC}"

# Install swiftlint if missing
if ! command -v swiftlint >/dev/null 2>&1; then
    echo -e "${YELLOW}  swiftlint not found — installing via brew...${NC}"
    brew install swiftlint
else
    echo -e "${GREEN}  swiftlint found: $(swiftlint version)${NC}"
fi

version=$(< scripts/swiftformat.version)
formatter=".tools/swiftformat"
if [ ! -x "$formatter" ] || [ "$("$formatter" --version)" != "$version" ]; then
    mkdir -p .tools
    (
        download=$(mktemp -d)
        trap 'rm -f "$download/swiftformat.zip" "$download/swiftformat"; rmdir "$download"' EXIT
        cd "$download"
        curl -fsSL --retry 3 "https://github.com/nicklockwood/SwiftFormat/releases/download/$version/swiftformat.zip" \
            -o swiftformat.zip
        printf '%s  swiftformat.zip\n' '7cb1cb1fae04932047c7015441c543848e8e60e1572d808d080e0a1f1661114a' \
            | shasum -a 256 -c -
        unzip -q swiftformat.zip swiftformat
        [ "$(./swiftformat --version)" = "$version" ]
        install -m 755 swiftformat "$REPO_ROOT/$formatter"
    )
fi
printf '  SwiftFormat %s: %s\n' "$version" "$formatter"

if [ "${1:-}" = --tools-only ]; then
    exit 0
fi

# Configure git hooks path
echo -e "${BLUE}==> Configuring git hooks...${NC}"
git config --local core.hooksPath .githooks
chmod +x .githooks/pre-commit
echo -e "${GREEN}  git config core.hooksPath = $(git config --get core.hooksPath)${NC}"
ls -l .githooks/pre-commit | awk '{print "  hook:", $1, $9}'

echo ""
echo -e "${GREEN}Setup complete!${NC}"
echo -e "  ${YELLOW}.tools/swiftformat apps${NC} — format app and test Swift files"
echo -e "  ${YELLOW}./init.sh --quick${NC} — check Swift format and strict lint (CI/pre-commit)"
echo ""
echo -e "Pre-commit hook is active at ${BLUE}.githooks/pre-commit${NC} and will run on git commit."
