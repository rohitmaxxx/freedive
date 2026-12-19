# Feature parity report: Freefall v0.3.0 → Freedive

_Generated 2026-12-19._ **Original** is Freefall at commit `67d3757`, imported unchanged (with `git archive`) as the baseline; the baseline suites ran on that unchanged import before any Freedive change.
**Freedive** is this tree after the rename, redesign and governance work. Both sides ran the same test suites on the
same machine.

**Summary.** No feature was removed, and every feature in the inventory is present in Freedive. Every automated
suite passes on both sides with the same counts. That is not the same as 100% verified parity: 8 features have no
automated test, 6 need real credentials, and 109 are proven only through offline fakes of hosted services. Those
are listed below, not rounded up.

## Test suites, before and after

| Suite | Original (baseline) | Freedive | Notes |
|---|---|---|---|
| Python brain (`pytest`) | 5,256 collected; 5,211 passed, 45 skipped, 0 failed | 5,256 collected; 5,211 passed, 45 skipped, 0 failed | Skips are platform/env-gated (Windows-only, opt-in e2e) |
| Swift app (`app/scripts/test.sh`) | 702 tests in 74 suites, all passed | 702 tests in 74 suites, all passed | Two timing tests flaked once under heavy concurrent load, then passed 3 of 3 in isolation and in the final full run |
| Rust clients (`cargo test`) | 334 passed, 0 failed, 1 ignored | 334 passed, 0 failed, 1 ignored | |
| Windows type check (`make check-windows`, `-D warnings`) | not run | pass | |
| Linux type check (`make check-linux`) | not run | pass | |
| Clippy, macOS and Windows targets (`-D warnings`) | not run | pass, 0 warnings (macOS host and `x86_64-pc-windows-msvc`) | Ran with the pinned 1.98.1 toolchain |
| Lint (`make ci-style`: ruff, ruff format, cargo fmt) | not run | pass (454 Python files formatted) | |
| Leak and conflict scans | not run | pass | |
| End to end: demo brain ↔ Rust client (simulated desktop) | not run | pass: 5 commands `ok=true`, dry run, "hosted services: none" | |

Tests changed during the replication, and why:

| Test | Change | Justification |
|---|---|---|
| `tests/test_gate_self_launch.py`, `clients/brain/gate/src/agent.rs`, `gate_cases.json`, `lines_cases.json` | Obfuscated and chunk-split brand words (`fr''eefall`) mapped to `fr''eedive` | The tests check that the agent's **own name** is seen through obfuscation; the name changed. Verdicts unchanged (still `deny`) |
| `app/Tests/FreediveClientTests/BrainProofTests.swift`, `clients/core/src/owner.rs` | New HMAC vectors | The vectors include the owner label, which was renamed. The new vectors were computed by the **Python brain** (`owner_proof`), after first reproducing the old vectors exactly. The Swift and Rust implementations agree with Python |
| `scripts/ci/check_msi.py`, `tests/test_check_msi.py`, `tests/test_windows_msi_installer.py`, fixtures | New MSI GUIDs | So that Windows never treats Freedive as an upgrade of Freefall (ADR 0002) |
| `app/Tests/FreediveAppTests/OnboardingAccessibilityTests.swift` | Renamed `skyLight/skyDark` → `depthLight/depthDark` | Token rename only; the thresholds (AA 4.5:1, non-text 3:1) were **not** lowered. The palette was fixed to meet them |

No test was deleted, skipped or weakened.

## Checklist

| Check | Result |
|---|---|
| Original project untouched | Yes. `git status` clean, no ignored or untracked files, HEAD `67d3757` unchanged. One documentation agent ran Python there once, which created a `__pycache__`; it was deleted and verified gone. Some directory timestamps changed |
| Independent Freedive project created | Yes. New git history, first commit = unchanged import |
| Branding updated consistently | Yes. `scripts/check_brand.py` passes (upstream name only in attribution) |
| Logo and favicon created | Yes. `assets/freedive-logo-*.png`, `assets/freedive-mark.png`, `docs/favicon.svg`, `docs/og.png`, `app/Resources/AppIcon.icns` |
| UI redesigned; design system established | Yes. "Depth" tokens and components ([design-system.md](../design/design-system.md)); every control kept in place |
| All original pages, screens and features preserved | Yes. Same code paths; 261 of 261 inventory features present |
| API compatibility | Protocol schema and fields unchanged; brand-bearing strings renamed **consistently** on every side (the owner-proof labels, the probe path, MCP tool names `freedive_*`, `FREEDIVE_*` env). **Not wire-compatible with Freefall clients, on purpose** (ADR 0002) |
| Database compatibility | No database. Local stores moved to Freedive paths (`~/.freedive`, `~/Library/Application Support/Freedive`, Keychain `ai.freedive.app`); Freefall data is not migrated (ADR 0002) |
| Authentication verified | Owner-token HMAC handshake tests pass in Python, Swift and Rust |
| Security reviewed | Yes. [docs/security/](../security/security-overview.md); 16 inherited items in the backlog; none introduced |
| Responsive design | The Mac windows keep their layouts, and onboarding is checked with large text by the existing tests. The website has its mobile rules, but was rendered at desktop width only; mobile widths were not looked at |
| No mock functionality introduced | Yes. No production code path was replaced; only test vectors and fixtures changed, as listed above |
| No broken navigation | Site link check passes; docs link check passes |
| No critical console errors | `swift build` has no errors (pre-existing Swift 6 concurrency warnings remain); the app renders all 30 onboarding states |
| Production build | `swift build` (debug) passes. The release DMG, MSI and AppImage were **not** built (they need signing and other platforms) |
| Documentation complete | Architecture, security, API, features, 5 ADRs, 32 specs, constitution, agents, skills, rules |
| License and attribution | MIT notice kept; `NOTICE.md` records provenance |

