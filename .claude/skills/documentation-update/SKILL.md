---
name: documentation-update
description: Procedure for updating Freedive's docs, specs, ADRs, tracker and status after a change, so every doc that holds a changed fact matches the code, links resolve and the brand rule holds. Use after changing behaviour, a CLI flag, config field or env var, a wire field, a store, a design token or a security-sensitive path, or when writing an ADR or spec.
---

# Documentation update

Rules: `constitution/08-documentation-principles.md`, `.claude/rules/documentation.md`.

## Procedure

1. **List the changed facts** from the diff (`git diff --stat`, `git diff`): behaviour, flags, fields, env vars, wire
   fields, stores, tokens, sensitive paths, commands.
2. **Find every doc that holds each fact:**
   ```bash
   grep -rn "<flag|field|symbol>" docs specs tasks README.md CONTRIBUTING.md SECURITY.md protocol/README.md CLAUDE.md AGENTS.md constitution
   ```
   | Fact | Home |
   |---|---|
   | CLI flag, subcommand, exit code | `docs/features/cli-reference.md` |
   | `FREEDIVE_*` or key env var | `docs/deployment/environment.md` |
   | wire event/field, MCP tool, control channel | `docs/api/protocol.md`, `protocol/README.md` |
   | file, Keychain item, UserDefaults key | `docs/architecture/database-design.md` |
   | module, layering | `docs/architecture/*.md` |
   | token, component | `docs/design/design-system.md` |
   | app screen or control | `docs/features/macos-app-features.md` |
   | security-sensitive path or test | `docs/security/sensitive-operations.md`, `security-overview.md` |
   | build, test, sign | `docs/development/macos-app.md`, `CONTRIBUTING.md` |
3. **Edit from the code.** Read the source for each fact; cite file, symbol or test in backticks; one home per fact,
   link from elsewhere. Keep "Unverified / open questions" sections honest: add what you could not confirm, remove what
   you did confirm.
4. **ADR** when required (new dependency, protocol v2, removed/renamed API, safety default, entitlement, release or
   signing change, constitution amendment): copy `docs/decisions/0000-template.md` to
   `docs/decisions/NNNN-short-title.md` (next free number), fill every section including Security implications, and
   add a row to `docs/decisions/README.md`.
5. **Spec:** update the status and any behaviour that differs from the spec in `specs/`.
6. **Tracker and status:** `tasks/implementation-tracker.md` (what, verified how, counts) and `docs/PROJECT_STATUS.md`.
7. **Release notes:** user-visible changes go into the next `docs/release-notes/v<version>.md` draft.
8. **Check:**
   ```bash
   python3 scripts/check_docs.py     # relative links resolve
   python3 scripts/check_brand.py    # upstream name only in attribution
   scripts/validate.sh               # both, plus lint and schema test
   ```
   Also check by eye: no home-folder paths or personal emails (`make ci-leaks` flags them), no emoji, product name
   `Freedive`, paths that do not exist yet in backticks rather than links.

## Checklist

- [ ] Every changed fact updated in its home doc
- [ ] Facts verified against code, not memory
- [ ] ADR / spec / tracker / status / release notes as needed
- [ ] Links and brand checks pass

## Definition of done

`scripts/check_docs.py` and `scripts/check_brand.py` pass; no doc states a fact that contradicts the code; the tracker
records what was verified with counts; contradictions you found but did not fix are reported.
