# Backend architecture: the Python brain

The brain is the `freedive` Python package in `src/freedive/`. It has three jobs:

- Plan: stream command lines from a model.
- Check: put every line through the safety gate.
- Serve: talk to OS clients over WebSocket, or run alone from the CLI.

The package installs one console script, `freedive = freedive.cli:main` (`pyproject.toml`).

## Package map

| Module / package | Responsibility | Main entry points | Depends on |
|---|---|---|---|
| `cli.py` | Argument parsing and every subcommand (`run`, `doctor`, `models`, `replay`, `bench`, `serve`, `speech-model`, `mcp`, `update`, `notes`) | `main()`, `build_parser()`, `cmd_*` functions, `serve_notes()`, `exit_with_app()` | almost everything (imported lazily per command) |
| `config.py` | Typed config from TOML, env and flags. Key lookup from env at call time. Base-URL checks. | `Config`, `load_config()`, `split_spec()`, `check_base_url()`, `ws_proxy()`, `CWD_CONFIG_UNTRUSTED` | `safety.egress`, `redact` |
| `server/__init__.py` | WebSocket listener, owner-token proof, control channel for MCP | `serve()`, `Hub`, `socket_path()`, `take_owner_token()`, `owner_proof()` | `server.session`, `websockets` |
| `server/session.py` | One client connection: modes, frame ring, audio, tasks, Live, the MCP operations | `Session.create/receive/start/plan/stop/close/call`, `live_start`, `insert_answer` | `brain`, `safety`, `audio`, `live`, `point`, `tasks`, `instant`, `draw`, `elements`, `app_notes` |
| `server/dispatch.py` | Bridge from the planner loop to an acknowledging client | `SessionBrain` (subclass of `Brain`), `WireGate` (subclass of `SafetyGate`), `WireSink` (subclass of `Executor`), `MissingKey`, `DryRunOnly` | `brain.loop`, `safety.gate`, `act.executor` |
| `server/routines.py` | Session-only routine catalog, matching and gated replay | `catalog()`, `match()`, `replay()`, `handoff()` | `tasks.routines` |
| `brain/loop.py` | The planner loop: per turn, newest frame, then context, then streamed model reply, then per-line dispatch. Done verification, repeat guard, interrupts. | `Brain.run()`, `Brain.raw()`, `BrainConfig`, `RunResult`, `timing_table()` | `providers`, `decide`, `safety`, `act`, `commands`, `draw`, `tasks`, `telemetry` |
| `brain/prompt.py` | System prompt per platform and mode (normal, Guide, draw, elements, pointer, language). Per-turn context. | `system_prompt()`, `build_context()`, `BACKGROUND_HINT` | `commands` |
| `brain/stream_guard.py` | Runs each streamed line exactly once across retries and reconnects | `StreamGuard` | `providers.base.Delta` |
| `commands.py` | The line grammar and an incremental parser | `parse_line()`, `LineParser`, `Command`, verb sets (`MUTATING`, `GUIDE_VERBS`, …) | `draw`, `act.keys`, `open_links` |
| `draw.py` | Drawing lines (box, arrow, card, answer, ink …), their limits and feedback | `DRAW_VERBS`, `EVENT_KINDS`, `feedback_line()` | none |
| `instant.py` | A small English and Spanish grammar matched before any model call ("scroll down", "next tab") | `match()`, `plan()`, `InstantError` | `commands` |
| `elements.py` | Accessibility element tables from `ax.elements` | `ElementStore` | none |
| `providers/` | Planner adapters: `vendor:model` mapped to a streaming `Provider` | `get_provider()`, `VENDORS`, `Provider.stream()` | `httpx`, `websockets` |
| `decide/` | Small typed judgments: predicate, choice, score | `get_decider()`, `Question`, `Answer`, `Decider.decide()` | `providers` |
| `safety/gate.py` | The allow / confirm / deny gate | `SafetyGate.assess/finalize/check`, `Verdict`, `terminal_confirm()` | `decide`, `commands` |
| `safety/egress.py` | Which providers and deciders a caller may choose. Keeps jobs local for a local planner. | `check()`, `is_local()`, `keep_local()`, `keep_unnamed_local()` | `config` |
| `safety/acting.py` | One acting agent per user, enforced with a file lock | `acting()`, `AgentActing`, `LockUnavailable` | none |
| `safety/killswitch.py` | Esc twice within 1 s | `KillSwitch` | none |
| `safety/terminal.py` | Terminal prompts that discard type-ahead first | `ask_line()` | none |
| `act/` | Local input for the CLI: events, key codes, Quartz or SendInput backends, the input monitor, AX helpers, focus | `Executor`, `make_input_backend()`, `UserInputMonitor`, `element_chain()`, `make_front_app()` | `pyobjc` (macOS), ctypes (Windows) |
| `capture/` | Local screen capture for the CLI and the MCP fallback | `Capturer`, `make_backend()` (ScreenCaptureKit or mss), `FrameRing`, `ChangeGate`, `pick_display()` | `pyobjc`, `mss`, `pillow` |
| `audio/` | Speech-to-text, VAD, voice pipeline, early transcription, on-device models | `make_stt()`, `VoicePipeline`, `EarlyTranscriber`, `local_speech.install/remove/problem` | `httpx`, optional `onnx-asr` |
| `live/` | Live mode: one always-on realtime model that calls tools (`act`, `find`, `check`, `say`, `draw`, `task`) | `LiveAgent`, `make_backend()`, `Resolver`, `ProviderGrounder`, `fallbacks()` | `providers.gemini_live`, `websockets` |
| `point/` | The pointer lane (Dexter): one instruction becomes mouse lines | `get_pointer()`, `pointer_url()`, `DexterPointer`, `wire` (msgpack protocol 106) | `msgpack`, `websockets` |
| `mcp/__init__.py` | MCP tools over stdio or loopback HTTP | `build()`, `run()`, `Bridge`, `LocalHTTP` | `mcp` (FastMCP), `server` |
| `tasks/__init__.py` | SQLite task store: tasks, notes, history | `TaskStore` | `sqlite3` |
| `tasks/routines.py` | Portable routine steps recorded from acknowledged tasks | `Recording`, `Routine`, `RoutineError` | none |
| `update.py` | Finds, downloads and verifies signed releases from GitHub | `check()`, `download()`, `cmd_update()`, `add_parser()` | `cryptography` |
| `catalog.py` | Public model lists from OpenRouter and Vercel, cached for 24 h | `load()`, `to_json()` | `httpx` |
| `app_notes.py` | Per-app notes stored in `app-notes.json` | `AppNotes` | none |
| `app_status.py` | Reads the app's `readiness.json` for `doctor` | `check()` | none |
| `accounts.py` | Sign-in state of the Codex, Claude and agy CLIs, by category only | `detect()`, `summary()` | `providers.chatgpt` |
| `datadir.py` | Read-only report on the data folder for `doctor` | `report()`, `stores()` | `app_notes`, `sqlite3` |
| `privacy.py` | Heuristic frame guard: lit pixels outside the target's windows | `FrameGuard`, `check()` | `pillow` |
| `redact.py` | Removes keys and tokens from error text before it is shown or logged | `redact()`, `error_text()`, `redact_provider_text()` | none |
| `telemetry.py` | Local JSONL run logs | `Telemetry`, `iter_run()` | `clock` |
| `clock.py` | The session clock and the six per-action clocks | `SessionClock`, `ActionTiming` | none |
| `first_model.py` | Reference rule for the default model (mirrors `ModelChoice.swift`). Imported only by tests (see open questions). | `pick()`, `default_spec()` | `model_picks.json` |
| `platforms.py`, `open_links.py`, `tlds.py`, `console.py`, `types.py`, `_win32.py` | OS names, URL rules for `open`, the IANA TLD list, terminal width, shared `Frame` type, Win32 helpers | n/a | n/a |
| `bench_live.py` | `freedive bench live`: Live mode against the planner on FixtureApp | `bench_live()` | `server`, `privacy` |
| Data files | `model_picks.json` (benchmark defaults), `tested_models.json` (models marked "tested"), `update_keys.json` (update public keys) | package data (`pyproject.toml`) | n/a |

