# 05 Testing Requirements

## Suites

| Part | Command | Notes |
|---|---|---|
| Python brain | `.venv/bin/python -m pytest -q` (or `make test-python`) | 5,256 tests, offline, about 10 min; one file: `.venv/bin/python -m pytest tests/test_x.py -q` |
| Swift app | `app/scripts/test.sh` (or `make test-swift`) | swift-testing; one suite or file: `app/scripts/test.sh --filter ProtocolSpecTests` |
| Rust clients | `make test-clients` | pinned toolchain 1.98.1; one crate: `cargo test --locked --manifest-path clients/Cargo.toml -p freedive-gate` |
| Protocol | `make test-protocol` | brain, Swift and both Rust spec tests against the schema |
| Gate parity | `make test-gate-parity` | Python fixture check, Rust gate tests, release-mode backtracking guard |
| Line parser parity | `make test-lines-parity` | Python fixture check, `freedive-pycompat` and `freedive-lines` |
| Everything locally | `scripts/test.sh` | Python + Swift (macOS) + Rust (if cargo is present) |
| Merge gate | `make ci` | lint, schema, Python with coverage floor, Rust, Swift, security |

## Rules

5.1 Tests MUST be offline: no network, no real screen capture, no real input. Use `providers/fake.py`,
    `decide/fake.py`, `httpx.MockTransport`, synthetic frames, `tests/fake_github.py` for the updater,
    `tests/codex_stub.py` for Codex, and loopback-only test servers (`tests/ws_test_server.py`).

5.2 Tests MUST NOT touch the user's real state: no real Keychain items (Swift tests run with
    `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests`), no writes to `~/.freedive` or `~/Library/...` outside a temp dir,
    no real API keys. Python temp files go under `--basetemp .scratch/pytest-tmp` in CI targets.

5.3 Opt-in tests that need a real Mac, display or OS permission (see `docs/development/macos-app.md`, "Opt-in tests")
    MUST stay skipped by default and say how to enable them.

5.4 **Every bug fix MUST add a regression test** that fails before the fix and passes after it. Name it for the
    behaviour (`test_refused_turns_stop_1226.py` style is fine when an issue number helps).

5.5 Every behaviour change MUST add or update tests in the same change. A new feature needs tests for the happy path,
    the refusal or failure path, and the safety interaction (does it ask, deny, or stay dry-run).

5.6 **Coverage floor.** Brain line coverage on macOS MUST stay at or above `COV_FLOOR` in the `Makefile` (80.11 today;
    `COV_FAIL_UNDER` applies it on Darwin). The floor MUST only be raised, never lowered.

5.7 **Parity fixtures** (`clients/brain/gate/tests/fixtures/*.json`, `clients/brain/lines/tests/fixtures/*.json`)
    MUST keep passing in both Python (`tests/test_gate_parity_fixture.py`, `tests/test_lines_parity_fixture.py`) and
    Rust (`clients/brain/gate/tests/parity.rs`, `clients/brain/lines/tests/parity.rs`). A fixture change is a
    behaviour change and needs a `security-reviewer` pass. The tests refer to a `make parity-fixtures` generator that
    is not in this `Makefile`; until one is added, regenerate deliberately and say how in the PR.

5.8 A test that cannot pass on Windows yet MUST be skipped by name in `tests/conftest.py`
    (`WINDOWS_KNOWN_FAILURES`) with its reason, never by skipping the job. Tests MUST NOT be deleted, weakened or
    marked skip/xfail to make a change pass.

5.9 **Before claiming done**, run at least:
    - the tests for the files you changed (single file or `--filter`), then
    - the suite of every language you touched (`.venv/bin/python -m pytest -q`, `app/scripts/test.sh`, `make test-clients`),
    - `make test-protocol` if anything in `protocol/` or a wire type changed,
    - `make test-gate-parity` / `make test-lines-parity` if `safety/gate.py` or `commands.py` changed,
    - `scripts/validate.sh` for every change, and `make ci` before a merge.

5.10 Reports MUST quote real results (for example "3612 passed, 14 skipped") and list what was not run and why.
     A test MUST NOT be described as passing unless it ran in this change. Pre-existing failures MUST be reported, not
     hidden or fixed by weakening the test.

5.11 UI changes MUST be looked at, not only built: render with
     `app/.build/debug/FreediveApp --render-onboarding /tmp/out` (onboarding) or `--shot NAME`, and run
     `app/scripts/test.sh --filter OnboardingAccessibility` ([06](06-ui-ux-principles.md)).

5.12 Tests SHOULD be deterministic: fixed seeds, fake clocks (`tests/coarse_clock.py`), no sleeps longer than needed,
     no ordering dependence.

## How this is checked

`make ci-python` (all tests plus the coverage floor); `make ci-rust`; `make ci-swift`; `make test-protocol`;
`make test-gate-parity`; CI jobs `python`, `rust`, `swift`, `schema` in `.github/workflows/ci.yml`; the `qa-engineer`
subagent and the `testing` skill; the PR template's "How it was tested" section.
