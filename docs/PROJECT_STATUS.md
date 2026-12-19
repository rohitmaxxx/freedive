# Project status

_Updated 2026-12-19._ Freedive is a complete, independently branded copy of Freefall v0.3.0 with a new design and an
AI-native engineering setup. It is **not published yet**: no GitHub repository, release, update key or signing exists
for Freedive.

## At a glance

| Area | State | Evidence |
|---|---|---|
| Functional parity | Same code paths, renamed; no feature removed | [feature-parity-report.md](features/feature-parity-report.md) |
| Python brain | All tests pass (see the report for counts) | `.venv/bin/python -m pytest -q` |
| macOS app | All 702 Swift tests pass; two timing-sensitive tests can flake under heavy machine load | `app/scripts/test.sh` |
| Rust clients | 334 passed, 0 failed, 1 ignored, the same as the baseline; Windows and Linux type checks pass; clippy `-D warnings` clean on macOS and the Windows target | `scripts/test.sh rust`, `make check-windows`, `make check-linux` |
| Lint | ruff check, ruff format, cargo fmt pass; leak and conflict scans pass | `make ci-style`, `make ci-leaks`, `make ci-conflicts` |
| Branding | No upstream name outside attribution | `python3 scripts/check_brand.py` |
| Design | "Depth" identity; WCAG checks pass | [design/design-system.md](design/design-system.md) |
| Docs | Architecture, security, API, features, ADRs, specs (32) | [README.md](README.md) |

## What is not verified

- Anything that needs real credentials or hosted services: live provider calls, ChatGPT sign-in, Gemini Live.
  These are proven only through offline fakes.
- Real-hardware paths: Windows input, Wayland/PipeWire capture, notarized first launch, signed update install
  (backlog TEST-01).
- `make ci-security` (gitleaks, pip-audit, cargo-deny, actionlint, zizmor)
  were not run locally; CI runs them.
- `make demo` with real screen capture: the development terminal has no Screen Recording permission. The
  simulated-desktop end-to-end run passed.

## Next steps (in order)

1. REL-01: create `rohitmaxxx/freedive`, push, enable Pages from `docs/`, protect `main`.
2. SEC-01: Freedive's offline Ed25519 update key and the manifest-signing tooling (specs/planned/026, 027).
3. SEC-02 … SEC-08: the inherited security items in [../tasks/backlog.md](../tasks/backlog.md).
4. REL-02/03: Apple notarization and Windows code signing, or document ad-hoc builds.
