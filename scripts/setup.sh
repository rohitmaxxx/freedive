#!/bin/sh
# One-time developer setup for Freedive: the Python brain in .venv with dev
# tools, and (if rustup is present) the pinned Rust toolchain. Safe to re-run.
# The macOS app itself: `make app` (needs the Command Line Tools).
set -eu
cd "$(dirname "$0")/.."
echo "== Python brain (.venv)"
make venv
.venv/bin/freedive --version
if command -v rustup >/dev/null 2>&1 || [ -x /opt/homebrew/opt/rustup/bin/rustup ]; then
  RUSTUP="$(command -v rustup || echo /opt/homebrew/opt/rustup/bin/rustup)"
  echo "== Rust toolchain 1.98.1 (clients/)"
  "$RUSTUP" toolchain install 1.98.1 --profile minimal -c clippy,rustfmt --no-self-update
else
  echo "== Rust: rustup not found; the Windows/Linux clients need it (brew install rustup)"
fi
if [ "$(uname -s)" = Darwin ]; then
  echo "== Swift: $(swift --version 2>&1 | head -1)"
  echo "   build the app with: make app   (or: swift build --package-path app)"
fi
[ -f .env ] || echo "== Optional: cp .env.example .env and fill only the provider keys you use"
echo "Setup done. Next: scripts/dev.sh (run the brain) or scripts/test.sh (run the tests)."
