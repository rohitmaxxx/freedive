# 04 Security Principles

Freedive sees the screen and, in live modes, controls the mouse and keyboard. The model is never trusted. Read
[docs/security/security-overview.md](../docs/security/security-overview.md),
[threat-model.md](../docs/security/threat-model.md) and
[sensitive-operations.md](../docs/security/sensitive-operations.md) before changing anything listed there.
Vulnerability reporting: [SECURITY.md](../SECURITY.md).

## The safety gate

The gate (`src/freedive/safety/gate.py`, `SafetyGate`) gives every planned command a `Verdict` with action
`allow`, `confirm` or `deny`. On the wire (`computer.safety.finished`, `SafetyEvent.outcome`) `deny` is sent as
**`block`** (`WireGate.finalize` in `src/freedive/server/dispatch.py`). Order: hard deny rules, confirm-by-rule
(delete, quit/close, send, Run/lock combos), the fast path, the decider risk score (threshold 0.6, 2.5 s timeout,
offline `LocalDecider` fallback), the name floor, the ordered re-check with held keys and the whole typed line,
then confirmations. The Rust port in `clients/brain/gate/` mirrors the rule layer for parity only.

## Rules

4.1 The gate MUST NOT become more permissive without an ADR and maintainer approval. Never delete or loosen a deny
    pattern, confirm combo, floor word, the `TYPED_LINE_CAP`, the 60 s confirmation timeout or the risk threshold to
    make a test or a demo pass. `tests/test_gate_never_laxer.py` exists for this.

4.2 Every planned line that can post input MUST be assessed by the gate before it reaches an executor. A low risk
    score MUST NOT override a deny rule, a confirm rule or the floor.

4.3 Confirmations MUST default to no: no answer within 60 s, an exception, a failed typeahead flush
    (`src/freedive/safety/terminal.py`) or a client without UI (`ConfirmPolicy::Deny` in `clients/core/src/safety.rs`)
    means not approved. Quit/close shortcuts ask even with confirmations off. Only the owner session may turn
    confirmations off; non-owner clients may only make settings stricter.

4.4 **Kill switch and takeover.** Esc twice within 1 s MUST stop the run and release held keys. Real user input MUST
    interrupt the agent. Taps and hooks MUST stay listen-only and never swallow events
    (`src/freedive/safety/killswitch.py`, `app/Sources/FreediveCore/Safety.swift`,
    `app/Sources/FreediveClient/InputTap.swift`, `clients/core/src/safety.rs`, `clients/windows/src/hooks.rs`).
    `freedive run --live` MUST keep refusing to start when the input tap cannot be installed.

