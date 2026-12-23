#!/usr/bin/env bash
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

QUICK=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --quick|-q)
      QUICK=1
      shift
      ;;
    --help|-h)
      echo "Usage: ./init.sh [--quick]"
      echo "  --quick, -q           Format + lint only; skip build and unit tests"
      echo "  --help, -h            Show this help"
      echo "Full verification: format + lint + platform builds + focused unit tests"
      echo "Set IPHONE_DEST or IPAD_DEST to override the corresponding xcodebuild simulator destination."
      exit 0
      ;;
    *)
      echo "Unknown option: $1 (use --help)" >&2
      exit 2
      ;;
  esac
done

run_check() {
  echo "RUN  $*"
  if "$@"; then
    echo "PASS $*"
  else
    local status=$?
    echo "FAIL $* (exit $status)" >&2
    return "$status"
  fi
}

require_tool() {
  if ! command -v "$1" >/dev/null; then
    echo "Required tool missing: $1; run bash scripts/setup.sh" >&2
    return 1
  fi
}

swiftformat_version=$(< scripts/swiftformat.version)
swiftformat_bin=swiftformat
if [ -x .tools/swiftformat ]; then
  swiftformat_bin=.tools/swiftformat
fi
run_check require_tool "$swiftformat_bin"
installed_version=$("$swiftformat_bin" --version)
if [ "$installed_version" != "$swiftformat_version" ]; then
  echo "SwiftFormat $swiftformat_version required; found $installed_version. Run bash scripts/setup.sh." >&2
  exit 1
fi
run_check "$swiftformat_bin" --lint apps --verbose

run_check require_tool swiftlint
run_check swiftlint lint --strict apps

if [ "$QUICK" -eq 1 ]; then
  echo "SKIP build and unit tests (--quick)"
  echo "=== Quick verification passed (format + lint only) ==="
  exit 0
fi

verify_pi_mobile_bundle() {
  local dist_dir="engines/pi-mobile/dist"
  if [ ! -f "$dist_dir/engine.js" ] || [ ! -f "$dist_dir/index.html" ] || [ ! -f "$dist_dir/quickjs.wasm" ]; then
    echo "Missing prebuilt pi-mobile bundle in $dist_dir; run: cd engines/pi-mobile && npm ci && npm run build" >&2
    return 1
  fi
  if grep -Eq 'from[[:space:]]+["'\'']node:|["'\'']node:(fs|fs/promises|os|http|https|net|tls|child_process|crypto|path|util)["'\'']|\bimportNodeModule\b|esbuild-wasm|pi-coding-agent|pi-tui|pi-mcp' "$dist_dir/engine.js"; then
    echo "Forbidden Node built-in or excluded package detected in $dist_dir/engine.js" >&2
    return 1
  fi
  if ! command -v npm >/dev/null; then
    echo "Required tool missing for full LearnBook verification: npm (Node >=22.19.0)" >&2
    return 1
  fi
  if [ ! -d "engines/pi-mobile/node_modules" ]; then
    echo "Missing engines/pi-mobile/node_modules; run: cd engines/pi-mobile && npm ci && npm run build" >&2
    return 1
  fi
  (cd engines/pi-mobile && npm run typecheck && npm test)
}

IPHONE_DEST=${IPHONE_DEST:-platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5}
IPAD_DEST=${IPAD_DEST:-platform=iOS Simulator,name=iPad,OS=26.2}

run_check verify_pi_mobile_bundle
run_check xcodebuild build -project apps/LearnBook.xcodeproj -scheme LearnBook \
  -destination "$IPHONE_DEST" -quiet
run_check xcodebuild build -project apps/LearnBook.xcodeproj -scheme LearnBook \
  -destination "$IPAD_DEST" -quiet
run_check xcodebuild build -project apps/LearnBook.xcodeproj -scheme LearnBook \
  -destination "platform=macOS" CODE_SIGNING_ALLOWED=NO -quiet
run_check xcodebuild test -project apps/LearnBook.xcodeproj -scheme LearnBook \
  -destination "$IPHONE_DEST" \
  -only-testing:LearnBookTests -parallel-testing-enabled NO -quiet

echo "=== Verification passed (LearnBook) ==="
