---
name: testing
description: How to write and run Freedive's offline tests - pytest for the brain with fakes and httpx.MockTransport, swift-testing via app/scripts/test.sh, cargo tests for the Rust clients, protocol and Python/Rust parity checks, the coverage floor, and what must run before claiming done. Use when adding tests, choosing which suites to run for a change, debugging a failing test, or verifying a change.
---

# Testing

Rules: `constitution/05-testing-requirements.md`, `.claude/rules/testing.md`.

## Which command for which change

| You changed | Run first | Then |
|---|---|---|
| a brain module | `.venv/bin/python -m pytest tests/test_<area>.py -q` | `.venv/bin/python -m pytest -q` (5,256 tests, ~10 min) |
| `safety/gate.py` | `tests/test_gate_*.py` | `make test-gate-parity` |
| `commands.py` | `tests/test_commands.py`, `tests/test_lines_parity_fixture.py` | `make test-lines-parity` |
| protocol or wire types | `.venv/bin/python -m pytest tests/test_protocol_spec.py -q` | `make test-protocol` |
| Swift code | `app/scripts/test.sh --filter <Suite or file name>` | `app/scripts/test.sh` |
| Rust code | `cargo test --locked --manifest-path clients/Cargo.toml -p <crate>` | `make test-clients` |
| anything | `scripts/validate.sh` | `make ci` before merge |

Crates: `freedive-protocol`, `freedive-client-core`, `freedive-windows`, `freedive-linux`, `freedive-gate`,
`freedive-lines`, `freedive-pycompat`. If `cargo` is missing, `scripts/setup.sh` installs the pinned toolchain via rustup
(say so in the report rather than skipping silently).

## Writing a test

1. **Find the neighbour.** Put the test in the existing file for the area (`tests/test_<module>.py`,
   `app/Tests/<Target>Tests/<Thing>Tests.swift`, `clients/<crate>/tests/*.rs`). Copy its fixtures and helpers
   (`tests/brain_host.py`, `tests/ws_test_server.py`, `tests/fake_github.py`, `tests/codex_stub.py`, `tests/coarse_clock.py`).
2. **Stay offline:**
   - planner: `fake:` provider (`src/freedive/providers/fake.py`); decider: `decide/fake.py` or `local`;
   - HTTP: `httpx.MockTransport`; WebSocket: loopback server on `127.0.0.1`;
   - screen: synthetic frames; input: fake backends / dispatchers; never real capture or posting;
   - Keychain: Swift tests run with `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests` (set by `app/scripts/test.sh`);
   - files: `tmp_path`, never `~/.freedive`.
3. **Name it for the behaviour** (`test_codex_gets_a_trimmed_environment_and_no_api_keys`). Swift: `@Test func
   skipIsNeverOfferedOnTheDisclosureOrPermissions()`; group with `@Suite struct XTests` where neighbours do.
4. **Assert the safety outcome** where relevant: verdict action and reason, wire outcome (`block`), mode stays
   `dry-run`, nothing posted.
5. **Regression tests** for bugs must fail before the fix. Run it once against the unfixed code.
6. **Windows-only failures:** add to `WINDOWS_KNOWN_FAILURES` in `tests/conftest.py` with reason, never skip the job.
7. **Determinism:** fixed seeds, fake clocks, no real sleeps beyond milliseconds, no order dependence.

## Coverage

`make ci-python` runs `coverage run -m pytest` and fails under `COV_FLOOR` (80.11, macOS only) from the `Makefile`.
The floor is raised when coverage rises, never lowered.

## Reporting

Quote the summary lines, for example `3612 passed, 21 skipped in 598.31s` or
`Test run with 6 tests in 0 suites passed`. List suites not run and why. Name pre-existing failures separately.

## Checklist

- [ ] Tests offline, deterministic, in the right file
- [ ] Happy path, failure path and safety interaction covered
- [ ] Bug fix has a regression test seen failing first
- [ ] No test deleted, loosened, skipped or xfailed to pass
- [ ] Correct suites run; counts quoted

## Definition of done

The targeted tests and the full suite of every touched language ran and passed in this session, parity/protocol checks
ran where applicable, and the report lists counts and anything unverified.
