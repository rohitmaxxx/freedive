# Authentication and authorization

Freedive has **no user accounts and no server of its own**. Authentication is between local components (app, brain, MCP callers) and between the brain and model providers. Authorization is about **actions**: what the agent may do to the user's computer.

## 1. Local component authentication

### 1.1 Brain WebSocket (`/v1/session`)

Source: `src/freedive/server/__init__.py`, `src/freedive/cli.py` (`serve`).

- Listens on `--host` default `127.0.0.1`, `--port` default `8765`. Only path `/v1/session` is accepted; anything else closes with 1008.
- `listen(..., origins=[None])`: only connections **without** an `Origin` header are accepted, so a web page in a browser cannot open a session (test: `tests/test_server.py::test_brain_rejects_browser_origins_and_bad_handshakes`).
- The first message must be `session.create` within 10 s, else the socket closes.

### 1.2 Owner token and owner proof

Sources: `src/freedive/server/__init__.py` (`OWNER_TOKEN_ENV`, `take_owner_token`, `owner_proof`, `Hub.owner_proof`), `app/Sources/FreediveCore/BrainLaunch.swift` (`newOwnerToken`, `ownerProof`, `childEnvironment`), `app/Sources/FreediveClient/ClientSession.swift`, `clients/core/src/owner.rs`, `clients/windows/src/brain.rs`, `clients/linux/packaging/AppRun`.

1. The launcher (Mac app, Windows client, Linux AppRun) makes a fresh 32-byte random token per brain launch and passes it **only** in the child environment as `FREEDIVE_OWNER_TOKEN`.
2. The brain reads it once with `os.environ.pop` (so its own children never inherit it) and accepts it only if it is at least 32 characters.
3. The client sends `owner_nonce` (32–128 alphanumeric ASCII) and `owner_proof = hex HMAC-SHA256(token, "freedive owner app\n" + nonce)` in `session.create`. The raw token never crosses the socket; a legacy `owner_token` field is popped and ignored.
4. The brain compares with `hmac.compare_digest`, records the nonce (each proof is good once), and answers `HMAC-SHA256(token, "freedive owner brain\n" + nonce)` in `session.created`. The two role labels stop one side's proof being replayed as the other's.
5. The client opens nothing to a brain whose `session.created` lacks the expected proof (`ClientSession.swift` checks `owner_proof` with `BrainLaunch.proofsMatch`).
6. A brain started with a token (`owner_only`) closes every other session with `1008 "this brain serves only the app that started it"`. A brain started by hand (no token) serves any local client, but none of them is the owner.
7. If something the app did not start holds the brain port and auto-start is on, the app refuses to connect (`AppState.swift`, `BrainLaunch.foreignListenerNote`).

Tests: `tests/test_owner_token.py`, `app/Tests/FreediveClientTests/BrainProofTests.swift`, `app/Tests/FreediveAppTests/ForeignBrainTests.swift`, `app/Tests/FreediveCoreTests/BrainLaunchTests.swift`.

**What only the owner session may do** (`src/freedive/server/session.py`):

| Setting | Owner | Other client |
|---|---|---|
| `confirmations: false` | Honoured | Ignored (`create`: "only the app that started the brain turns them off"); `true` is accepted from anyone |
| `drive_consent: true` | Granted | Granted only when the brain's config has `drive_allowed = true` (`drive_consent`) |
| Live provider in `live.start` | Used as sent | Must pass `egress.check("live provider", ...)` |

### 1.3 Local control channel (MCP bridge to the app session)

Source: `src/freedive/server/__init__.py` (`socket_path`, `Hub.control`, `_start_windows_control`).

