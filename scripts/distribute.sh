#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

if [[ "${1:-}" == -h || "${1:-}" == --help ]]; then
  cat <<'EOF'
Usage: ./scripts/distribute.sh [fastlane options...]

Build LearnBook's Release IPA and upload it to Diawi.
Requires DIAWI_TOKEN (environment or local .env).

Options:
  export_method:ad-hoc
  output_name:learnbook-prerelease.ipa
  path:build/ios/LearnBook/app-release.ipa  Skip build and upload an existing IPA.

Relative IPA paths are resolved from the repository root.
EOF
  exit 0
fi

for arg in "$@"; do
  case "$arg" in
    app:*)
      echo "Omit the app selector '$arg'." >&2
      exit 2
      ;;
  esac
done

if ! command -v bundle >/dev/null 2>&1; then
  echo "bundler not found; install Ruby with Bundler (gem install bundler)." >&2
  exit 1
fi

# Keep gems inside the repo so Bundler never writes to system gem directories.
export BUNDLE_PATH="${BUNDLE_PATH:-$REPO_ROOT/vendor/bundle}"
export BUNDLE_GEMFILE="$REPO_ROOT/Gemfile"

if ! bundle check >/dev/null 2>&1; then
  echo "Installing Fastlane gems with Bundler (bundle install)..." >&2
  bundle install
fi

exec bundle exec fastlane ios distribute "$@"
