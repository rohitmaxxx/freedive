#!/bin/sh
# Run Freedive's test suites. Offline: no network, no real screen or input.
#   scripts/test.sh            Python + Swift (macOS) + Rust (if cargo is available)
#   scripts/test.sh python|swift|rust|protocol
set -eu
cd "$(dirname "$0")/.."
[ -x .venv/bin/python ] || make venv
PATH="/opt/homebrew/opt/rustup/bin:$PATH"
py() { .venv/bin/python -m pytest -p no:cacheprovider -q; }
sw() { if [ "$(uname -s)" = Darwin ]; then app/scripts/test.sh; else echo "swift: macOS only, skipped"; fi; }
rs() {
  if command -v cargo >/dev/null 2>&1; then
    FREEDIVE_PYTHON="$PWD/.venv/bin/python" RUSTUP_TOOLCHAIN=1.98.1 cargo test --locked --manifest-path clients/Cargo.toml
  else echo "rust: cargo not found, skipped (scripts/setup.sh)"; fi
}
case "${1:-all}" in
  python) py ;; swift) sw ;; rust) rs ;; protocol) make test-protocol ;;
  all) py; sw; rs ;;
  *) echo "usage: scripts/test.sh [python|swift|rust|protocol]" >&2; exit 2 ;;
esac
