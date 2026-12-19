---
name: code-review
description: Review procedure for a Freedive diff or pull request, in priority order - safety (gate, kill switch, Dry-run, keys), contracts and parity (protocol, CLI, MCP, config, Python/Rust fixtures), tests (offline, regression, counts), architecture boundaries, then style, brand and docs. Use when asked to review changes, a branch, a PR, an outside contribution being ported, or your own diff before reporting done.
---

# Code review

Rules: all of `constitution/`; especially `03-coding-standards.md` (3.23, 3.24), `04-security-principles.md`,
`05-testing-requirements.md`, `07-api-and-data-principles.md`.

## Procedure

1. **Get the diff and intent.** `git status`, `git diff --stat`, `git diff` (or `git diff <base>...HEAD`). Read the PR
   text or task. Outside pull requests are ported, not merged as-is: check the port keeps credit (`Co-authored-by`).
2. **Read context**, not only hunks: the full changed functions, their callers and their tests.
3. **Safety first** (blocking). For any path in `docs/security/security-overview.md`'s sensitive-modules table, run the
   `security-audit` skill or the `security-reviewer` subagent. Quick checks:
   - gate not laxer; acting paths through the gate; Dry-run default; Guide never acts; Drive consent;
   - kill switch/takeover untouched; keys not logged or passed in args; errors redacted; no new endpoint or telemetry.
4. **Contracts and parity** (blocking):
   - wire: schema changed first, all implementations updated, `make test-protocol`; no silent field change;
   - CLI flags, exit codes, `--json` shapes, MCP tools, `Config` fields/defaults, stores unchanged or ADR'd;
   - gate/parser: parity fixtures pass, `pending_rust.json` entries for newly stricter Python.
5. **Functional parity** (blocking): no feature, control, setting, flag or field removed or hidden without authorization.
6. **Tests:** behaviour change has tests; bug fix has a regression test; tests offline and deterministic; nothing
   deleted, skipped or loosened. Run the targeted tests yourself:
   ```bash
   .venv/bin/python -m pytest tests/test_x.py -q
   app/scripts/test.sh --filter <Suite>
   cargo test --locked --manifest-path clients/Cargo.toml -p <crate>
   ```
7. **Architecture:** `FreediveCore` without UI; brain layering; providers without vendor SDKs; exact pins; ADR for a
   new dependency (ask the `architect` subagent for wide changes).
8. **Code quality:** ruff rules and 120 columns; type hints; Swift `@ViewState`; Rust clippy-clean and no `unwrap()` on
   external data; fail closed; plain user-facing errors; comments say why.
9. **UI:** tokens only, AA contrast, labels and hints, not colour alone (see `ui-development`).
10. **Docs and brand:** docs updated with the code; `Freedive` naming; `scripts/validate.sh` passes.
11. **Write findings** in the format below. Be specific (file:line, why it matters, the fix). Separate blocking from
    non-blocking. Do not pad with praise or nits that have no consequence.

## Output format

```
Verdict: APPROVE | REQUEST CHANGES
Blocking
1. file:line — issue — rule (e.g. 04.1) — fix
Non-blocking
1. file:line — suggestion
Tests run: <command -> counts> ; not run: <why>
Docs: up to date | missing: <doc>
```

## Definition of done

Every changed file was read in context; safety, contract and parity checks were done (or delegated and their results
included); targeted tests ran with counts quoted; every finding cites a file and line.
