---
name: feature-development
description: Step-by-step procedure for adding or extending a Freedive feature across the Python brain, the macOS app, the Rust clients and the protocol - spec, plan, protocol-first implementation, offline tests, docs, tracker. Use when asked to build a new capability, add a provider, decider, CLI subcommand, setting or MCP tool, or extend an existing feature.
---

# Feature development

Rules behind this procedure: `constitution/01-core-principles.md`, `02-architecture-principles.md`,
`05-testing-requirements.md`, `09-ai-agent-rules.md`.

## Procedure

1. **Understand.** Restate the feature as user-visible behaviour. Decide which parts it touches:
   | Touches | Where |
   |---|---|
   | planning, gate, CLI, MCP, providers | `src/freedive/` |
   | macOS UI or client behaviour | `app/Sources/` |
   | Windows/Linux client | `clients/core`, `clients/windows`, `clients/linux` |
   | brain-client messages | `protocol/freedive-protocol.v1.json` |
2. **Explore.** Read the entry point and neighbours. Find the feature's row in `docs/features/feature-inventory.md`
   (or `docs/features/macos-app-features.md`, `docs/features/cli-reference.md`) and the tests it names.
   `grep -rn "<keyword>" src/freedive app/Sources clients --include=*.py --include=*.swift --include=*.rs`.
3. **Consult.** Read the constitution article(s) for the area and any spec in `specs/`. A significant feature needs a
   spec first (problem, behaviour, acceptance criteria, files, safety/privacy impact, tests); write it in `specs/`
   following `specs/README.md`.
4. **Plan.** List files to change, contracts touched (protocol, CLI flag, MCP tool, config field `FREEDIVE_<FIELD>`,
   store), safety impact (does anything new post input, send data, or change a default?) and the tests to add.
   For cross-part work, ask the `architect` subagent to review the plan.
5. **Stop and ask** before: a new dependency (needs an ADR), a protocol change that is not an optional field, removing
   or renaming anything, a new network endpoint, any safety default change.
6. **Implement protocol first** when messages change: schema + example, then brain, then
   `app/Sources/FreediveCore/Protocol.swift`, then `clients/protocol/src/{lib,brain}.rs`. Otherwise brain first, then
   clients. Reuse existing patterns:
   - Provider: `src/freedive/providers/<vendor>.py` with `create(model, config)`, register in `VENDORS`, key env in
     `config.py` `DEFAULT_KEY_ENVS`, mocked streaming test in `tests/test_providers.py`.
   - Decider: `decide/<name>.py` implementing `decide/base.py`, register in `decide/__init__.py`, mocked transport test.
   - UI: use the `ui-development` skill.
7. **Keep safety intact.** Any acting path goes through `act/executor.py` or `server/dispatch.py` and the gate. New
   behaviour starts in Dry-run; Guide never acts; Drive needs consent.
8. **Test offline** (fakes, `httpx.MockTransport`, synthetic frames). Add tests for success, failure/refusal and the
   safety interaction. Run:
   ```bash
   .venv/bin/python -m pytest tests/test_<area>.py -q
   app/scripts/test.sh --filter <Suite>
   cargo test --locked --manifest-path clients/Cargo.toml -p <crate>
   make test-protocol            # if protocol or wire types changed
   make test-gate-parity         # if safety/gate.py changed
   .venv/bin/python -m pytest -q # full brain suite
   app/scripts/test.sh           # full Swift suite, if app/ changed
   scripts/validate.sh
   ```
9. **Review.** Run the `code-review` skill on your diff; for sensitive paths, the `security-audit` skill.
10. **Document.** Update the feature inventory, CLI reference, `environment.md`, `docs/api/protocol.md`,
    `database-design.md` as applicable, and the spec's status.
11. **Track and report.** Update `tasks/implementation-tracker.md` and `docs/PROJECT_STATUS.md`. Report files changed,
    tests run with counts, and what is unverified.

## Checklist

- [ ] Spec exists (significant features) and acceptance criteria are tested
- [ ] Protocol-first order kept; `make test-protocol` passed if wire changed
- [ ] No vendor SDK, exact pins, no new endpoint or telemetry
- [ ] Gate, kill switch, takeover, Dry-run default untouched or strengthened
- [ ] Keys never in args, logs, fixtures; errors redacted
- [ ] Offline tests for happy, failure and safety paths
- [ ] Docs, spec, tracker, status updated
- [ ] Brand: `Freedive` / `freedive` / `FREEDIVE_`

## Definition of done

All acceptance criteria have passing tests; the suites for every touched language ran and passed (counts quoted);
`scripts/validate.sh` passes; docs and spec match the code; the tracker is updated; unverified items (for example
Windows-only paths) are listed.