- **macOS/Linux:** a Unix socket at `~/.freedive/control-<port>.sock`. `~/.freedive` must be owned by the user and mode 0700; a directory that is group/other readable but not writable is tightened, anything else raises `PermissionError`. No token: the directory permission is the authentication.
- **Windows:** a loopback TCP port; port and a `secrets.token_hex(32)` token are written atomically to `~/.freedive/control-<port>.json` (protected only by the user profile's ACLs). Every request must carry the token (`hmac.compare_digest`), else `"unauthorized"`.
- Control requests act on the single connected app session; with more than one session the request is refused.

Tests: `tests/test_windows_control.py`, `tests/test_owner_token.py::test_mcp_control_still_reaches_the_apps_session`.

### 1.4 MCP server

Source: `src/freedive/mcp/__init__.py`.

- **stdio** (default): inherits the trust of the process that launched it.
- **HTTP** (`freedive mcp --http 127.0.0.1:PORT`): host must be exactly `127.0.0.1` (`run`), and `FREEDIVE_MCP_TOKEN` must be set to 32+ printable ASCII characters with no spaces. Every HTTP request must carry exactly one `Authorization: Bearer <token>` header, compared with `hmac.compare_digest`; otherwise `401`.
- MCP tools: `freedive_observe`, `freedive_run_task`, `freedive_task_status`, `freedive_tasks`, `freedive_act`, `freedive_point`, `freedive_decide`, `freedive_stop`, `freedive_set_mode`. `freedive_set_mode` cannot grant Drive ("Only the app can grant drive consent"); `freedive_act` lines go through the safety gate in the current mode. A provider or decider named in `freedive_run_task` must pass `egress.check` (`session.py` `call`).

### 1.5 Brain ↔ local processes it starts

- Codex CLI (`src/freedive/providers/chatgpt.py`) and agent status CLIs (`src/freedive/accounts.py`): found in known install folders or absolute PATH entries only, binary and folder must be owned by root or the user and not writable by others (`trusted_executable`), run with a trimmed environment (no API keys) and the home or an empty folder as working directory.
- Local model / speech servers: only loopback addresses count as local (`src/freedive/safety/egress.py` `_loopback_server`; `config._is_loopback`).

## 2. Provider credentials

Full detail in [secrets-management.md](secrets-management.md).

- The brain reads keys from environment variables at call time (`Config.api_key` in `src/freedive/config.py`, `DEFAULT_KEY_ENVS`). Config files only name the variable.
- macOS app: keys live in the login Keychain (service `ai.freedive.app`, account = env var name, `kSecAttrAccessibleWhenUnlocked`; `app/Sources/FreediveClient/KeychainWrite.swift`). The app hands only the selected provider's key, the Live model's key and `OPENAI_API_KEY` to the brain it starts (`BrainLaunch.brainKeyAccounts`), via the child environment only, after stripping inherited `*_API_KEY` variables (`BrainLaunch.childEnvironment`).
- Windows/Linux: the bundled brain inherits the shell's keys but runs with `--only-named-hosted`, so a key in the environment alone does not send data to a hosted safety checker or speech-to-text (`src/freedive/safety/egress.py` `keep_unnamed_local`, `clients/windows/src/brain.rs`, `clients/linux/packaging/AppRun`).
- Keys go to provider base URLs that pass `check_base_url`: http(s) only, no credentials in the URL, cleartext `http://` only to loopback unless `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1` (`src/freedive/config.py`; mirrored in `app/Sources/FreediveCore/KeyCheck.swift` `brainAllows`).

### ChatGPT / Codex sign-in

Source: `src/freedive/providers/chatgpt.py`, `src/freedive/accounts.py`, `app/Sources/FreediveCore/ChatGPTPlan.swift`, `app/Sources/FreediveCore/AgentAccounts.swift`.

- `chatgpt:` plans through the user's own `codex` CLI (`codex login`) in app-server mode over stdio. Freedive **never reads, copies or forwards Codex credentials**; sign-in state comes from `account/read` (account type and plan, no token) or `codex login status`, whose output is classified and dropped.
- Codex runs locked down: shell, apps, plugins, browser, computer use, image tools, sub-agents and web search off; every configured MCP server disabled (and verified off); read-only sandbox; approvals never granted; ephemeral threads; empty working directory. The model's only tool is `freedive_commands`, whose lines go through the normal safety gate.
- Claude Code sign-in is detected but not usable as a model (`accounts.py`: Anthropic's terms); it leads to an API key instead.

## 3. Authorization of actions

### 3.1 Input modes

Sources: `src/freedive/server/session.py` (`MODES`, `validate_mode`, `drive_consent`, `scripted_ok`), `app/Sources/FreediveCore/Protocol.swift` (`InputMode`), `app/Sources/FreediveCore/Commands.swift` (`isGuideSafe`), `protocol/README.md`, `src/freedive/server/dispatch.py` (`WireGate`).

| Mode | Posts input? | Where input goes | Gate behaviour |
|---|---|---|---|
| `dry-run` (default; always available) | No | Nowhere: every event planned, nothing posted | Gate runs with `live=False`: `confirm` is reported, not asked; `risk_check = "off"` is honoured only here |
| `guide` | No | Nothing: the client refuses every acting line (`isGuideSafe` allows only `say`, `done`, `note`, task lines, `wait`, `inspect`, `point`, drawing lines) | Gate runs as live, but acting lines are refused by the client regardless |
| `background` | Yes | Posted to the target app's process (not the real cursor); takeover uses the Standard pointer tolerance | Full gate, `mode="mutating"` forced |
| `drive` | Yes | The real mouse and keyboard, frontmost app | Full gate; requires Drive consent |

These are not a strict ladder: Guide is a non-acting mode like Dry-run, not a step between Dry-run and Background. Drive is the only mode gated by consent.

- `validate_mode`: a mode must be in `MODES` and in the modes the client declared; `drive` additionally requires `self.consent`, else `"drive requires explicit app consent"`.
- A `client.state` that withdraws `drive_consent` while in Drive stops the session and drops it to `dry-run`.
- Scripted (`fake:`) planners may act only in `dry-run`, `guide`, or `background` bound to a declared `target_app` (`scripted_ok`; otherwise `DryRunOnly`).
- Windows/Linux clients re-check every command's mode against the session (`clients/core/src/safety.rs` `check_mode`).
- CLI: `freedive run` is dry-run unless `--live`, which asks for confirmation in the terminal (skippable with `--yes-live`) and refuses if the acting lock is held (`src/freedive/cli.py`). Flag abbreviations are disabled (`allow_abbrev=False`) so `--yes` is not `--yes-live`.

### 3.2 "Allow Drive mode"

- Setting toggle in `app/Sources/FreediveApp/SettingsView.swift` (`state.driveConsent`: "Drive uses your real mouse and keyboard. Press Esc twice to stop."). The Drive segment is disabled until it is on (`app/Sources/FreediveApp/Components.swift`, `ModeSegments`).
- Sent as `drive_consent` in `session.create` / `client.state`; honoured from the owner session, or from any client only when the brain's own user config sets `drive_allowed = true` (`src/freedive/config.py`; `drive_allowed` is in `CWD_CONFIG_UNTRUSTED`, so a cloned repo's `./freedive.toml` cannot set it).
- Headless Swift client: `--drive-consent` is required for `--mode drive` (`app/Sources/freedive-client/Connect.swift`).

### 3.3 Safety gate verdicts

Source: `src/freedive/safety/gate.py` (`Verdict`, `SafetyGate.assess`, `ordered_verdict`, `finalize`), `src/freedive/server/dispatch.py` (`WireGate`).

`Verdict.action` is one of **`allow`**, **`confirm`**, **`deny`**. On the wire (`computer.safety.finished`) `deny` is sent as **`block`** (`WireGate.finalize`; schema `SafetyEvent.outcome` enum `["allow", "confirm", "block"]`).

Order (from the module docstring and `assess`):

1. **Hard deny** (`rule_check` → `text_rules`): `"dangerous shell text"` (`DENY_TEXT`: `rm -rf`, `sudo`, `mkfs`, `dd if=`, fork bomb, `diskutil erase`, `csrutil disable`, remote script piped/handed to a shell or interpreter; plus `windows_deny` for Windows clients), `"starts another Freedive agent with its checks off"`.
2. **Confirm by rule**: `DEFENDER_REASON` (`"changes Microsoft Defender's protection"`, Windows), `"starts another Freedive agent"`, `ESCAPED_REASON` (`"types text spelled in escape codes"`), `"multiline text presses Return"`, and key combos via `_combo`: `"deletes: …"` (`CONFIRM_COMBOS`, `WINDOWS_CONFIRM_COMBOS`), `"quits or closes: …"` (`CLOSE_COMBOS`, `WINDOWS_CLOSE_COMBOS`), `"sends: …"` (`SEND_COMBOS`, `WINDOWS_SEND_COMBOS`), `"opens Run or locks the PC: …"` (`WINDOWS_SYSTEM_COMBOS`).
3. **Fast path** (`fast_allow`): `allow` with `"fast path: …"` only for `press #N` / one plain line `type #N` into an ordinary named, non-secure text/search field outside a dialog, with no key or button held.
4. **Risk score** from the decider for `needs_risk_check` commands; failure/timeout uses the offline `LocalDecider`. `score >= risk_threshold` (default 0.6) → `confirm "risk X >= T"`; unusable score → `confirm "no usable risk score: …"` (fails closed).
5. **Floor** (`floor`): a target named with a risky word, or a non-cancel button in a risky dialog, or unknown focus for Space/Return, or Return in a field where it may send → `confirm`, whatever the score.
6. **Ordered re-check** (`ordered_verdict`): re-applies rules with keys actually held, checks the whole typed line on Return (`line_check`, cap `TYPED_LINE_CAP = 4000`), withdraws the fast path if a key is held.
7. **Confirmations off** (owner's setting or `--no-confirm`): every `confirm` becomes `allow` **except** quit/close shortcuts (`closes`). Deny rules still apply.
8. **Finalize**: in live modes a `confirm` asks the user. App: `confirm.request` with a 60 s countdown (`WireGate.ask`); no answer = not approved. CLI: `terminal_confirm`, `[y/N]`, 60 s, typeahead discarded (`src/freedive/safety/terminal.py`). Clients without UI deny every `confirm.request` (`clients/core/src/safety.rs` `ConfirmPolicy::Deny`). Approved → `allow "(confirmed by user)"`; otherwise → `deny "(not confirmed)"`.

A low risk score never overrides rules 1–2 or the floor.

### 3.4 OS permissions

Sources: `app/Resources/Freedive-Info.plist`, `app/Resources/Freedive.entitlements`, `app/Resources/Brain.entitlements`, `SECURITY.md`.

| Permission | Used for | Declared by |
|---|---|---|
| Screen Recording | Capturing frames | `NSScreenCaptureUsageDescription` |
| Accessibility | Posting input, reading element tables, takeover tap, password-field detection | `NSAccessibilityUsageDescription` |
| Microphone | Push to talk, Live mode | `NSMicrophoneUsageDescription`; entitlement `com.apple.security.device.audio-input` |
| Apple Events (Automation) | Controlling apps on request | `NSAppleEventsUsageDescription`; entitlement `com.apple.security.automation.apple-events` |
| Speech Recognition | On-device fallback transcription | `NSSpeechRecognitionUsageDescription` |
| Input Monitoring | Listen-only tap (CLI, and app only if macOS asks) | `SECURITY.md` |

- The app is **not sandboxed** (`com.apple.security.app-sandbox = false`): posting CGEvents and driving other apps through Accessibility is impossible inside the App Sandbox.
- The bundled brain runs with the hardened runtime and no extra entitlements (`Brain.entitlements`); `scripts/dmg_brain.py` adds `com.apple.security.cs.disable-library-validation` for **ad-hoc builds only**.
- Grants are tied to the bundle ID `ai.freedive.app` and code signature; a stable signing identity keeps them across rebuilds (`scripts/install.sh`).
- CLI: grant permissions only to the terminal that runs `freedive run`.

## Unverified / open questions

- Linux has no credential store integration in code; keys come from the shell environment only. Whether a Secret Service integration is planned is not stated.
- The Windows control-file directory (`~/.freedive`) is created without explicit ACLs (`socket_path` on win32); protection relies on default profile ACLs. Not verified on a hardened or shared Windows host.
- A brain started by hand (`freedive serve`, `make brain`) has no owner token, so any local process that can reach the port can open a non-owner session and plan on the user's keys. The code treats this as intended for development; it is not flagged at runtime.
