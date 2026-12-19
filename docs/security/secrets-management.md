# Secrets management

Every secret Freedive handles, where it lives, how it is read, and how it is kept out of logs, screens and the repository.

## 1. Inventory

| Secret | Stored | Read by | Lifetime | Source |
|---|---|---|---|---|
| Model provider API keys (`OPENAI_API_KEY`, `ANTHROPIC_API_KEY`/`CLAUDE_API_KEY`, `GEMINI_API_KEY`/`GOOGLE_API_KEY`, `OPENROUTER_API_KEY`, `DEEPSEEK_API_KEY`, `AI_GATEWAY_API_KEY`, `OPENAI_COMPATIBLE_API_KEY`, `OLLAMA_API_KEY`, `DEEPGRAM_API_KEY`, `TYPESAFE_API_KEY`, `DASHSCOPE_API_KEY`) | macOS: login Keychain. Windows/Linux and CLI: process environment | Brain, `Config.api_key` at call time | Until the user deletes it | `src/freedive/config.py` (`DEFAULT_KEY_ENVS`), `app/Sources/FreediveClient/KeychainWrite.swift` |
| Dexter pointer-lane key `FREEDIVE_DEXTER_KEY` | Environment | Brain | User-managed | `src/freedive/config.py` |
| Owner token `FREEDIVE_OWNER_TOKEN` | Memory of launcher; child environment of the brain (popped on start) | Brain once | One brain launch | `src/freedive/server/__init__.py`, `app/Sources/FreediveCore/BrainLaunch.swift`, `clients/windows/src/brain.rs`, `clients/linux/packaging/AppRun` |
| Windows control token | `~/.freedive/control-<port>.json` (`{"port", "token"}`), removed on exit | MCP bridge | One brain run | `src/freedive/server/__init__.py` (`_start_windows_control`), `src/freedive/mcp/__init__.py` |
| MCP HTTP bearer token `FREEDIVE_MCP_TOKEN` | Environment of `freedive mcp --http` and of the MCP client | MCP HTTP middleware | User-managed | `src/freedive/mcp/__init__.py` |
| Codex / ChatGPT credentials | Codex CLI's own store; **never read by Freedive** | Codex CLI only | Codex-managed | `src/freedive/providers/chatgpt.py`, `src/freedive/accounts.py` |
| Proxy passwords (in `*_PROXY` or macOS proxy settings) | System | `urllib`/`httpx` | System-managed | `src/freedive/redact.py` (`proxy_passwords`) |
| Password field values on screen | Never stored | Never read: secure fields are not listed, and on macOS are blacked out of frames | n/a | `SECURITY.md`, `app/Sources/FreediveClient/SecureFieldMask.swift`, `clients/core/src/privacy.rs` |
| Update signing private key (Ed25519) | **Not** on GitHub, by design; offline with the release maintainer | Release signing step (not in repo) | Long-lived | `src/freedive/update.py` docstring; public half in `src/freedive/update_keys.json` |
| CI release secrets | GitHub `release` environment | `.github/workflows/release.yml` | Long-lived | see §5 |

## 2. Storage and reading

### macOS app (Keychain)

- `KeychainStore` stores generic passwords under service `ai.freedive.app` (override `FREEDIVE_KEYCHAIN_SERVICE`, tests only), account = the env var name, accessibility `kSecAttrAccessibleWhenUnlocked` (`app/Sources/FreediveClient/KeychainWrite.swift`).
- Keys are written, never read back into the UI ("Saved in Keychain"). `read(account:)` exists only to hand the key to the brain the app starts.
- Key entry uses `SecureField` (`app/Sources/FreediveApp/SettingsView.swift`, `app/Sources/FreediveApp/OnboardingAgentStep.swift`); `KeychainDraft` clears the typed value once the Keychain accepts it (`app/Sources/FreediveClient/KeychainDraft.swift`).
- Only the needed accounts go to the brain: the selected provider's key, the Live model's key and `OPENAI_API_KEY` (`BrainLaunch.brainKeyAccounts`).
- `BrainLaunch.childEnvironment` removes every inherited `*_API_KEY` and Keychain account name from the app's environment, removes any inherited `FREEDIVE_OWNER_TOKEN`, then adds the chosen keys and the fresh token. Keys never go in arguments, files or the WebSocket. `FREEDIVE_APP_KEYS` carries key **names** only. `FREEDIVE_EXIT_WITH_APP=1` makes the brain exit when the app's pipe closes, so no brain keeps keys after the app dies.
- A changed key or model restarts the brain the app owns (`BrainProcess.ensure` compares `BrainLaunch.fingerprint(keys)`).

