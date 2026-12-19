---
name: security-audit
description: Security audit procedure for Freedive changes or areas - safety gate allow/confirm/deny (block on the wire), kill switch and takeover, Dry-run default and Drive consent, owner token HMAC and loopback, Keychain and redaction, egress, password masking, update signing, installers, entitlements, CI and supply chain, prompt injection. Use before merging anything in a security-sensitive path, when the gate or input paths change, and before a release.
---

# Security audit

Rules: `constitution/04-security-principles.md`. Reference: `docs/security/security-overview.md`,
`docs/security/threat-model.md` (T1-T8), `docs/security/sensitive-operations.md` (sections 1-17),
`docs/security/secrets-management.md`, `docs/security/authentication-and-authorization.md`.

## Procedure

1. **Scope the diff.** `git status`, `git diff --stat`, `git diff`. Match each file against the "Security-sensitive
   modules" table in `security-overview.md` and the sections of `sensitive-operations.md`.
2. **Gate** (`src/freedive/safety/gate.py`, `clients/brain/gate/`):
   - no deny pattern, confirm combo, floor word, `TYPED_LINE_CAP`, risk threshold (0.6), decider timeout (2.5 s) or
     60 s confirmation timeout loosened; fail closed on unknown focus, unusable score, errors;
   - `deny` still maps to `block` in `WireGate.finalize`;
   - new deny patterns use possessive/bounded quantifiers (backtracking guard);
   - run:
     ```bash
     .venv/bin/python -m pytest tests/test_gate_never_laxer.py tests/test_gate_bypasses.py tests/test_gate_floor.py tests/test_gate_backtracking.py -q
     make test-gate-parity
     ```
3. **Input and modes:** every acting path through `act/executor.py` or `server/dispatch.py`; Guide refuses acting
   lines in the client; Dry-run default (`Config.dry_run`, `x-default-mode`); Drive only with owner consent or
   `drive_allowed`; acting lock. Tests: `tests/test_guide.py`, `tests/test_owner_token.py`, `tests/test_acting_lock.py`.
4. **Kill switch and takeover:** Esc twice within 1 s; real input interrupts; taps listen-only; `--live` refuses without
   the tap. Tests: `tests/test_act.py`, `tests/test_windows_hook.py`, `app/scripts/test.sh --filter SafetyTests`,
   `app/scripts/test.sh --filter PlanningTakeover`.
5. **Auth:** owner token env-only and popped; HMAC role labels identical in `server/__init__.py`, `BrainLaunch.swift`,
   `clients/core/src/owner.rs`; `compare_digest`; single-use nonces; loopback defaults; `origins=[None]`; MCP HTTP
   token. Tests: `tests/test_owner_token.py`, `tests/test_server.py`, `tests/test_windows_control.py`,
   `app/scripts/test.sh --filter BrainProof`.
6. **Secrets:** `grep -rnE "(sk-|AIza|xox[abp]-|BEGIN (RSA|EC|OPENSSH) PRIVATE)" <changed files>`; keys never in args,
   files, logs, WebSocket, UI, fixtures; new key env vars in `DEFAULT_KEY_ENVS`; errors through `redact.error_text()`.
   Test: `.venv/bin/python -m pytest tests/test_redact.py -q`.
7. **Egress and privacy:** caller-chosen providers pass `egress.check`; `check_base_url`; password fields masked or frame
   held; no new telemetry or endpoint. Tests: `tests/test_egress_allowlist.py`, `tests/test_privacy.py`,
   `app/scripts/test.sh --filter SecureFieldMask`.
8. **Prompt injection (T1):** prompts keep "untrusted" labels (`brain/prompt.py`); no new model capability beyond the
   grammar in `commands.py`; `open` limited to apps, folders, http(s), mailto.
9. **Updates and installers:** signature verified before parsing; no downgrade; GitHub hosts over HTTPS;
   `FEED_REPO`/`REPO` = `rohitmaxxx/freedive`; no reused upstream key; installer HTTPS-only with checksum before mount.
   Tests: `tests/test_update.py`, `tests/test_install_script.py`, `app/scripts/test.sh --filter UpdateInstall`.
10. **Supply chain and CI:** exact pins, locks regenerated, `make ci-deps`; workflows pass `make ci-workflows`; secrets
    only in the `release` environment; entitlements unchanged or justified by ADR.
11. **Write the report** in the format below. Any critical or high finding blocks the merge.

## Checklist

- [ ] Gate not laxer; parity passes
- [ ] Kill switch, takeover, Dry-run, Guide, Drive consent intact
- [ ] Owner proof and loopback intact
- [ ] No secret in code, logs, fixtures; redaction covers new strings
- [ ] Egress and masking intact; no telemetry
- [ ] Update and installer integrity intact
- [ ] Pins, locks, workflow policy intact
- [ ] Tests cover each changed sensitive path

## Report format

```
Verdict: PASS | PASS WITH FIXES | BLOCK
| # | Severity | File:line | Threat/rule | Issue | Fix |
Invariants: gate / takeover / modes / auth / secrets / egress / updates / supply chain -> holds or not, with evidence
Tests run: <command -> counts>
Unverified: ...
```

## Definition of done

Every changed sensitive path was reviewed against its section; the listed tests ran and passed (counts quoted); no
open critical/high finding; unverified items are named.