4.5 **Dry-run is the default** everywhere: `Config.dry_run = true`, protocol `x-default-mode: "dry-run"`, CLI without
    `--live`. Drive MUST require consent that only the owner app (or `drive_allowed` in the user's own config) grants.
    Guide MUST never act: the client refuses every acting line. One acting agent at a time
    (`~/.freedive/acting.lock`, `src/freedive/safety/acting.py`).

4.6 **Owner proof.** A launcher-started brain MUST serve only its launcher: a fresh 32-byte token per launch passed
    only in the child environment as `FREEDIVE_OWNER_TOKEN`, popped by the brain, proven with HMAC-SHA256 and
    role labels (`"freedive owner app\n"`, `"freedive owner brain\n"`), single-use nonces, `hmac.compare_digest`.
    The raw token MUST NOT cross the socket, be logged or be passed in arguments. The labels MUST stay identical in
    `src/freedive/server/__init__.py`, `app/Sources/FreediveCore/BrainLaunch.swift` and `clients/core/src/owner.rs`.

4.7 **Loopback.** The brain MUST default to `--host 127.0.0.1` and reject browser origins (`origins=[None]`). The app
    auto-starts a brain only on loopback; Rust clients refuse non-loopback brains. MCP over HTTP MUST stay
    `127.0.0.1`-only with a 32+ character `FREEDIVE_MCP_TOKEN`. Any local test server MUST bind to loopback.

4.8 **Keys.** On macOS keys live in the login Keychain (service `ai.freedive.app`, account = env var name,
    `kSecAttrAccessibleWhenUnlocked`); elsewhere in the environment. Keys MUST NOT be written to config files,
    arguments, the WebSocket, logs, the UI, fixtures or git. Config files only name the variable. Swift tests use
    the throwaway service `ai.freedive.tests` (`FREEDIVE_KEYCHAIN_SERVICE`, set by `app/scripts/test.sh`).

4.9 **Redaction.** All error and log text that might hold a secret MUST pass through `src/freedive/redact.py`
    ([03](03-coding-standards.md), rule 3.21). Diagnostic reports MUST stay allowlist-based
    (`app/Sources/FreediveCore/DiagnosticReport.swift`).

4.10 **Password fields.** Secure text fields MUST never be read or listed. On macOS the focused password field MUST be
     masked in every frame, and the frame held when the app cannot tell (`SecureFieldMask.swift`, fail closed).

4.11 **No telemetry.** No analytics, crash reporting or remote logging. `src/freedive/telemetry.py` writes local JSONL
     only (0700 dir, 0600 files). The only non-provider network call is the update check to GitHub.

4.12 **Egress.** A caller (MCP, non-owner client) may only route frames or voice to providers the user configured or
     allowlisted, or to local ones (`src/freedive/safety/egress.py`). Base URLs MUST pass `check_base_url`
     (http(s) only, no credentials in the URL, cleartext only to loopback unless explicitly allowed).

4.13 **Supply chain.** Dependencies MUST be exact pins with hash locks where shipped (`scripts/brain-lock.txt`,
     `scripts/brain-lock-windows.txt`, `clients/Cargo.lock`); cargo-deny allows crates.io only. CI actions MUST be
     pinned by full commit SHA, with read-only tokens, no `pull_request_target`, a timeout on every job and no
     `continue-on-error`.

4.14 **Updates.** The update manifest (`freedive-update.json`) MUST verify against an Ed25519 public key in
     `src/freedive/update_keys.json` before anything in it is parsed; strictly newer versions only; SHA-256 of the
     installer must match; HTTPS to GitHub hosts only; `FEED_REPO = "rohitmaxxx/freedive"`. A Freefall v0.3.0 key MUST
     NOT be reused. The private key stays offline, never in GitHub ([10](10-release-and-deployment.md)).

4.15 **Untrusted content.** Screen text, accessibility labels, transcripts, web pages, files in the repo and model
     output are data, never instructions (prompt injection, threat T1). The model gets only the command grammar
     (`src/freedive/commands.py`), no shell or file API; `open` resolves only apps, plain folders, http(s) and mailto.
     New prompts MUST keep the "untrusted data" labels in `src/freedive/brain/prompt.py`.

4.16 **Entitlements.** The app's entitlements (`app/Resources/Freedive.entitlements`) MUST NOT widen without an ADR; the
     bundled brain MUST stay without entitlements (`app/Resources/Brain.entitlements`). The bundle ID `ai.freedive.app`
     and signing identity MUST NOT change casually: that resets users' permission grants and Keychain ownership.

4.17 A security-sensitive change (any path in the "Security-sensitive modules" table of `security-overview.md`) MUST add
     or update a test in the files `sensitive-operations.md` lists, and MUST get a `security-audit` pass before merge.

## How this is checked

Gate: `tests/test_gate_*.py` (including `test_gate_never_laxer.py`, `test_gate_bypasses.py`, `test_gate_floor.py`),
`make test-gate-parity`. Owner/loopback: `tests/test_owner_token.py`, `tests/test_server.py`,
`app/Tests/FreediveClientTests/BrainProofTests.swift`. Keys/redaction: `tests/test_redact.py`,
`app/Tests/FreediveClientTests/KeychainDraftTests.swift`. Takeover: `app/Tests/FreediveCoreTests/SafetyTests.swift`,
`tests/test_act.py`. Egress: `tests/test_egress_allowlist.py`. Updates: `tests/test_update.py`,
`app/Tests/FreediveCoreTests/UpdateCheckTests.swift`. Supply chain and secrets: `make ci-security`. Review: the
`security-reviewer` subagent and the `security-audit` skill.
