---
name: bug-fixing
description: Procedure for fixing a Freedive bug - reproduce it offline with a failing regression test first, find the root cause, make the smallest fix, then run the affected Python, Swift or Rust suites and parity checks. Use when something is broken, a test fails, a user reports wrong behaviour, or an issue needs a fix.
---

# Bug fixing

Rules: `constitution/05-testing-requirements.md` (5.4 regression test for every bug), `01-core-principles.md` (1.4 fail
closed), `09-ai-agent-rules.md` (9.9 honest failure).

## Procedure

1. **Pin down the symptom.** Expected vs actual, platform (macOS app, CLI, Windows/Linux client), mode (dry-run,
   guide, background, drive), provider. Note an upstream issue number if the report cites `#NNN` (those refer to the
   upstream tracker, see `NOTICE.md`).
2. **Locate.** `grep -rn` for the message, flag or symbol; read the module and its tests. Use the maps in
   `docs/architecture/backend-architecture.md`, `frontend-architecture.md`, `clients-architecture.md`.
3. **Reproduce offline with a failing test** before changing code:
   - Brain: a new test in the matching `tests/test_*.py` using `providers/fake.py`, `decide/fake.py`,
     `httpx.MockTransport`, `tests/brain_host.py`, synthetic frames. Run
     `.venv/bin/python -m pytest tests/test_x.py::test_name -q` and see it fail.
   - Swift: a `@Test` in the matching `app/Tests/...Tests.swift`; `app/scripts/test.sh --filter <Suite>`.
   - Rust: a test in the crate's `tests/`; `cargo test --locked --manifest-path clients/Cargo.toml -p <crate>`.
4. **Find the root cause**, not the nearest symptom. Check whether the same logic exists in another language
   (Python gate vs `clients/brain/gate/`, `commands.py` vs `clients/brain/lines/`, `config.check_base_url` vs
   `KeyCheck.swift`) and has the same bug.
5. **Fix minimally.** Do not refactor alongside. A fix MUST NOT make the gate laxer, change a safety default, or remove
   a feature. If the "fix" seems to need that, stop and ask.
6. **Safety bugs** (something acted, sent or leaked when it should not): fix in Python first; regenerate or update the
   parity fixture deliberately; run `make test-gate-parity`; list newly stricter Python cases in
   `clients/brain/gate/tests/pending_rust.json` with the PR reference; run the `security-audit` skill.
7. **Verify.** The new test passes; then:
   ```bash
   .venv/bin/python -m pytest -q                 # brain changes
   app/scripts/test.sh                           # app changes
   make test-clients                             # clients changes
   make test-protocol                            # wire changes
   make test-gate-parity && make test-lines-parity   # gate or parser changes
   scripts/validate.sh
   ```
8. **Document** if behaviour users see changed (feature inventory, release notes draft, security docs).
9. **Report**: root cause in one sentence, the fix, the regression test name, commands run with counts, and anything
   unverified (other platforms).

## Checklist

- [ ] Failing test written and seen failing before the fix
- [ ] Root cause stated; sibling implementations checked
- [ ] Fix is minimal; no test weakened, skipped or deleted
- [ ] Safety not weaker; parity kept
- [ ] Suites run and counts quoted

## Definition of done

The regression test fails without the fix and passes with it; the affected suites pass; parity and protocol checks
pass where relevant; the report names the root cause and lists unverified platforms.