### Brain (all platforms)

- Config files never hold key values. `[keys]` / `key_envs` only name the variable; `Config.api_key` reads `os.environ` at call time (`src/freedive/config.py`).
- `./freedive.toml` in the working directory cannot set `keys`, `key_envs`, `base_urls`, providers or safety settings (`CWD_CONFIG_UNTRUSTED`); dropped keys are named in a warning.
- Base URLs that would leak keys are refused: credentials in the URL, non-http(s) schemes, cleartext `http://` to a non-loopback host unless `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1`. The error never echoes the URL (`check_base_url`). The pointer lane has its own guard, `FREEDIVE_DEXTER_ALLOW_CLEARTEXT` (`src/freedive/point/__init__.py`).
- The bundled brain runs Python with `-I` (isolated: no user site-packages, `PYTHONPATH`) on macOS (`BrainLaunch.bundledFlags`), Windows (`clients/windows/src/brain.rs`) and Linux (`clients/linux/packaging/AppRun`).
- Codex and agent CLIs run with a trimmed environment: no API keys (`src/freedive/providers/chatgpt.py`, `src/freedive/accounts.py`).

### Windows / Linux clients

- Keys come from the shell environment that starts `freedive-client` / the AppImage. The bundled brain runs with `--only-named-hosted`, so a key present only in the environment does not send data to a hosted safety checker or speech-to-text the user did not name (`src/freedive/safety/egress.py` `keep_unnamed_local`).

## 3. Keeping secrets out of logs and screens

| Control | What it does | Source |
|---|---|---|
| `redact(text)` | Replaces every configured key value (all `DEFAULT_KEY_ENVS` names, names added with `remember_env`, and any env var ending `_API_KEY`, `_KEY`, `_TOKEN`, `_SECRET`, length ≥ 8), proxy passwords (raw and percent-decoded), URL `user:pass@`, `Authorization` values for Bearer/Basic and other schemes, `?key=`/`token=`/`sig=` query values, `x-api-key`/`api_key` fields, Azure/AWS signature fields, and shapes `sk-…`, `xox?-…`, `vck_…`, `AIza…`, JWTs, with `[redacted]`. Scans at most 64 KiB. | `src/freedive/redact.py` |
| `error_text(exc)` | Redacts, cuts every URL to scheme and host, one line, 300 chars. Used for provider errors shown and logged. | `src/freedive/redact.py` |
| `redact_provider_text` / `scrub_long_tokens` | Also scrubs long random-looking runs and masked keys (`gsk_ab12****…`) in provider-echoed text | `src/freedive/redact.py` |
| Live provider name in errors | `redact(provider[:256])` | `src/freedive/server/session.py` |
| Diagnostic report | Never holds a key, request text or screen content: settings/state facts, last task without title, allowlisted brain-log line shapes with keys redacted (every saved Keychain account value, `BrainLaunch.everyKeyAccount`), quoted text blanked, home folder shortened | `app/Sources/FreediveCore/DiagnosticReport.swift`, `app/Sources/FreediveCore/BrainLaunch.swift` (`scrubURLCredentials`, `redactPatterns`) |
| Brain log | `~/Library/Logs/Freedive/brain.log`, rotated to `.1`–`.3`, mode 0600 | `app/Sources/FreediveCore/BrainLogs.swift`, `app/Sources/FreediveClient/BrainProcess.swift` |
| Session JSONL (`runs/`) | Created 0700 dir / 0600 files; holds prompts, typed text and model output, no frames | `src/freedive/telemetry.py` |
| Codex / agent CLI output | Classified to a category and dropped (may contain an email or masked key) | `src/freedive/accounts.py` |
| Password fields in frames | Focused secure field masked or the frame held; other secure fields best effort; never listed in element tables | `app/Sources/FreediveClient/SecureFieldMask.swift`, `app/Sources/FreediveClient/Capture.swift`, `clients/core/src/privacy.rs` |
| Fast path | Never acts on fields whose name/label looks like a credential, payment, identity or recovery field (`SENSITIVE_FIELD`, `fast_name_ok`) or on secure fields | `src/freedive/safety/gate.py` |
| Gate floor | Entering credentials is one of the risk question's high-risk categories | `src/freedive/safety/gate.py` docstring, `src/freedive/decide/` |

