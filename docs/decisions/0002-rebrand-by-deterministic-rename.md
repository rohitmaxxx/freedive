# ADR 0002: Rebrand by a deterministic, case-preserving rename

- **Status:** Accepted
- **Date:** 2026-12-19

## Context
The brand word appeared about 8,000 times in 593 files and 328 paths: Python package and CLI, Swift targets, Rust
crates, about 120 `*_` environment variables, the bundle ID, Keychain service names, protocol strings (the
owner-proof HMAC labels, the probe path, MCP tool names), fixtures shared by Python and Rust, the website and
the installers. A partial rename breaks the app↔brain handshake and the Python↔Rust parity fixtures.

## Decision
One tool, [scripts/rebrand/rebrand.py](../../scripts/rebrand/rebrand.py), applied once to the whole tree:
- It maps letters one to one with the same case pattern (`freefall`→`freedive`, `Freefall`→`Freedive`,
  `FREEFALL`→`FREEDIVE`, mixed-case test inputs keep their shape). **Both words have 8 letters**, so offsets,
  column alignment and fixture chunk lengths do not move.
- It sees through obfuscation: quotes or backslashes between letters (`fr''eefall`, used by the safety-gate
  tests) are kept and the letters are mapped.
- Streamed sessions in `lines_cases.json` are rebranded across chunk boundaries (join, map, cut at the same offsets).
- It rewrites upstream URLs: the repo becomes `rohitmaxxx/freedive`, Pages becomes `rohitmaxxx.github.io/freedive`, and
  upstream's own domain is mapped to the Pages site, **never** to a lookalike domain nobody here owns.
- Paths are moved with `git mv`. Binary files, `LICENSE`, `NOTICE.md` and the tool itself are skipped.

Identity changes that come with it: the bundle ID is `ai.freedive.app` (so the app has its own Keychain items and
macOS permission grants), the data dirs are `~/Library/Application Support/Freedive` and `~/.freedive`, and the
MSI has **new GUIDs** for `UpgradeCode` and its components, so Windows never treats Freedive as an upgrade of Freefall.

## Alternatives
- *Rename only user-facing strings:* leaves `FREEFALL_*` variables, crate and module names. That is confusing, and it
  collides with an installed Freefall (same Keychain service, same ports file, same UserDefaults). Rejected.
- *Migrate Freefall users' settings (e.g. `seeFreefall` → `seeFreedive`):* not needed for a new product, and it
  would read another app's data. Rejected.

## Consequences
Freedive and Freefall can be installed side by side without sharing keys, permissions or settings. The tests
prove the rename. Python collects 5,256 tests both before and after. Four tests failed after the first pass
(split and obfuscated words), which led to the obfuscation and chunk rules above. The parity fixture generator
lives in upstream's private repo; we patch fixtures with the same-length rule instead of regenerating them.

## Security implications
The obfuscated self-launch checks (`starts another Freedive agent with its checks off`) still deny, in Python
and in the Rust parity port. The owner-proof labels are renamed identically in Python, Swift and Rust.
The domain rule prevents `curl … | sh` from pointing at an unowned domain.
