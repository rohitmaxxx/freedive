# Freedive security overview

Freedive is based on Freefall (MIT). It sees the screen, listens while you talk, asks a model to plan, and posts mouse and keyboard input on the user's computer. The model is never trusted: every planned line goes through a safety gate in the local brain, and the user can take over at any time.

Related documents: [authentication-and-authorization.md](authentication-and-authorization.md), [secrets-management.md](secrets-management.md), [threat-model.md](threat-model.md), [sensitive-operations.md](sensitive-operations.md). Vulnerability reporting: `SECURITY.md`.

## Components and trust boundaries

```
 User (keyboard, mouse, voice, Esc twice)
   |  OS permissions: Screen Recording, Accessibility, Microphone, Apple Events
   v
 Client: Freedive.app (Swift, macOS) | freedive-client (Windows/Linux, Rust)
   captures frames, masks password fields, posts input, shows confirmations
   |  ws://127.0.0.1:8765/v1/session   (owner proof: HMAC of a per-launch token)
   v
 Brain (Python, src/freedive/)  <-- MCP clients (stdio, or HTTP on 127.0.0.1 with FREEDIVE_MCP_TOKEN)
   planner loop, command parser, SAFETY GATE, provider calls
   |  HTTPS (API keys from env)          |  local servers (Ollama, LM Studio, vLLM, whisper) on loopback
   v                                     v
 Model providers (OpenAI, Anthropic, Gemini, OpenRouter, ...)   or nothing leaves the machine

 GitHub (releases, install.sh, update feed)  --->  installer / updater on the user's machine
```

| Boundary | What crosses it | Main control | Source |
|---|---|---|---|
| User ↔ client | consent, confirmations, takeover | Disclosure accepted once before any frame; Esc twice; real input pauses the agent | `app/Sources/FreediveCore/Safety.swift`, `app/Sources/FreediveClient/InputTap.swift`, `clients/core/src/consent.rs`, `clients/core/src/safety.rs` |
| Client ↔ brain | frames, element tables, planned commands | Loopback WebSocket, `origins=[None]` (browsers refused), owner proof (HMAC-SHA256, nonce single use) | `src/freedive/server/__init__.py`, `app/Sources/FreediveCore/BrainLaunch.swift`, `clients/core/src/owner.rs`, `clients/core/src/transport.rs` |
| Brain ↔ model | screenshots, accessibility text, transcripts, API keys | HTTPS only to non-loopback hosts (`check_base_url`), egress allowlist for caller-picked providers, key redaction in errors | `src/freedive/config.py`, `src/freedive/safety/egress.py`, `src/freedive/redact.py` |
| Model output → OS input | command lines | Constrained grammar, safety gate (`allow` / `confirm` / `deny`), mode gate, Guide refusals in the client | `src/freedive/commands.py`, `src/freedive/safety/gate.py`, `src/freedive/server/dispatch.py`, `app/Sources/FreediveCore/Commands.swift` |
| MCP caller ↔ brain | tasks, raw command lines | Unix socket in `~/.freedive` (0700) or loopback port + token file on Windows; HTTP transport requires a bearer token and `127.0.0.1` | `src/freedive/mcp/__init__.py`, `src/freedive/server/__init__.py` |
| Working-directory config ↔ brain | `./freedive.toml` | Keys, endpoints, providers and safety settings ignored from it (`CWD_CONFIG_UNTRUSTED`) | `src/freedive/config.py` |
| GitHub ↔ user machine | installers, update manifest | `install.sh`: HTTPS-only fetch + SHA256SUMS check. Updater: Ed25519-signed manifest, SHA-256, GitHub hosts only, no downgrade, code-signature check on swap | `docs/install.sh`, `src/freedive/update.py`, `src/freedive/update_keys.json`, `app/Sources/FreediveCore/UpdateInstall.swift` |
| Repo ↔ CI | code, dependencies | Actions pinned by commit, read-only tokens, CodeQL, Scorecard, gitleaks, pip-audit, cargo-deny, dependency review | `.github/workflows/*.yml`, `clients/deny.toml` |

## Main controls

