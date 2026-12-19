---
name: refactoring
description: Procedure for behaviour-preserving refactors in Freedive - characterize current behaviour with tests first, change structure in small steps, keep every public contract, safety verdict and Python/Rust parity identical, and prove it with the same tests before and after. Use when restructuring, renaming internals, splitting modules, removing duplication or moving code between Swift targets or brain packages.
---

# Refactoring

A refactor changes structure, not behaviour. If behaviour changes, it is a feature or a fix: use those skills.
Rules: `constitution/01-core-principles.md` (1.2, 1.3, 1.5), `02-architecture-principles.md`, `05-testing-requirements.md`.

## Procedure

1. **State the goal** (what gets simpler) and the boundary (which files). Rewrites or cross-part moves need a spec and
   an `architect` review first.
2. **Baseline.** Run and record the suites covering the area before touching code:
   ```bash
   .venv/bin/python -m pytest tests/test_<area>.py -q
   app/scripts/test.sh --filter <Suite>
   cargo test --locked --manifest-path clients/Cargo.toml -p <crate>
   ```
   If a suite already fails, record it; do not refactor on top of an unknown failure without saying so.
3. **Characterize** untested behaviour you are about to move: add tests that pin current outputs (verdicts and reasons,
   wire frames, CLI output, rendered layout) and pass on the old code.
4. **List what must not change:** public functions used across packages, wire fields, CLI flags and output, MCP tool
   names and results, `Config` fields, file formats, UserDefaults/Keychain keys, gate verdict text, Swift public API
   used by tests, Rust crate APIs, parity fixture outputs.
5. **Move in small steps**, running the targeted tests after each. Prefer moving code over rewriting it. Keep
   `FreediveCore` free of AppKit/SwiftUI and the brain's layering intact; do not introduce new dependencies.
6. **Safety code** (`safety/`, `commands.py`, `clients/brain/`, `InputTap.swift`, `Safety.swift`): every verdict and
   reason string must stay byte-identical; run `make test-gate-parity` and `make test-lines-parity`; get a
   `security-reviewer` pass.
7. **Do not** delete "unused" features, flags, settings or fields as part of a refactor; that needs authorization and an ADR.
8. **Verify** with the same commands as the baseline plus the full suites of every touched language, `make test-protocol`
   if any wire type moved, and `scripts/validate.sh`. Compare counts with the baseline (same or more tests, same passes).
9. **Docs:** update module maps (`docs/architecture/*.md`) and any path cited in docs or `sensitive-operations.md`.

## Checklist

- [ ] Baseline recorded before the change
- [ ] Characterization tests added for moved, untested behaviour
- [ ] No contract, verdict, output or stored key changed
- [ ] Parity and protocol checks pass
- [ ] Test count same or higher; nothing skipped or loosened
- [ ] Architecture docs and cited paths updated

## Definition of done

Before/after runs of the same suites both pass with equal or greater test counts (both quoted), parity and protocol
checks pass where relevant, no public contract changed, and docs point at the new locations.