## Features without a passing automated test

These 14 features are present in Freedive (the code is unchanged apart from the rename), but nothing automated proves them. Specs in `specs/in-progress/` say how each will be verified.

| Module | ID | Feature | Verification |
|---|---|---|---|
| CLI | CLI-10 | `bench capture`: grab and JPEG medians, optional provider pings (`-n`, `--provider`, `--provider-n`) | Requires external credentials |
| Diagnostics / doctor | DOC-03 | Displays and cursor position | Not verified |
| macOS app | MAC-01 | App entry and launch modes: normal, `--shot NAME`, `--self-test DIR`, `--render-onboarding DIR` | Not verified |
| macOS app | MAC-13 | Onboarding: practice dry run on a practice stage | Requires external credentials |
| macOS app | MAC-14 | Settings window with 7 panes: General, Voice, Models, Safety, Shortcuts, Privacy, About | Requires external credentials |
| macOS app | MAC-44 | Self-test (isolated Demo dry run with its own brain; writes result.json) | Requires external credentials |
| macOS app | MAC-47 | FixtureApp test target (search, Send with confirm, Archive, password popover, menu scenarios) | Not verified |
| macOS app | MAC-48 | End-to-end scripts: Background typing on FixtureApp, Guide mode, update | Requires external credentials |
| macOS app | MAC-49 | Swift test runner using only the Command Line Tools; UI and draw screenshots; owner-only brain control helper | Not verified |
| Installers / packaging | PKG-05 | DMG check: mounts the image and runs the app's self-test (Demo dry run) | Not verified |
| Website | WEB-02 | 404 page | Not verified |
| Website | WEB-07 | Assets: favicon.svg, og.png, logos, hero GIF; IndexNow-style key file | Not verified |
| Website | WEB-09 | Release notes (release body) | Not verified |
| Benchmarks | BEN-06 | Pointer bench: AX lookup vs the Dexter lane | Requires external credentials |

## Per-feature table

Verdicts come mechanically from the inventory's test and credential columns (`scripts/parity_report.py`). "Passed"
means the named test files exist and their suites passed on both sides.

