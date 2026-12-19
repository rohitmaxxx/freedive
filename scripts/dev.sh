#!/bin/sh
# Start Freedive for development.
#   scripts/dev.sh            the brain on ws://127.0.0.1:8765 with the scripted demo model (no key)
#   scripts/dev.sh brain ARGS the brain with your own flags, e.g. --provider openai:MODEL
#   scripts/dev.sh app        build and open the macOS app (it starts its own brain)
#   scripts/dev.sh demo       a scripted dry run in the terminal, no key, no network
set -eu
cd "$(dirname "$0")/.."
[ -x .venv/bin/python ] || make venv
case "${1:-demo-brain}" in
  demo-brain) exec .venv/bin/freedive serve --provider fake:demo --decider local ;;
  brain) shift; exec .venv/bin/freedive serve "$@" ;;
  app) make app-debug && open app/build/Freedive.app ;;
  demo) exec make demo ;;
  *) echo "usage: scripts/dev.sh [brain ARGS|app|demo]" >&2; exit 2 ;;
esac
