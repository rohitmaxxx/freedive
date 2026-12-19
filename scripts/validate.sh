#!/bin/sh
# Fast local gate before a commit: brand consistency, docs links, Python lint
# (ruff, if installed by `make tools`), byte-compile, and the protocol schema test.
#   scripts/validate.sh           quick checks (about a minute)
#   scripts/validate.sh --full    the quick checks, then every test suite (scripts/test.sh)
# The complete merge gate stays `make ci`.
set -eu
cd "$(dirname "$0")/.."
PY=.venv/bin/python
[ -x "$PY" ] || make venv
fail=0
step() { echo "== $1"; shift; "$@" || fail=1; }
step "brand" python3 scripts/check_brand.py
step "docs links" python3 scripts/check_docs.py
step "python compiles" "$PY" -m compileall -q src tests scripts
if [ -x .tools/venv/bin/ruff ]; then
  step "ruff" .tools/venv/bin/ruff check .
elif command -v ruff >/dev/null 2>&1; then
  step "ruff" ruff check .
else
  echo "== ruff: not installed (make tools), skipped"
fi
step "protocol schema" "$PY" -m pytest -p no:cacheprovider -q tests/test_protocol_spec.py
if [ "${1:-}" = "--full" ]; then step "all tests" scripts/test.sh; fi
if [ "$fail" -ne 0 ]; then echo "validate: FAILED"; exit 1; fi
echo "validate: ok"
