---
paths:
  - "tests/**"
  - "app/Tests/**"
  - "clients/**/tests/**"
---

# Testing rules

Full text: [constitution/05-testing-requirements.md](../../constitution/05-testing-requirements.md). Procedure: the
`testing` skill.

1. Offline only: no network, real screen or real input. Use `providers/fake.py`, `decide/fake.py`,
   `httpx.MockTransport`, synthetic frames, `tests/fake_github.py`, `tests/codex_stub.py`, loopback test servers. (5.1)
2. Never touch real user state: Swift tests use `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests` (set by
   `app/scripts/test.sh`); files under `tmp_path`; no real keys. (5.2)
3. Every bug fix adds a regression test that fails before the fix. (5.4)
4. Never delete, loosen, skip or xfail a test to get a pass. Windows-only failures go in `WINDOWS_KNOWN_FAILURES` in
   `tests/conftest.py` with a reason. (5.8)
5. Parity fixtures (`clients/brain/*/tests/fixtures/*.json`) pass in Python and Rust; a fixture change is a behaviour
   change and gets a security review. (5.7)
6. Swift tests use swift-testing and run through `app/scripts/test.sh` (`--filter <Suite or file>`), never plain
   `swift test`. (3.9)
7. Rust tests run with `--locked` and the pinned toolchain: `cargo test --locked --manifest-path clients/Cargo.toml -p <crate>`. (3.11)
8. Name tests for the behaviour they prove; keep them deterministic (fixed seeds, `tests/coarse_clock.py`). (3.17, 5.12)
9. Coverage floor: `COV_FLOOR` in the `Makefile`, raised only. (5.6)
10. Report real counts from this session; list what did not run. (5.10)