Tests: `tests/test_redact.py`, `app/Tests/FreediveAppTests/DiagnosticReportAppTests.swift`, `app/Tests/FreediveClientTests/KeychainDraftTests.swift`, `app/Tests/FreediveClientTests/SecureFieldMaskTests.swift`, `app/Tests/FreediveClientTests/SecureFieldWebFocusTests.swift`, `tests/test_owner_token.py::test_the_owner_token_leaves_the_environment_and_the_session_data`.

## 4. Never commit

`.gitignore` already excludes: `.env`, `.env.*` (except `.env.example`), `*.log`, `runs/`, `.scratch/`, `build/`, `dist/`, `*.sqlite`, `.venv/`.

Also never commit, even though not every item is covered by `.gitignore`:

- Any API key value, `FREEDIVE_MCP_TOKEN`, or a `control-*.json` file from `~/.freedive/`.
- `runs/*.jsonl` (typed text, prompts) from any directory: `runs_dir` defaults to the relative path `runs` (`src/freedive/config.py`), so running `freedive run` inside another repository writes there.
- `~/.freedive/` contents (app notes, task store, acting lock), `~/Library/Logs/Freedive/*`, `~/Library/Application Support/Freedive/*`.
- The update signing private key, the Developer ID `.p12`, its password, and the App Store Connect `.p8`.
- A non-empty `freedive.toml` with `[keys]` pointing at unusual variables (harmless but reveals setup).

CI enforces part of this: `gitleaks detect` on the full history (`make ci-secrets`, job `gitleaks`; the `Makefile` comment refers to a `.gitleaksignore` for reviewed false positives, but no such file is in the tree) and `scripts/ci/gate.py leaks` for machine paths and personal emails (job `leak-scan`), both in `.github/workflows/ci.yml`.

## 5. CI secrets

| Name | Where | Use | Source |
|---|---|---|---|
| `MACOS_CERT_P12` | `release` environment | base64 Developer ID Application `.p12` | `.github/workflows/release.yml` |
| `MACOS_CERT_PASSWORD` | `release` environment | its password | same |
| `MACOS_SIGN_ID` | `release` environment (optional) | signing identity name | same |
| `NOTARY_KEY` | `release` environment | App Store Connect `.p8` text | same |
| `NOTARY_KEY_ID` | `release` environment | key id | same |
| `NOTARY_ISSUER` | `release` environment | issuer id | same |
| `github.token` | automatic | draft release, SBOM API; `contents: write`, `id-token: write`, `attestations: write` only in the `release` job | same |

- All five signing/notary secrets or none: a partial set fails the job; none → ad-hoc signed, not notarized DMG.
- `ci.yml` uses no secrets, read-only `contents: read`, no `pull_request_target`; every checkout uses `persist-credentials: false`.
- The update-manifest signing key is deliberately **not** a CI secret (`src/freedive/update.py`: "signed with Ed25519 by a key that is NOT stored on GitHub").

## Unverified / open questions

- No tooling in the repository signs `freedive-update.json`; key generation, storage and rotation procedure for the Ed25519 update key must be defined for Freedive. `src/freedive/update_keys.json` currently holds no key.
- Keys passed through the brain's environment are visible to same-user processes that can read another process's environment (`/proc/<pid>/environ` on Linux; on macOS subject to OS restrictions). Not mitigated in code; same-user compromise is outside the model.
- On Linux the client process keeps `FREEDIVE_OWNER_TOKEN` in its environment for the run (`clients/linux/packaging/AppRun` exports it); only the brain pops it.
- Whether the brain log (`brain.log`) can contain request text unredacted was not traced line by line; `DiagnosticReport.swift` blanks quoted text when copying, which suggests it can.