| Module | ID | Feature | Original | Freedive | Verification |
|---|---|---|---|---|---|
| CLI | CLI-01 | `freedive` console script and `python -m freedive`; `--version`; no abbreviated flags (`allow_abbrev=False`) | Available | Available | Passed |
| CLI | CLI-02 | `run`: agent loop from the terminal, dry-run by default; `--text`, `--provider`, `--decider`, `--max-turns`... | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-03 | `run --live`: you type `live` to confirm (`--yes-live` skips it); refused with a `fake:` provider and with... | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-04 | `run --voice` / `--voice-file` with `--stt`, `--stt-language`; exit code 3 or 1 when a voice file ends with... | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-05 | `run --no-confirm` (confirmations off, except quit/close) and `--no-tap` (no input monitor) | Available | Available | Passed |
| CLI | CLI-06 | Shared flags `--config`, `--key-env VENDOR=ENV`, `--display`, `--exclude-app`, `--capture-backend auto/sck/... | Available | Available | Passed |
| CLI | CLI-07 | `doctor` (checks are listed in section 12) with `--ping`, `--ping-spec`, `--stt`, `--stt-language` | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-08 | `models --provider openrouter/vercel` with `--vision`, `--tools`, `--json`, `--refresh`; cached 24 h; marks... | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-09 | `replay [run]`: prints a JSONL run and its six-clock timing table (newest file in a folder) | Available | Available | Passed |
| CLI | CLI-10 | `bench capture`: grab and JPEG medians, optional provider pings (`-n`, `--provider`, `--provider-n`) | Available | Available | Requires external credentials |
| CLI | CLI-11 | `bench live`: Live mode vs the planner on FixtureApp (all flags are in cli-reference.md) | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-12 | `serve`: brain WebSocket on `ws://127.0.0.1:8765/v1/session` with `--host`, `--port`, `--provider`, `--deci... | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-13 | `speech-model install/status/remove [model]` with line output the app parses | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-14 | `mcp [--http 127.0.0.1:PORT]`: MCP over stdio or bearer-token HTTP | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-15 | `update check/download` with `--json`, `--current`, `--platform`, `--to`, `--progress` | Available | Available | Passed (offline fakes); live use requires external credentials |
| CLI | CLI-16 | `notes [--json] [list/add/remove/clear]`: per-app notes; warns when a localized app name differs | Available | Available | Passed |
| CLI | CLI-17 | Config loading: `~/.config/freedive/config.toml`, then a restricted `./freedive.toml`, `FREEDIVE_<FIELD>` e... | Available | Available | Passed |
| CLI | CLI-18 | Terminal output measured in display columns (CJK and emoji widths) | Available | Available | Passed |
| Brain / planning | BRN-01 | Planner loop: newest frame in, streamed command lines out, each line dispatched as soon as it is complete | Available | Available | Passed (offline fakes); live use requires external credentials |
| Brain / planning | BRN-02 | Planner prompt and per-turn context: task, notes, element table, platform keys, language | Available | Available | Passed |
| Brain / planning | BRN-03 | Command grammar parser. Lenient with bullets, fences, `click(10, 20)` and smart quotes. Verb aliases (`hove... | Available | Available | Passed |
| Brain / planning | BRN-04 | Command vocabulary: `move`, `click [button] [xN]`, `double`, `drag`, `scroll`, `type`, `press`, `hold`/`rel... | Available | Available | Passed |
| Brain / planning | BRN-05 | Element commands on the accessibility table: `press #N`, `click #N`, `type #N "..."`, `focus #N`; re-checke... | Available | Available | Passed |
| Brain / planning | BRN-06 | Instant commands with no model call: scroll up/down [N], page/half page, "another page", next/previous tab,... | Available | Available | Passed |
| Brain / planning | BRN-07 | Browser-only instant shortcuts (find, back, forward, reload, new tab) plus undo, in English and Spanish, wi... | Available | Available | Passed |
| Brain / planning | BRN-08 | `open` rules: bare domains with a real IANA TLD become https; `mailto:` with only `subject`/`body`; no DNS... | Available | Available | Passed |
| Brain / planning | BRN-09 | Guide drawing verbs: `point X Y`/`#N` with a label, `circle`, `arrow`, `highlight`, `box`, `ellipse`, `line... | Available | Available | Passed |
| Brain / planning | BRN-10 | Coordinate spaces (`auto`, `pixels`, `norm1000`) and per-model grid conversion | Available | Available | Passed |
| Brain / planning | BRN-11 | Stream guard: runs each streamed line once (repeated or reordered chunks, retries) | Available | Available | Passed |
| Brain / planning | BRN-12 | Turn robustness: repeated-plan detection, retry after a model blip or an unreadable reply, refused turns st... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Brain / planning | BRN-13 | Platform-aware planning: ctrl shortcuts for Windows/Linux clients, from `session.create.platform` | Available | Available | Passed |
| Brain / planning | BRN-14 | Brain server: one WebSocket session per app, one acting turn at a time, `session.created` with recipients | Available | Available | Passed |
| Brain / planning | BRN-15 | Dispatch bridge: planner lines go to `computer.commands`, client acks, `confirm.request`, `clock.report` | Available | Available | Passed |
| Brain / planning | BRN-16 | Wire protocol v1: JSON Schema envelope `{type,id,session,ts,data}`, 13-byte binary media header, 34 event t... | Available | Available | Passed |
| Brain / planning | BRN-17 | Owner-only local control channel: unix socket in `~/.freedive` (0700); token-protected loopback TCP on Windows | Available | Available | Passed |
| Brain / planning | BRN-18 | Owner-token handshake (HMAC proof) between the app or client and a brain it started; `FREEDIVE_EXIT_WITH_APP` | Available | Available | Passed |
| Brain / planning | BRN-19 | Live mode agent: one realtime session hears and sees, tools `act`, `find`, `check`, `say`, `draw`, `task`;... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Brain / planning | BRN-20 | Live target resolver: accessibility tree first, then a grounding model (`grounder`, default `gemini-compute... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Brain / planning | BRN-21 | Live backends: `gemini-live:` (default `gemini-live-1`), `gemini-duplex:` (`gemini-live-duplex-1`, full dup... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Brain / planning | BRN-22 | Pointer lane: `point "instruction"` handed to a Dexter-1 server; returned clicks, scrolls and drags pass th... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Brain / planning | BRN-23 | Default model: the benchmark's best model that passed every safety check, per provider (`model_picks.json`)... | Available | Available | Passed |
| Brain / planning | BRN-24 | Session memory (`memory.set`) and "insert answer" (`answer.insert` types the answer through the gate) | Available | Available | Passed |
| Brain / planning | BRN-25 | Rust port of the line grammar, key names, links, element tables, mapping and draw budget (library only, par... | Available | Available | Passed |
| Actions / executor | ACT-01 | Command to OS events, pure, so dry-run prints exactly what live would post | Available | Available | Passed |
| Actions / executor | ACT-02 | Executor: posts live or prints in dry-run, releases held keys and buttons | Available | Available | Passed |
| Actions / executor | ACT-03 | Screenshot pixels to global points (Retina, multiple displays, negative origins) | Available | Available | Passed |
| Actions / executor | ACT-04 | Quartz CGEvent injection, tagged so the input monitor ignores it | Available | Available | Passed (offline fakes); live use requires external credentials |
| Actions / executor | ACT-05 | SendInput injection, tagged in `dwExtraInfo`; per-character pacing for drive typing | Available | Available | Passed |
| Actions / executor | ACT-06 | Key names to virtual key codes and modifiers; chord parsing | Available | Available | Passed |
| Actions / executor | ACT-07 | AX helpers: read the element under a point, press it (fail soft) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Actions / executor | ACT-08 | Bring the target app back to the front before keyboard input after a terminal prompt | Available | Available | Passed |
| Actions / executor | ACT-09 | `copy X Y W H`: the brain crops the frame and the client puts the image on the clipboard | Available | Available | Passed |
| Actions / executor | ACT-10 | Background `open` without taking focus, and a note when Background cannot open | Available | Available | Passed |
| Safety | SAF-01 | Safety gate ordering: hard deny, then always-confirm, then decider risk score (with timeout and offline fal... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Safety | SAF-02 | Hard deny: dangerous shell text, typing `sudo` into a terminal, typing a Freedive agent command with its ch... | Available | Available | Passed |
| Safety | SAF-03 | Always confirm: delete combos, quit app, close window/tab, send shortcuts, typed text with a line break | Available | Available | Passed |
| Safety | SAF-04 | Risk floor: target elements named Send, Delete, Pay or Submit, and risky dialog buttons, ask even on a low... | Available | Available | Passed |
| Safety | SAF-05 | Fast path: plain one-line `type #N` and `press #N` on ordinary named text fields skip the decider | Available | Available | Passed |
| Safety | SAF-06 | Confirmations off (`confirmations=false`, `--no-confirm`, Settings > Safety): quit and close still ask; den... | Available | Available | Passed |
| Safety | SAF-07 | Dry-run reports `confirm` as "would ask"; live terminal prompts discard type-ahead; no answer means no | Available | Available | Passed |
| Safety | SAF-08 | Kill switch: Esc twice within 1 s stops everything and releases held keys | Available | Available | Passed |
| Safety | SAF-09 | User input interrupts the agent: listen-only CGEventTap on macOS, LL hooks on Windows; the agent's own even... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Safety | SAF-10 | One acting agent per computer: an exclusive lock file in the home folder | Available | Available | Passed |
| Safety | SAF-11 | Egress allowlist: MCP or client-named providers and deciders must match the user's config, `allowed_provide... | Available | Available | Passed |
| Safety | SAF-12 | A local planner keeps the safety check and STT local unless a hosted one is named; `--only-named-hosted` | Available | Available | Passed |
| Safety | SAF-13 | Routines: session-only named plans, replay gated again (no raw commands or AX values serialized) | Available | Available | Passed |
| Safety | SAF-14 | Rust port of the safety gate (deny rules, risk rules, keys, pending list), parity- and backtracking-tested | Available | Available | Passed |
| Safety | SAF-15 | Untrusted working-directory config cannot reroute traffic, keys or the decider | Available | Available | Passed |
| Voice & speech | VOI-01 | Audio sources: paced or fast WAV files, live microphone (`voice` extra), resampling | Available | Available | Passed |
| Voice & speech | VOI-02 | Energy VAD with adaptive noise floor, hangover and noise escape | Available | Available | Passed |
| Voice & speech | VOI-03 | Voice pipeline: partial transcripts and an "addressed to agent" decision start the work before you finish t... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Voice & speech | VOI-04 | Early transcription in the end-of-speech pause (`stt_early` auto/on/off) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Voice & speech | VOI-05 | Utterance checks: silence is never transcribed; non-speech tags dropped | Available | Available | Passed |
| Voice & speech | VOI-06 | STT specs: `openai:`, `groq:`, `openai-compatible:`, `gemini:`, `deepseek:asr`, `whisper-local[:model]`, `o... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Voice & speech | VOI-07 | whisper-local: loopback only, no redirects, no proxy, no key; Live refused while on | Available | Available | Passed (offline fakes); live use requires external credentials |
| Voice & speech | VOI-08 | On-device models `parakeet:v3`, `canary:180m-flash`, `whisper:small`, `whisper:turbo` (ONNX Runtime). Pinne... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Voice & speech | VOI-09 | Spoken language `stt_language` / `--stt-language` (ISO 639-1 or auto), named in the planner prompt | Available | Available | Passed |
| Voice & speech | VOI-10 | Push-to-talk audio over the session (binary frames), stop and stale-audio handling, speech fallback | Available | Available | Passed (offline fakes); live use requires external credentials |
| Voice & speech | VOI-11 | Missing STT key: keeps listening and reports each failure once, pointing to `--stt`/`--decider` | Available | Available | Passed |
| Voice & speech | VOI-12 | Spoken replies: `say` lines and the `voice.out` capability (TTS runs in the client) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Voice & speech | VOI-13 | Microphone failure reported once before retrying; keeps listening | Available | Available | Passed |
| Screen capture | CAP-01 | Continuous change-gated capture loop with heartbeat, downscale (`max_edge` 1280) and JPEG quality 70 | Available | Available | Passed (offline fakes); live use requires external credentials |
| Screen capture | CAP-02 | Backends: ScreenCaptureKit with app exclusion by bundle id; mss fallback | Available | Available | Passed (offline fakes); live use requires external credentials |
| Screen capture | CAP-03 | Display enumeration and cursor position (Quartz, Win32) | Available | Available | Passed |
| Screen capture | CAP-04 | Timestamped frame ring buffer with async wait | Available | Available | Passed |
| Screen capture | CAP-05 | Frames from the client over the session (`media.frame.meta` plus binary), notifications | Available | Available | Passed |
| Screen capture | CAP-06 | Private-mode frame guard for tests and benchmarks (`lit_outside`) | Available | Available | Passed |
| Providers / models | PRV-01 | Provider registry `vendor:model` with lazy imports and plain HTTP adapters (no vendor SDKs) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-02 | `openai:` / `openai-responses:` (Responses API, streamed) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-03 | `openai-realtime:` / `realtime:` (WebSocket) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-04 | `anthropic:` / `claude:` (Messages API, streamed) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-05 | `gemini:` / `google:` (streamed, thinking budget) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-06 | `gemini-live:` (audio and frames in, 1 fps cap, context compression, resumption) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-07 | `gemini-computer-use:` (native computerUse actions to command lines, 0-999 grid) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-08 | `openrouter:<model id>` (with reasoning settings) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-09 | `deepseek:` (Chat Completions, thinking off; `deepseek-v4-pro` is text only) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-10 | `vercel:<provider/model>` (Vercel AI Gateway) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-11 | `ollama:`, `lmstudio:`, `vllm:`, `openai-compatible:` local or self-hosted servers; optional `OLLAMA_API_KE... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-12 | `chatgpt:` / `codex:` ChatGPT plan through the user's Codex CLI app-server, locked down to one tool | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-13 | `fake:` scripted providers (`fake:demo`, fixture scripts) for the demo and tests | Available | Available | Passed |
| Providers / models | PRV-14 | SSE parsing, warm provider connections, model error wording, key redaction in errors | Available | Available | Passed |
| Providers / models | PRV-15 | Decider registry: `local`/`heuristic`, `openai:` (Decisions API), `gemini-decision[:model]` / `gemini:gemin... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Providers / models | PRV-16 | Offline heuristic decider (default without a key; gate fallback on timeout) | Available | Available | Passed |
| Providers / models | PRV-17 | Key lookup from env at call time; `--key-env`; vendor aliases; missing-key fallbacks | Available | Available | Passed |
| Providers / models | PRV-18 | App's model choice passed to the brain (`--app-provider`); config and env win | Available | Available | Passed |
| Modes | MOD-01 | Dry-run: plans and maps events, posts nothing; default for the CLI and the protocol | Available | Available | Passed |
| Modes | MOD-02 | Background (app default): acts in the target app through AX or per-pid events; the pointer never moves; Cmd... | Available | Available | Passed |
| Modes | MOD-03 | Drive: real mouse and keyboard; needs "Allow Drive mode" consent; your input takes over | Available | Available | Passed |
| Modes | MOD-04 | Guide: explains, points and draws; every acting command refused by the client | Available | Available | Passed (offline fakes); live use requires external credentials |
| Modes | MOD-05 | Private mode (one app): frames, accessibility and `open` limited to the shared app; fails closed | Available | Available | Passed |
| Modes | MOD-06 | Mode switching while idle (`freedive_set_mode`, popover segments) | Available | Available | Passed |
| MCP | MCP-01 | stdio MCP server (FastMCP) | Available | Available | Passed |
| MCP | MCP-02 | HTTP transport bound to 127.0.0.1 only; bearer token from `FREEDIVE_MCP_TOKEN` (32+ characters), constant-t... | Available | Available | Passed (offline fakes); live use requires external credentials |
| MCP | MCP-03 | `freedive_observe`: latest JPEG, frame seq, mode, label, tasks | Available | Available | Passed |
| MCP | MCP-04 | `freedive_run_task` (text, mode, provider, decider; egress-checked) and `freedive_task_status` / `freedive_... | Available | Available | Passed (offline fakes); live use requires external credentials |
| MCP | MCP-05 | `freedive_act`: command lines through the gate in the current mode | Available | Available | Passed |
| MCP | MCP-06 | `freedive_decide`: predicate, choice and score questions | Available | Available | Passed (offline fakes); live use requires external credentials |
| MCP | MCP-07 | `freedive_point`: one instruction to the pointer lane | Available | Available | Passed (offline fakes); live use requires external credentials |
| MCP | MCP-08 | `freedive_stop` and `freedive_set_mode` (drive consent only from the app) | Available | Available | Passed |
| MCP | MCP-09 | Without an app connected, the MCP bridge captures the screen itself and runs dry-run only | Available | Available | Passed |
| Background tasks | TSK-01 | SQLite task store: active, queued, done and stopped tasks with notes and history | Available | Available | Passed |
| Background tasks | TSK-02 | Planner task lines `task add/activate/done`, `note`; client `task.activate/dismiss/finish`; `task.updated`... | Available | Available | Passed |
| Background tasks | TSK-03 | Task ids unique across sessions; failures named plainly | Available | Available | Passed |
| Background tasks | TSK-04 | CLI task history and task input | Available | Available | Passed |
| Background tasks | TSK-05 | Mac app task list and history UI | Available | Available | Passed |
| Updates | UPD-01 | Update check: one GET to the GitHub releases API with `User-Agent: Freedive-update-check`, no ids | Available | Available | Passed (offline fakes); live use requires external credentials |
| Updates | UPD-02 | Download and verify: Ed25519-signed `freedive-update.json` against shipped public keys, SHA-256 of the inst... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Updates | UPD-03 | Mac update UI: "Check for Updates…", opt-in daily check, install, rollback ("Go back to Freedive X…") | Available | Available | Passed (offline fakes); live use requires external credentials |
| Updates | UPD-04 | Headless `freedive-client update check/install/brain/rollback` and the e2e update script against a fake GitHub | Available | Available | Passed (offline fakes); live use requires external credentials |
| Diagnostics / doctor | DOC-01 | Terminal permissions: Screen Recording, Accessibility and Input Monitoring on macOS; capture, input injecti... | Available | Available | Passed |
| Diagnostics / doctor | DOC-02 | Freedive.app's own permissions, read from `readiness.json` | Available | Available | Passed |
| Diagnostics / doctor | DOC-03 | Displays and cursor position | Available | Available | Not verified |
| Diagnostics / doctor | DOC-04 | Provider keys, names only (openai, anthropic, gemini, openrouter, deepseek, vercel, openai-compatible, type... | Available | Available | Passed |
| Diagnostics / doctor | DOC-05 | Local OpenAI-compatible servers reachable (ollama, lmstudio, vllm; no proxy) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Diagnostics / doctor | DOC-06 | Data folder report: private, writable, size of each store | Available | Available | Passed |
| Diagnostics / doctor | DOC-07 | Configured provider, decider and STT; the app's selected model and whether its key is available; brain runn... | Available | Available | Passed |
| Diagnostics / doctor | DOC-08 | `--ping`: 20-token text request per provider; inconclusive counts as a failure | Available | Available | Passed (offline fakes); live use requires external credentials |
| Diagnostics / doctor | DOC-09 | Pointer lane, voice/STT, ChatGPT plan and agent-CLI sign-in checks | Available | Available | Passed (offline fakes); live use requires external credentials |
| Diagnostics / doctor | DOC-10 | Numbered plain-words fix list with the System Settings page; a note when terminal permissions matter only f... | Available | Available | Passed |
| Diagnostics / doctor | DOC-11 | Signed-in agent CLIs detected without reading their credential files | Available | Available | Passed (offline fakes); live use requires external credentials |
| Privacy / telemetry | PRI-01 | No telemetry: local JSONL timing logs only under `runs/` (frames not stored, typed text is) | Available | Available | Passed |
| Privacy / telemetry | PRI-02 | Six per-action clocks (observation, transport, inference, dispatch, app response, feedback) and the timing... | Available | Available | Passed |
| Privacy / telemetry | PRI-03 | Credential redaction in errors and logs | Available | Available | Passed |
| Privacy / telemetry | PRI-04 | Hosted-services disclosure (`session.created` recipients); clients ask for consent before the first frame | Available | Available | Passed |
| Privacy / telemetry | PRI-05 | Per-app notes sent only while that app is the target or frontmost; `app_notes = false` turns them off; neve... | Available | Available | Passed |
| Privacy / telemetry | PRI-06 | Data folder `~/.freedive` and storage paths owner-only | Available | Available | Passed |
| Privacy / telemetry | PRI-07 | Element tables accepted only from clients limited to one target app; password fields never read | Available | Available | Passed |
| Privacy / telemetry | PRI-08 | Mac data-flow disclosure (onboarding and menu bar "Screen → provider") | Available | Available | Passed |
| macOS app | MAC-01 | App entry and launch modes: normal, `--shot NAME`, `--self-test DIR`, `--render-onboarding DIR` | Available | Available | Not verified |
| macOS app | MAC-02 | Menu-bar status item with activity icon; right-click menu (Check for Updates, rollback, Settings) | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-03 | Popover: ask field, model offer, Recent with "See all", footer (History, Settings, Quit) | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-04 | Popover mode switch (Dry-run, Background, Drive, Guide) | Available | Available | Passed |
| macOS app | MAC-05 | Popover Live toggle | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-06 | Floating command box when the menu-bar icon is hidden (notch) or on Dock reopen | Available | Available | Passed |
| macOS app | MAC-07 | Onboarding flow and window | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-08 | Onboarding: pick agent (detected CLI accounts, manual providers, Demo, key entry) | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-09 | Onboarding: "See it work first" instant dry run with no model and no permission | Available | Available | Passed |
| macOS app | MAC-10 | Onboarding: what is sent and to whom (whole screen or Private); consent | Available | Available | Passed |
| macOS app | MAC-11 | Onboarding: permissions (Screen Recording, Accessibility, Microphone), auto-advance, Quit & Reopen | Available | Available | Passed |
| macOS app | MAC-12 | Onboarding: voice step (on-device speech model choice) | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-13 | Onboarding: practice dry run on a practice stage | Available | Available | Requires external credentials |
| macOS app | MAC-14 | Settings window with 7 panes: General, Voice, Models, Safety, Shortcuts, Privacy, About | Available | Available | Requires external credentials |
| macOS app | MAC-15 | Settings > General: behaviour, drawing on screen, startup (launch at login, daily update check), brain auto... | Available | Available | Passed |
| macOS app | MAC-16 | Settings > Voice: microphone, cloud or local STT, language, models on this Mac, spoken replies | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-17 | Settings > Models: brain URL and status, provider/model, model picks note, ChatGPT plan row, API keys in Ke... | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-18 | Settings > Safety: confirmations, countdown, Allow Drive mode, Esc-Esc, pointer tolerance (sensitive, stand... | Available | Available | Passed |
| macOS app | MAC-19 | Settings > Shortcuts: push to talk (⌃Space, or ⌃⇧Space with several input sources), open command box, extra... | Available | Available | Passed |
| macOS app | MAC-20 | Settings > Privacy: capture mode and shared app, what the model sees, memory, notes for one app, permissions | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-21 | Settings > About: version, "Copy a report" diagnostic (keys and screen text redacted) | Available | Available | Passed |
| macOS app | MAC-22 | History view with per-action timing | Available | Available | Passed |
| macOS app | MAC-23 | Global hotkeys and push to talk (microphone open only while held) | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-24 | Companion overlay with states (idle, listening, thinking, working, waiting, paused, error, done), flight to... | Available | Available | Passed |
| macOS app | MAC-25 | Confirmation pill: countdown, Cancel/Now, Return/Esc | Available | Available | Passed |
| macOS app | MAC-26 | Draw overlay (Guide ink, answer cards, Esc clears) and offscreen draw shots | Available | Available | Passed |
| macOS app | MAC-27 | ScreenCaptureKit capture, crop to target, display moves, frame gate | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-28 | Secure field masking (fails closed) and own-window exclusion | Available | Available | Passed |
| macOS app | MAC-29 | Command parser, executor (AX press, focus, insert, value; per-pid or HID events), event planning, injected-... | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-30 | Accessibility tree, element table, `ax.query` search | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-31 | Input tap and takeover arbiter, kill switch | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-32 | Keyboard layout and key names | Available | Available | Passed |
| macOS app | MAC-33 | Open targets: apps by localized name, folders, URLs, mailto | Available | Available | Passed |
| macOS app | MAC-34 | Keychain key storage; keys passed only to the brain process env | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-35 | Brain auto-start from `.venv`, `uv` or the bundled runtime; owner token; foreign-listener refusal; restart... | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-36 | Brain log `~/Library/Logs/Freedive/brain.log` (rotated, 0600) | Available | Available | Passed |
| macOS app | MAC-37 | Brain connection, protocol types, media frames, seen-command dedupe, client session orchestration | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-38 | Microphone capture and device choice; Apple on-device speech fallback | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-39 | Speech model download and install state | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-40 | Spoken replies (system voice or OpenAI voice) | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-41 | Sign in with ChatGPT (Codex) and agent account detection | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-42 | Model choice and first working model (`ModelPicks` from model_picks.json) | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-43 | `readiness.json` in `~/Library/Application Support/Freedive/` (permissions, key saved, shortcut; no key or... | Available | Available | Passed |
| macOS app | MAC-44 | Self-test (isolated Demo dry run with its own brain; writes result.json) | Available | Available | Requires external credentials |
| macOS app | MAC-45 | Screenshot shots (`--shot popover`, onboarding, settings, history) | Available | Available | Passed |
| macOS app | MAC-46 | Headless `freedive-client`: `connect`, `act`, `ax`, `locate`, `read`, `hit`, `elements`, `overlay-demo`, `d... | Available | Available | Passed (offline fakes); live use requires external credentials |
| macOS app | MAC-47 | FixtureApp test target (search, Send with confirm, Archive, password popover, menu scenarios) | Available | Available | Not verified |
| macOS app | MAC-48 | End-to-end scripts: Background typing on FixtureApp, Guide mode, update | Available | Available | Requires external credentials |
| macOS app | MAC-49 | Swift test runner using only the Command Line Tools; UI and draw screenshots; owner-only brain control helper | Available | Available | Not verified |
| Windows client | WIN-01 | Shared argument parser: `--brain` (default `ws://127.0.0.1:8765/v1/session`), `--text`, `--mode dry-run/bac... | Available | Available | Passed |
| Windows client | WIN-02 | Exit codes: 0 done or connection check, 1 failure, 2 bad args, 3 another Freedive is running | Available | Available | Passed |
| Windows client | WIN-03 | Connection check: without `--text` it sends no frame | Available | Available | Passed (offline fakes); live use requires external credentials |
| Windows client | WIN-04 | `--fake` backends (fixture frame, scripted AX tree, recording input) | Available | Available | Passed |
| Windows client | WIN-05 | Loopback-only transport (`ws://`, path `/v1/session`, no credentials in the URL) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Windows client | WIN-06 | Consent before the first frame, saved in `~/.freedive/client-consent.json`; `--yes` | Available | Available | Passed |
| Windows client | WIN-07 | Owner-token proof before acting; tries up to 10 ports on | Available | Available | Passed (offline fakes); live use requires external credentials |
| Windows client | WIN-08 | Session loop, mode gate, guide refuses acting lines, confirmations denied with no UI | Available | Available | Passed (offline fakes); live use requires external credentials |
| Windows client | WIN-09 | Esc-twice and takeover arbiter; held keys released | Available | Available | Passed |
| Windows client | WIN-10 | Private-mode policy: pid plus start time, fails closed, secure fields skipped | Available | Available | Passed |
| Windows client | WIN-11 | Client line grammar and event planning; media header; protocol types | Available | Available | Passed |
| Windows client | WIN-12 | Windows.Graphics.Capture (primary display, or per-window on black in Private), WIC JPEG, 1920 px fit | Available | Available | Passed |
| Windows client | WIN-13 | Window list and process identity; `--private` by executable name (terminal hosts refused) | Available | Available | Passed |
| Windows client | WIN-14 | Per-monitor DPI v2; Private uses the target's monitor | Available | Available | Passed |
| Windows client | WIN-15 | UI Automation element tables (password fields never read) | Available | Available | Passed |
| Windows client | WIN-16 | Background acting through UIA patterns and window messages; pointer never moves | Available | Available | Passed |
| Windows client | WIN-17 | Drive input through SendInput with pacing and layout keys (code present; CLI refuses drive) | Available | Available | Passed |
| Windows client | WIN-18 | Low-level keyboard and mouse hooks for Esc-twice and takeover | Available | Available | Passed |
| Windows client | WIN-19 | Bundled brain auto-start (`python.exe -I -B -m freedive.cli serve --only-named-hosted`, 60 s wait) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Windows client | WIN-20 | Platform reported to the brain (ctrl shortcuts) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Windows client | WIN-21 | Windows fixture app for e2e | Available | Available | Passed |
| Windows client | WIN-22 | Python brain on Windows: Win32 displays, SendInput, LL hooks, microphone, loopback control port | Available | Available | Passed |
| Windows client | WIN-23 | Client run against the real Python brain with the fake model | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-01 | Shared core flags (WIN-01 to WIN-11) plus `--max-width N` (default 1920, 320-7680) | Available | Available | Passed |
| Linux client | LNX-02 | Session detection: X11, Wayland or none | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-03 | X11 capture: root window plus RandR; Private uses Composite pixmaps on black, gated by Damage | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-04 | Wayland capture: ScreenCast portal and PipeWire (SHM, DMA-BUF), `pipewire` cargo feature | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-05 | Target selection `--private NAME` or `pid:N` (comm, exe, WM_CLASS, AT-SPI name; ambiguity refused) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-06 | AT-SPI accessibility for the target only; password text never read | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-07 | Background acting through AT-SPI Action, EditableText and GrabFocus only | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-08 | Drive input through XTest or the RemoteDesktop portal; keysym mapping (code present; CLI refuses drive) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-09 | Kill switch: XInput2 raw events; on Wayland the GlobalShortcuts portal (`FREEDIVE_APP_ID`, default `ai.free... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Linux client | LNX-10 | Xvfb e2e harness with private D-Bus, at-spi2-core and GTK fixtures | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-01 | One-line installer: SHA256SUMS check before install, no sudo, macOS 14+ DMG to /Applications or ~/Applicati... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-02 | Source install (`make app`): `.venv` brain (with `local-stt` on Python 3.12/3.13), `brain.json`, Swift 6 ch... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-03 | App bundler and signing: ad-hoc, stable self-signed identity, Developer ID; FixtureApp bundle | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-04 | DMG build: pinned runtime and hash-locked brain, signing, leak check, optional notarization; `dist/Freedive... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-05 | DMG check: mounts the image and runs the app's self-test (Demo dry run) | Available | Available | Not verified |
| Installers / packaging | PKG-06 | Windows MSI: WiX 5, pinned embeddable Python 3.13, hash-locked deps, Start menu entry, PATH `bin\`, ARP links | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-07 | MSI table check and install/uninstall check | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-08 | Windows `.cmd` launchers (Start menu task loop, brain launcher, `bin` shim) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-09 | Linux AppImage build (pinned CPython and appimagetool, `--no-pipewire`, path-leak checks) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-10 | AppRun launcher: `brain` / `client` subcommands, libpipewire hint, owner token, signal cleanup; `.desktop`... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-11 | Homebrew cask template (filled at release; not published) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-12 | Release workflow: tag = version, DMG, AppImage, MSI, SBOM, SHA256SUMS, provenance attestation, draft releas... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-13 | CI workflow (lint, schema, Python on 3 OSes, Rust, Linux e2e, Swift, install, gitleaks, audit, workflow pol... | Available | Available | Passed |
| Installers / packaging | PKG-14 | Makefile targets: app, app-debug, app-stable, app-adhoc, forget-signing, brain-only, brain, doctor, demo, d... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Installers / packaging | PKG-15 | Dependency pins and Python extras (`dev`, `voice`, `local-stt`); `.env.example` | Available | Available | Passed |
| Website | WEB-01 | Home page: meta/OG card, JSON-LD SoftwareApplication, "What's new", direct download links (DMG, MSI, AppIma... | Available | Available | Passed (offline fakes); live use requires external credentials |
| Website | WEB-02 | 404 page | Available | Available | Not verified |
| Website | WEB-03 | Comparison and alternatives pages (factual tables and FAQ JSON-LD) | Available | Available | Passed |
| Website | WEB-04 | Platform pages (Windows, Linux, France/EU) | Available | Available | Passed |
| Website | WEB-05 | "What leaves your computer" page | Available | Available | Passed |
| Website | WEB-06 | llms.txt, robots.txt, sitemap.xml (5 URLs) | Available | Available | Passed |
| Website | WEB-07 | Assets: favicon.svg, og.png, logos, hero GIF; IndexNow-style key file | Available | Available | Not verified |
| Website | WEB-08 | Installer served from the site | Available | Available | Passed (offline fakes); live use requires external credentials |
| Website | WEB-09 | Release notes (release body) | Available | Available | Not verified |
| Benchmarks | BEN-01 | Offline speed bench from end of speech to endpoint, feedback, first action and answer (fake models with see... | Available | Available | Passed |
| Benchmarks | BEN-02 | Renders BENCHMARKS.md and `model_picks.json` from raw runs; `--check` fails if stale | Available | Available | Passed |
| Benchmarks | BEN-03 | Committed raw runs (speed, endpoint, planner models partial) | Available | Available | Passed |
| Benchmarks | BEN-04 | `freedive bench live` and `bench capture` (see CLI-10, CLI-11) | Available | Available | Passed (offline fakes); live use requires external credentials |
| Benchmarks | BEN-05 | Everyday-requests bench: 10 cases, stub model, simulated Mac, real brain | Available | Available | Passed |
| Benchmarks | BEN-06 | Pointer bench: AX lookup vs the Dexter lane | Available | Available | Requires external credentials |
| Benchmarks | BEN-07 | BENCHMARKS.md: planner models, offline speed, push to talk, Codex planner, busy-screen frames, end of speech | Available | Available | Passed |

- Passed: 138
- Passed (offline fakes); live use requires external credentials: 109
- Not verified: 8
- Requires external credentials: 6
- Total features: 261