1. **Safety gate** (`src/freedive/safety/gate.py`, class `SafetyGate`). Every planned command gets a `Verdict` with `action` in `allow | confirm | deny`. Hard deny rules (dangerous shell text, Windows shell rules, a typed Freedive agent with its checks off), always-confirm key combos (delete, quit/close, send, Windows Run/lock), a decider risk score (threshold 0.6, 2.5 s timeout, offline fallback), and a name floor for targets like "Send", "Delete", "Pay". On the wire the outcome is `allow | confirm | block` (`protocol/freedive-protocol.v1.json`, `SafetyEvent`).
2. **Input modes** (`src/freedive/server/session.py`, `MODES = {"dry-run", "background", "drive", "guide"}`). Dry-run is the default; Drive requires consent that only the app that started the brain (or `drive_allowed` in the user's config) can grant.
3. **User takeover** (`app/Sources/FreediveCore/Safety.swift` `KillSwitch`, `InputArbiter`; `src/freedive/safety/killswitch.py`; `clients/core/src/safety.rs`). Esc twice within 1 s stops everything; any real key, click or deliberate pointer motion interrupts.
4. **One acting agent** (`src/freedive/safety/acting.py`). An exclusive lock at `~/.freedive/acting.lock`.
5. **Local-only brain with owner proof** (`src/freedive/server/__init__.py`). Default `--host 127.0.0.1`; a brain launched with `FREEDIVE_OWNER_TOKEN` serves only its launcher.
6. **Secrets**: Keychain on macOS (service `ai.freedive.app`), environment on Windows/Linux, never in config files; redaction of every configured key value and token shape before logging (`src/freedive/redact.py`).
7. **Password fields**: never read from Accessibility; on macOS blacked out of frames, and frames held when the app cannot tell (`app/Sources/FreediveClient/SecureFieldMask.swift`).
8. **No telemetry**: local JSONL timing logs only, mode 0600 (`src/freedive/telemetry.py`).
9. **Release integrity**: drafts only, SHA256SUMS, SBOM, build provenance attestations (`.github/workflows/release.yml`); hash-locked bundled brain (`scripts/brain-lock.txt`).

## Security-sensitive modules

| Area | Path(s) | Why it matters |
|---|---|---|
| Safety gate (reference) | `src/freedive/safety/gate.py` | Decides whether model output becomes input |
| Safety gate (Rust port, parity only) | `clients/brain/gate/src/{deny,agent,rules,keys,pypatterns}.rs` | Rule layer port checked against Python in `clients/brain/gate/tests/parity.rs`. Not linked into the shipping clients yet; the Python gate enforces |
| Gate wiring, confirmations | `src/freedive/server/dispatch.py` (`WireGate`) | Live/dry-run, held keys reported by the client, 60 s confirmation |
| Session, modes, consent | `src/freedive/server/session.py` | Mode validation, Drive consent, owner-only settings |
| Brain auth / transport | `src/freedive/server/__init__.py` | Owner proof, control channel, origin check |
| MCP | `src/freedive/mcp/__init__.py` | Bearer token, loopback-only HTTP |
| Egress allowlist | `src/freedive/safety/egress.py` | Which providers a caller may route frames and voice to |
| Config trust | `src/freedive/config.py` | `CWD_CONFIG_UNTRUSTED`, `check_base_url`, key env names |
| Redaction | `src/freedive/redact.py` | Keeps keys out of logs and errors |
| Typeahead flush | `src/freedive/safety/terminal.py` | CLI confirmations cannot be pre-answered |
| Acting lock | `src/freedive/safety/acting.py` | Prevents a second live agent |
| Kill switch | `src/freedive/safety/killswitch.py`, `src/freedive/act/interrupt.py`, `app/Sources/FreediveCore/Safety.swift`, `app/Sources/FreediveClient/InputTap.swift`, `clients/windows/src/hooks.rs` | User takeover |
| Password masking | `app/Sources/FreediveClient/SecureFieldMask.swift`, `app/Sources/FreediveClient/Capture.swift`, `clients/core/src/privacy.rs` | Credentials never reach a model |
| Keychain | `app/Sources/FreediveClient/KeychainWrite.swift` | Key storage |
| Brain launch | `app/Sources/FreediveCore/BrainLaunch.swift`, `app/Sources/FreediveClient/BrainProcess.swift`, `clients/windows/src/brain.rs`, `clients/linux/packaging/AppRun` | Which keys and token reach the brain |
| Codex / ChatGPT plan | `src/freedive/providers/chatgpt.py`, `src/freedive/accounts.py` | Runs a third-party CLI |
| Updater | `src/freedive/update.py`, `src/freedive/update_keys.json`, `app/Sources/FreediveCore/UpdateCheck.swift`, `app/Sources/FreediveCore/UpdateInstall.swift`, `app/Sources/FreediveApp/UpdateController.swift` | Code execution from the network |
| Installers | `docs/install.sh`, `scripts/install.sh` | `curl … \| sh` entry point |
| Entitlements | `app/Resources/Freedive.entitlements`, `app/Resources/Brain.entitlements`, `app/Resources/Freedive-Info.plist` | Hardened runtime exceptions, permission prompts |
| Diagnostic report | `app/Sources/FreediveCore/DiagnosticReport.swift`, `app/Sources/FreediveCore/BrainLogs.swift` | What users paste into public issues |
| CI / supply chain | `.github/workflows/{ci,codeql,scorecard,release}.yml`, `clients/deny.toml`, `clients/Cargo.toml`, `pyproject.toml`, `scripts/brain-lock*.txt` | Build and release integrity |

## Unverified / open questions

- `src/freedive/update_keys.json` ships with `"keys": []`, so the built-in updater answers `no_key` until a Freedive Ed25519 key is generated and its public half added. Nothing in the repo signs `freedive-update.json`; how that is produced is not documented in code.
- Whether the Freedive release will be Developer ID signed and notarized (the five `release` environment secrets) is a deployment decision; without them the DMG is ad-hoc signed.