### Dependency direction

```mermaid
flowchart TD
    cli --> server
    cli --> brain
    cli --> update
    cli --> mcp
    mcp --> server
    server --> brain
    server --> live
    server --> audio
    server --> point
    brain --> providers
    brain --> decide
    brain --> safety
    brain --> act
    brain --> commands
    safety --> decide
    live --> providers
    live --> decide
    decide --> providers
    providers --> config
    safety --> config
```

## CLI

`cli.build_parser()` uses `_ExactArgs`, an `ArgumentParser` with `allow_abbrev=False`. Flags cannot be abbreviated, so for example `--yes` is not accepted for `--yes-live`.

`--version` prints `freedive <version>`.

**Shared flags (`common`)**, used by `run`, `doctor` and `bench`:

| Flag | Meaning |
|---|---|
| `--config PATH` | A TOML config. It replaces both default config paths and gets full trust. |
| `--key-env VENDOR=ENV` | Read the vendor's key from that env var (repeatable). |
| `--display N` | 0 means the display under the cursor; N means the Nth display. |
| `--exclude-app BUNDLE_ID` | Hide an app from capture (macOS, repeatable). |
| `--capture-backend auto\|sck\|mss` | The capture backend. |

| Subcommand | Flags | What it does |
|---|---|---|
| `run` | shared flags, plus `--provider`, `--decider`, `--text`, `--voice`, `--voice-file WAV`, `--stt`, `--stt-language CODE`, `--dry-run` (default) or `--live` (mutually exclusive), `--yes-live`, `--max-turns`, `--fps`, `--runs-dir`, `--no-tap`, `--no-confirm`, `--quiet` | Runs one task with local capture and input. `--live` refuses a `fake:` provider. On Windows, `--live` refuses `--no-tap`. Without `--yes-live`, the user must type `live` to continue. A decider with no key falls back to `local`. Exit codes: 0 for `done`, `asked` or `max_turns` (also `unverified` in dry-run); 1 for any other status; 2 for usage errors; 3 for speech-to-text or voice-decision failure; 130 for Ctrl+C. |
| `doctor` | shared flags, plus `--ping`, `--ping-spec SPEC` (repeatable), `--stt`, `--stt-language` | Reports and suggests fixes for: permissions, the app's `readiness.json`, displays, which key env vars are set (names only), local servers (Ollama, LM Studio, vLLM `/models`), the data folder, the selected key (also from the app's UserDefaults and Keychain), whether a brain listens on `127.0.0.1:8765`, the pointer lane, voice, the ChatGPT plan, and agent CLI sign-ins. `--ping` sends a tiny prompt to each keyed provider. |
| `models` | `--config`, `--provider openrouter\|vercel` (required), `--vision`, `--tools`, `--json`, `--refresh` | Lists a provider's public model catalog. No key is sent. The cache is kept for 24 h. |
| `replay` | `run` (a file or a directory; default `runs`) | Prints a JSONL run log and its timing table. Given a directory, it uses the newest `*.jsonl`. |
| `bench` | shared flags, plus `target` (`capture` (default) or `live`), `-n`, `--provider`, `--provider-n`; for `live`: `--runs`, `--modes`, `--clients`, `--live-provider`, `--planner`, `--decider`, `--stt`, `--freedive PATH` (the native client), `--fixture`, `--wav`, `--timeout`, `--pause`, `--out-dir`, `--json` | Measures capture and provider latency, or compares Live mode with the planner on FixtureApp (macOS only). |
| `serve` | `--host` (default `127.0.0.1`), `--port` (default 8765), `--provider`, `--decider`, `--stt`, `--config`, `--app-provider SPEC`, `--stt-language`, `--runs-dir`, `--pointer`, `--only-named-hosted` | Runs the WebSocket brain. Prints startup notes (`serve_notes`): decider and speech-to-text fallbacks, and where the key came from. `--runs-dir` turns on per-session JSONL logs. `--only-named-hosted` keeps any decider or speech-to-text the user did not name on this computer. |
| `speech-model` | `action` (`install`, `status` or `remove`), `model` (`parakeet:v3` (default), `canary:180m-flash`, `whisper:small` or `whisper:turbo`) | Manages on-device speech models. Prints short machine-readable lines (`progress 0.42`, `ready`, `missing`, `error …`, `needs-runtime`, `unavailable`). SIGTERM cancels an install. |
| `mcp` | `--http HOST:PORT` (the host must be `127.0.0.1`) | Runs the MCP server over stdio, or over streamable HTTP with a bearer token. |
| `update check` / `update download` | `--json`, `--current VER`, `--platform macos-arm64\|windows-x64\|linux-x86_64`; `download` adds `--to DIR` (required) and `--progress` | See [Update mechanism](#update-mechanism). Exit 0 for any answer, 1 for an error. |
| `notes` | `--config`, `--json`; subcommands `list` (default), `add APP TEXT`, `remove APP`, `clear` | Per-app notes. `--json` prints one object, `{ok, error, app, apps, enabled}`, which the app reads. |

`main()` maps a `ConfigError` to exit 2.

## Config system

Source: `src/freedive/config.py`.

**Precedence (later wins):** built-in defaults, then `~/.config/freedive/config.toml`, then `./freedive.toml`, then the environment, then CLI flags.

- `--config PATH` replaces both files and gets full trust.
- `serve --app-provider` adds the app's planner choice after the flags (`_app_provider`). The user's config wins only when it names the same service. Through OpenRouter or Vercel, the service is the model's company.
- Config files are capped at 1 MiB and parsed as UTF-8 with an optional BOM.

**The working-directory file `./freedive.toml` is untrusted.** It may not set any key in `CWD_CONFIG_UNTRUSTED`:

- `base_urls`, `keys`, `key_envs`
- `provider`, `decider`, `stt`, `stt_early`, `live_provider`, `grounder`
- `allowed_providers`, `allowed_deciders`
- `risk_check`, `risk_threshold`, `risk_timeout_s`, `risk_fast_path`, `confirmations`, `drive_allowed`
- `pointer`, `dexter_url`, `dexter_allow_cleartext`, `pointer_guard_box`
- `codex_bin`, `reasoning_effort`
- `data_dir`, `runs_dir`, `log_sessions`, `display`, `app_notes`

Its `exclude_bundle_ids` can only add to the trusted list, never replace it. The loader drops untrusted keys with a warning on stderr.

**Environment rule.** Every non-internal field whose value is not a table can be set with `FREEDIVE_<FIELD>`, the field name upper-cased (for example `FREEDIVE_MAX_TURNS=6`). Values are coerced as follows:

- bool: true for `1`, `true`, `yes` or `on`
- int and float: parsed. Non-finite values are rejected with a `ConfigError`.
- list: comma-separated, with whitespace trimmed

The table fields `key_envs`, `base_urls` and `ollama` cannot be set from the environment. Also:

- `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL`, `FREEDIVE_POINTER_GUARD_BOX` and `FREEDIVE_DEXTER_ALLOW_CLEARTEXT` are applied a second time, only when non-empty (`FREEDIVE_ENVS`).
- Per vendor, `FREEDIVE_<VENDOR>_BASE_URL` overrides the base URL at call time. The vendor name is upper-cased with `-` replaced by `_`, for example `FREEDIVE_OLLAMA_BASE_URL` or `FREEDIVE_WHISPER_LOCAL_BASE_URL` (`Config.base_url_unchecked`).

**API keys are never stored in config.** Config only names the env vars to read: `key_envs`, `[keys] vendor = "ENV"`, or `--key-env`. `Config.api_key(vendor)` reads them when called. `Config.public_dict()` is what goes into logs; it holds env var names, never values.

### Every config field

| Field | Default | Meaning |
|---|---|---|
| `provider` | `openrouter:anthropic/claude-haiku-5.5` | Planner spec, `vendor:model` |
| `decider` | `openai:gpt-6-luna` | Decider spec (risk, done and replan checks) |
| `dry_run` | `true` | The CLI sets it to false with `--live` |
| `max_edge` | 1280 | Longest frame edge in pixels (CLI capture) |
| `fps` | 4.0 | Capture rate cap (CLI capture) |
| `jpeg_quality` | 70 | JPEG quality |
| `change_threshold` | 1.5 | Mean absolute difference on a gray thumbnail that counts as a change |
| `heartbeat_s` | 2.0 | Keep a frame at least this often, changed or not |
| `ring_size` | 8 | Frames kept in the ring (at least 1) |
| `display` | 0 | 0 means the display under the cursor; N means the Nth |
| `exclude_bundle_ids` | `[]` | Apps hidden from capture |
| `max_turns` | 0 | 0 means the mode default: 10 in Drive and CLI `--live`, 6 otherwise (`turns_for`) |
| `max_seconds` | 120.0 | Time limit per task |
| `max_tokens` | 600 | Output tokens per planner turn |
| `frames_per_turn` | 1 | Frames sent per turn (at least 1) |
| `app_response_timeout_s` | 1.5 | How long to wait for the screen to react |
| `coordinate_space` | `auto` | `auto`, `pixels` or `norm1000` |
| `risk_threshold` | 0.6 | Normalized risk at or above which the gate asks |
| `risk_timeout_s` | 2.5 | Time limit for the decider's risk call |
| `risk_check` | `mutating` | `mutating` or `off`. The server honors `off` only in dry-run (`WireGate`); see open questions about the CLI. |
| `risk_fast_path` | `true` | Element-field fast path, see the safety gate below |
| `confirmations` | `true` | False: only quit and close shortcuts ask |
| `allowed_providers` | `[]` | Extra planner specs an MCP caller may pick. `*` allows any. |
| `allowed_deciders` | `[]` | The same, for deciders |
| `drive_allowed` | `false` | Whether clients other than the owner app may use Drive |
| `pointer` | `""` | `""`, `dexter` or `dexter:ws://host:port/ws` |
| `dexter_url` | `""` | The Dexter server URL |
| `pointer_max_seconds` | 20.0 | Time limit per pointer instruction |
| `pointer_max_presses` | 2 | Retry cap when the screen shows no effect |
| `pointer_guard_box` | `""` | `x0,y0,x1,y1`. Frames lit outside it are refused. |
| `dexter_allow_cleartext` | `false` | Allow `ws://` to a non-loopback Dexter host |
| `stt` | `openai:gpt-4o-mini-transcribe` | Speech-to-text spec |
| `stt_language` | `""` | ISO 639-1 code; empty means detect |
| `partial_every_s` | 1.0 | Partial transcripts (CLI `--voice`) |
| `stt_early` | `auto` | `auto` (local speech-to-text only), `on` or `off` |
| `live_provider` | `gemini-live:gemini-live-1` | Live mode model |
| `grounder` | `gemini-computer-use:gemini-3.5-flash-lite` | Live target grounding. `""` means accessibility only. |
| `live_silence_ms` | 300 | Silence at end of speech before the Live model answers |
| `codex_bin` | `""` | Absolute path to `codex`. Empty means search for a trusted one. |
| `codex_effort` | `low` | Codex reasoning effort per turn |
| `ollama` | `{}` | TOML table `[ollama] think = bool \| [models]` |
| `reasoning_effort` | `""` | Sent to OpenAI-compatible servers when set |
| `runs_dir` | `runs` | JSONL run logs. The path is relative to the working directory. |
| `log_sessions` | `false` | `serve`: one log per app session |
| `data_dir` | `~/.freedive` | Data folder |
| `app_notes` | `true` | Whether per-app notes are sent to the model |
| `key_envs` | see [integrations.md](integrations.md) | Vendor to env var names (TOML `[keys]` adds to it) |
| `base_urls` | see [integrations.md](integrations.md) | Vendor to base URL (TOML `[base_urls]`) |

Internal fields, set by `load_config` only:

| Field | Meaning |
|---|---|
| `named` | The settings the user chose |
| `kept_local` | Notes on what `keep_local` changed |
| `provider_note` | How the app's and the user's planner choices met |

**Validation.** `load_config` rejects:

- a blank `data_dir` or `runs_dir`
- `ring_size` below 1
- `max_turns` below 0
- `frames_per_turn` below 1
- an unknown `stt_early`

`check_base_url` refuses a base URL that:

- contains credentials
- uses a scheme other than http(s)
- uses cleartext `http://` to a non-loopback host, unless `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1`

**Keep local.** `safety.egress.keep_local` runs at the end of `load_config`. When the planner runs on this computer (Ollama, LM Studio, vLLM or OpenAI-compatible on loopback, or `fake`), and the user did not name a decider or speech-to-text, the decider becomes `local` and `stt` becomes `off`.

## Planner and decider model split

| Role | Config | Interface | Called for |
|---|---|---|---|
| **Planner** | `provider` | `Provider.stream(messages, images=…, tools=…, max_tokens=…)` yields text deltas (`providers/base.py`) | One streamed reply per turn. The brain parses complete lines as they arrive, so the first click can run while the model is still writing. |
| **Decider** | `decider` | `Decider.decide(questions, text=…, images=…)` returns typed `Answer`s (`decide/base.py`) | Five standard questions (`decide/base.py`): `risk` (score; the safety gate, per mutating line), `step_done` (predicate; verifies `done`, and also an early check that can end a run without another turn), `needs_replan` (predicate; live mode), `target` (choice; resolves "this" or "that"), `addressed_to_agent` (predicate; CLI voice) |

- Decider backends: `local` (offline keyword heuristics, the fallback), `openai` (Decisions API), `gemini-decision` (Gemini Decisions API), `structured:<provider spec>` (JSON from any planner provider), `jev` (TypeSafe, direct or through OpenRouter), `nemotron` (self-hosted, text only), and `fake`.
- The gate always keeps `LocalDecider` as a fallback. If the remote decider fails or times out, the local score is used. If the remote decider answers with nothing usable, the gate asks the user (`safety/gate.py` `risk()`).
- A missing decider key falls back to `local` both in `run` (`_run_async`) and in `serve` (`serve_notes`).
- Live mode adds a third model: a realtime voice-and-screen model (`live_provider`). It also uses a grounding model (`grounder`) to find spoken targets.

## Safety gate flow

Sources: `src/freedive/safety/gate.py` (module docstring and `SafetyGate`), and `src/freedive/server/dispatch.py` (`WireGate`).

```mermaid
flowchart TD
    L[Parsed line] --> R1{Hard deny rules?<br/>shell text, terminal sudo,<br/>agent with checks off}
    R1 -- yes --> DENY[deny]
    R1 -- no --> R2{Always-confirm rules?<br/>delete/quit/close/send combos,<br/>multi-line text}
    R2 -- yes --> CONF[confirm]
    R2 -- no --> NR{needs_risk_check?<br/>mutating verbs, focus keys,<br/>held keys/mouse}
    NR -- no --> ALLOW[allow]
    NR -- yes --> FP{fast path?<br/>press #N / type #N plain line<br/>into a named text field}
    FP -- yes --> ALLOW
    FP -- no --> RISK[Decider risk score<br/>timeout risk_timeout_s<br/>local fallback]
    RISK --> TH{score missing or >= threshold?}
    TH -- yes --> CONF
    TH -- no --> FL{Floor: target named Send/Delete/Pay,<br/>unknown focus for Space/Return,<br/>Return in a text area that may send}
    FL -- yes --> CONF
    FL -- no --> ALLOW
    CONF --> ORD[ordered_verdict in command order:<br/>held keys re-checked, typed-line check on Return,<br/>confirmations off -> allow except quit/close]
    ALLOW --> ORD
    ORD --> FIN{confirm and live?}
    FIN -- yes --> ASK[Ask: confirm.request to client<br/>or terminal y/N, 60 s timeout = no]
    ASK -- approved --> ALLOW2[allow]
    ASK -- denied/timeout --> DENY
    FIN -- no --> OUT[verdict]
```

Key points:

- **Concurrent assessment.** `assess()` runs for each streamed line while the model is still writing. `finalize()` runs in command order. `TypedLine` keeps the text typed since the last Return for the whole session. On Return, the deny rules check that whole line (`line_check`).
- **Server specifics (`WireGate`):**
  - `risk_check="off"` applies only in dry-run. In Background and Drive the mode is always `mutating`.
  - The held-key set is the union of keys the gate approved and keys the client reports in `client.state.held`.
  - A confirm sends `confirm.request` (60 s countdown) and sets the label to "Waiting for you". A timeout counts as a denial.
  - `computer.safety.finished` reports the outcome, mapping `deny` to `block`.
- **Only the owner app can turn confirmations off.** `session.create.confirmations=false` takes effect only for the owner session. Any client can turn them on.
- **Deny rules are per platform.** Windows clients get the Windows shell deny rules, Shift+Delete confirm, and system combos (`platforms.py`).
- **Dry-run never asks.** A `confirm` verdict is reported as "would ask" and the run continues.

Other guards, outside the gate:

| Guard | Where | Behavior |
|---|---|---|
| Acting lock | `safety/acting.py` | Real input requires the lock on `~/.freedive/acting.lock`. A second acting run fails with `AgentActing`. |
| Kill switch | `safety/killswitch.py`, `act/interrupt.py` | Esc twice within 1 s (CLI). The app sends `computer.input.nack` scope `escape`. |
| Guide refusal | `brain/loop.py` `refuses()`, `WireSink.execute` | Guide mode runs only `GUIDE_VERBS`. |
| Background and Private Drive | `brain/loop.py` (`global_shortcut`, `private_drive_shortcut`) | System shortcuts are refused with feedback to the model. |
| Repeat guard and refused-turn limit | `brain/loop.py` | Runs that go nowhere stop with status `stuck`. |
| Stale target | `server/dispatch.py` `stale()` | A pixel line planned on an old frame whose target region changed gets `stale_target`. |
| Scripted model | `server/dispatch.py` `DryRunOnly` | `fake:` acts only in dry-run, in Guide, or in Background with a declared target app. |
| Windows Drive typing cap | `server/dispatch.py` `type_too_long` | A `type` line over 1,000 characters is refused. |
| Egress check | `safety/egress.py` `check()` | MCP `run_task` provider and decider, and a non-owner `live.start` provider, must be configured or local. |

## Background tasks and concurrency

The brain is a single asyncio process. Its concurrent work:

| Work | Where | Notes |
|---|---|---|
| One planner job per session | `Session.job` (`asyncio.create_task(self.plan(...))`) | There is only one acting turn per session (`turn_busy`/`idle`). A second request while busy raises "busy, stop the active task first", which reaches the client as `bad_event`. |
| Task list | `TaskStore` (in-memory SQLite in `serve`; `data_dir/tasks.sqlite` in `run`) | Status is `active`, `queued` or `done`. The model can `task add/activate/done` and `note`. Task ids come from a per-process random block (`server/__init__.py` `_task_id_start`), so ids are never reused across reconnects or restarts. |
| Live delegate | `live/agent.py` `task op=delegate` | The Live model hands a long job to the planner and keeps talking. A watcher posts a note when the job ends. |
| MCP `run_task` | `Session.call("run_task")` | Starts a task and returns at once. The caller polls `task_status`. `outcome` is `completed`, `needs_input`, `stopped` or null. |
| Transcription | `Session.transcription` | One push-to-talk at a time. A second one gets `audio_busy`. |
| Early transcription | `audio/early.py` `EarlyTranscriber` | Starts speech-to-text in the pause before release. |
| Provider warm-up | `Session.warm_provider` | For `chatgpt`/`codex`, starts the Codex app-server when the session is created. |
| Capture thread (CLI, MCP fallback) | `capture/capturer.py` | A background thread fills `FrameRing`. |
| Input monitor (CLI) | `act/interrupt.py` | Listen-only event tap or hooks. Feeds the kill switch and interrupts. |
| Exit-with-app watcher | `cli.exit_with_app` | A daemon thread on stdin. |

"Background" is also an **input mode**: input goes to the target app's process without moving the user's pointer. That is a client feature. The brain only adapts the prompt (`BACKGROUND_HINT`) and refuses global shortcuts in that mode.

## MCP server

Source: `src/freedive/mcp/__init__.py`.

- **Transport.**
  - Default: stdio (`FastMCP`, server name `freedive`).
  - `--http 127.0.0.1:PORT`: streamable HTTP, stateless. The host must be `127.0.0.1`. `FREEDIVE_MCP_TOKEN` must be at least 32 printable ASCII characters with no spaces. Every HTTP request must carry exactly one `Authorization: Bearer <token>` header, compared in constant time; anything else gets a 401.
- **Bridge.** Each tool call opens the brain's control channel:
  - POSIX: the unix socket `~/.freedive/control-<FREEDIVE_PORT or 8765>.sock`.
  - Windows: the loopback port and token from `control-<port>.json`.
  - It sends one JSON line `{op, ...args}` and reads one JSON line back: `{value}`, `{error}` or `{offline: true}`.
  - The control channel serves exactly one connected app session. With more than one, the error is "connect only one app for MCP control".
  - If no brain or app is connected, the bridge creates a local in-process `Session(load_config())`. It captures the screen itself and, having no client, executes through `DryRunBackend`, so it is dry-run only.
- **Tools.** `freedive_observe`, `freedive_run_task`, `freedive_task_status`, `freedive_tasks`, `freedive_act`, `freedive_point`, `freedive_decide`, `freedive_stop`, `freedive_set_mode`. Parameters are in [../api/protocol.md](../api/protocol.md#mcp-tools).
- **Limits.**
  - MCP tasks start with origin `model`, never `user`.
  - A provider or decider named by the caller must pass `egress.check`.
  - MCP cannot grant Drive consent.

## Update mechanism

Source: `src/freedive/update.py`. Nothing in it runs on its own. The app, or `freedive update`, calls it after the user asks, or from the app's opt-in daily check.

1. **Check.**
   - Before any network call, load the Ed25519 public keys from `update_keys.json`. With no keys, return `status: no_key`.
   - Send one GET to `https://api.github.com/repos/rohitmaxxx/freedive/releases?per_page=20` with only `Accept` and `User-Agent: Freedive-update-check`.
   - Pick the newest release that is not a draft or prerelease, has a `vX.Y.Z` tag strictly newer than the current version, and has both `freedive-update.json` and `freedive-update.json.sig` assets.
2. **Verify.**
   - Fetch the manifest (at most 64 KiB) and its signature (at most 4 KiB).
   - Verify the Ed25519 signature before parsing the manifest.
   - Parse it strictly (schema 1).
   - Refuse a tag mismatch and any downgrade.
3. **Download.**
   - Run the check again, then stream the platform asset into `--to DIR`, created with mode 0700.
   - Stop as soon as the bytes exceed the manifest's `size`.
   - Keep the file only when the size and SHA-256 match; otherwise delete the partial file.
4. **Transport rules.** HTTPS only, to `github.com`, `api.github.com`, `objects.githubusercontent.com` or `release-assets.githubusercontent.com`. At most 5 redirects, each checked. The size caps above apply to every fetch.
5. **Tests.** `FREEDIVE_UPDATE_TEST_FEED` (loopback `http://127.0.0.1:PORT` only) and `FREEDIVE_UPDATE_TEST_KEYS` point it at a local fake feed.

Platforms: `macos-arm64` (the manifest includes `team_id`), `windows-x64` (`publisher`), `linux-x86_64`. Installing the downloaded file is the client's job (`app/Sources/FreediveCore/UpdateInstall.swift`).

## Unverified / open questions

- **`update_keys.json` ships with an empty key list** (`{"schema": 1, "keys": []}`). As shipped, `update check` always returns `no_key` and `download` always fails. Freedive needs its own Ed25519 key pair, with the public key added to this file. `update.py` says a script, `scripts/export_public.py`, rewrites `FEED_REPO`. That script is not in this repository, so `FEED_REPO` must be edited by hand.
- **CLI `run --live` reads `risk_check` as configured.** In the server, `WireGate` forces `mutating` outside dry-run. In `cli._run_async`, `SafetyGate(mode=cfg.risk_check, …)` takes the value as given, so `FREEDIVE_RISK_CHECK=off` with `run --live` skips risk scoring. The deny and confirm rules still apply. The working-directory config cannot set this field; the environment and the user config can.
- `first_model.py` is imported only by tests. Its rule is duplicated in Swift (`ModelChoice.swift`). The brain's own default is `Config.provider`.
- `session.created.brain` is hard-coded as `"freedive/0.2"` (`server/session.py`), while the package version is 0.3.0.
- These docs did not trace how `serve --host 0.0.0.0` interacts with the owner token for remote clients.
