# Freedive feature inventory

Freedive is based on Freefall (MIT). This inventory is the functional-parity checklist: every row is a feature that must still exist and work after the rebrand and redesign. Paths use Freedive names (brand word swapped letter for letter, case preserved).

## How to read this

- **Rows are grounded in code.** Each row was found by reading or grepping the source.
- **Test column.** The test file that exercises the feature, found with `rg`/grep.
  - "(unit)" means a `#[cfg(test)]` module inside a Rust source file.
  - "none found" means no test names the feature.
- **Platforms.**
  - "All" means macOS, Windows and Linux. The Python brain runs on all three: in Freedive.app, in the Windows MSI and in the Linux AppImage.
  - "Web" is the static site. "CI" is GitHub Actions.
- **Credentials column.** "No" means no key and no network service. A local model or a local server is noted as such.
- **Related documents.** Per-flag CLI detail is in [cli-reference.md](cli-reference.md). Per-control Mac app detail is in [macos-app-features.md](macos-app-features.md); the MAC rows below stay at screen and subsystem level.

## 1. CLI

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| CLI-01 | `freedive` console script and `python -m freedive`; `--version`; no abbreviated flags (`allow_abbrev=False`) | All | src/freedive/cli.py, src/freedive/__main__.py, pyproject.toml | No | tests/test_cli_exact_flags.py, tests/test_python_dash_m.py, tests/test_version.py |
| CLI-02 | `run`: agent loop from the terminal, dry-run by default; `--text`, `--provider`, `--decider`, `--max-turns`, `--fps`, `--runs-dir`, `--quiet` | macOS, Windows | src/freedive/cli.py (`cmd_run`, `_run_async`) | Model key for the chosen provider (`fake:demo` needs none) | tests/test_cli_task_input.py, tests/test_cli_task_history.py, tests/test_cli_stops_on_refusal.py |
| CLI-03 | `run --live`: you type `live` to confirm (`--yes-live` skips it); refused with a `fake:` provider and with `--no-tap` on Windows | macOS, Windows | src/freedive/cli.py, src/freedive/safety/terminal.py | Model key | tests/test_confirm_typeahead.py, tests/test_gate_self_launch.py, tests/test_windows_policy.py |
| CLI-04 | `run --voice` / `--voice-file` with `--stt`, `--stt-language`; exit code 3 or 1 when a voice file ends with no accepted request | macOS, Windows | src/freedive/cli.py (`_voice_start`) | STT key unless local STT | tests/test_audio_cli.py, tests/test_voice_file_stt_errors.py, tests/test_voice_decision_errors.py, tests/test_voice_missing_key.py |
| CLI-05 | `run --no-confirm` (confirmations off, except quit/close) and `--no-tap` (no input monitor) | macOS, Windows | src/freedive/cli.py | No | tests/test_cli_exact_flags.py, tests/test_gate_quit_close.py, tests/test_windows_policy.py |
| CLI-06 | Shared flags `--config`, `--key-env VENDOR=ENV`, `--display`, `--exclude-app`, `--capture-backend auto/sck/mss` | macOS, Windows | src/freedive/cli.py (`common`, `_config_from_args`) | No | tests/test_key_vendor_aliases.py, tests/test_config_validation.py, tests/test_mss_capture.py |
| CLI-07 | `doctor` (checks are listed in section 12) with `--ping`, `--ping-spec`, `--stt`, `--stt-language` | All | src/freedive/cli.py (`cmd_doctor`) | `--ping` calls each provider that has a key | tests/test_doctor_ping.py, tests/test_doctor_local_servers.py, tests/test_report_width.py |
| CLI-08 | `models --provider openrouter/vercel` with `--vision`, `--tools`, `--json`, `--refresh`; cached 24 h; marks the models tested with Freedive | All | src/freedive/cli.py (`cmd_models`), src/freedive/catalog.py, src/freedive/tested_models.json | Public model list GET, no key | tests/test_catalog_cache_rows.py, tests/test_catalog_writes.py, tests/test_catalog_tested_metadata.py |
| CLI-09 | `replay [run]`: prints a JSONL run and its six-clock timing table (newest file in a folder) | All | src/freedive/cli.py (`cmd_replay`), src/freedive/telemetry.py | No | tests/test_replay.py, tests/test_replay_bom.py, tests/test_replay_path.py, tests/test_replay_tail.py |
| CLI-10 | `bench capture`: grab and JPEG medians, optional provider pings (`-n`, `--provider`, `--provider-n`) | macOS, Windows | src/freedive/cli.py (`cmd_bench`) | Provider key only with `--provider` | none found |
| CLI-11 | `bench live`: Live mode vs the planner on FixtureApp (all flags are in cli-reference.md) | macOS | src/freedive/bench_live.py | A Live provider key (fake providers possible) | tests/test_bench_live.py, tests/test_bench_client.py, tests/test_bench_client_startup.py, tests/test_bench_voiced_boundaries.py |
| CLI-12 | `serve`: brain WebSocket on `ws://127.0.0.1:8765/v1/session` with `--host`, `--port`, `--provider`, `--decider`, `--stt`, `--config`, `--app-provider`, `--stt-language`, `--runs-dir`, `--pointer`, `--only-named-hosted`; clear errors for a busy port or a bad host | All | src/freedive/cli.py (`cmd_serve`), src/freedive/server/__init__.py | The model provider the brain uses | tests/test_serve_args.py, tests/test_server.py, tests/test_app_provider.py, tests/test_hosted_services_disclosed_1250.py |
| CLI-13 | `speech-model install/status/remove [model]` with line output the app parses | All | src/freedive/cli.py (`cmd_speech_model`), src/freedive/audio/local_speech.py | Hugging Face download (install only) | tests/test_local_speech.py, tests/test_speech_model_storage.py |
| CLI-14 | `mcp [--http 127.0.0.1:PORT]`: MCP over stdio or bearer-token HTTP | All | src/freedive/cli.py (`cmd_mcp`), src/freedive/mcp/__init__.py | `FREEDIVE_MCP_TOKEN` for HTTP | tests/test_server.py, tests/test_mcp_tool_errors.py |
| CLI-15 | `update check/download` with `--json`, `--current`, `--platform`, `--to`, `--progress` | All | src/freedive/update.py (`add_parser`, `cmd_update`) | GitHub Releases API | tests/test_update.py |
| CLI-16 | `notes [--json] [list/add/remove/clear]`: per-app notes; warns when a localized app name differs | All | src/freedive/cli.py (`cmd_notes`, `_notes_json`), src/freedive/app_notes.py | No | tests/test_app_notes.py |
| CLI-17 | Config loading: `~/.config/freedive/config.toml`, then a restricted `./freedive.toml`, `FREEDIVE_<FIELD>` env, flags; config errors exit 2 | All | src/freedive/config.py (`load_config`) | No | tests/test_config_path.py, tests/test_config_errors.py, tests/test_config_validation.py, tests/test_config_key_map_types.py |
| CLI-18 | Terminal output measured in display columns (CJK and emoji widths) | All | src/freedive/console.py | No | tests/test_timing_table.py, tests/test_confirm_typeahead.py |

## 2. Brain / planning

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| BRN-01 | Planner loop: newest frame in, streamed command lines out, each line dispatched as soon as it is complete | All | src/freedive/brain/loop.py | Model provider | tests/test_brain.py, tests/test_empty_plan.py, tests/test_reply_cut.py |
| BRN-02 | Planner prompt and per-turn context: task, notes, element table, platform keys, language | All | src/freedive/brain/prompt.py | No | tests/test_elements.py, tests/test_transient_targets.py, tests/test_inspect_context.py |
| BRN-03 | Command grammar parser. Lenient with bullets, fences, `click(10, 20)` and smart quotes. Verb aliases (`hover`, `hotkey`, `sleep`, ...). Prose lines are kept apart | All | src/freedive/commands.py | No | tests/test_commands.py, tests/test_lines_parity_fixture.py |
| BRN-04 | Command vocabulary: `move`, `click [button] [xN]`, `double`, `drag`, `scroll`, `type`, `press`, `hold`/`release` (key or mouse), `wait`, `inspect`, `say`, `done`, `task add/activate/done`, `note`, `open`, `copy X Y W H` | All | src/freedive/commands.py | No | tests/test_commands.py, tests/test_mouse_hold.py, tests/test_background_recovery.py (copy), tests/test_inspect_never_aborts.py |
| BRN-05 | Element commands on the accessibility table: `press #N`, `click #N`, `type #N "..."`, `focus #N`; re-checked by the client (`stale_target`) | All | src/freedive/elements.py, src/freedive/commands.py | No | tests/test_elements.py, tests/test_element_text.py, tests/test_transient_targets.py, tests/test_replan_ax.py |
| BRN-06 | Instant commands with no model call: scroll up/down [N], page/half page, "another page", next/previous tab, zoom in/out, `press <chord>`, click/double/right click at the pointer, `type <text>`, `open <app/folder/link>`, "again"/"a little more" within 15 s | All | src/freedive/instant.py | No | tests/test_instant.py |
| BRN-07 | Browser-only instant shortcuts (find, back, forward, reload, new tab) plus undo, in English and Spanish, with per-platform keys | All | src/freedive/instant.py (`_SHORTCUT_PHRASES`, `BROWSER_ONLY`) | No | tests/test_instant_shortcuts.py, tests/test_instant_browser_only.py |
| BRN-08 | `open` rules: bare domains with a real IANA TLD become https; `mailto:` with only `subject`/`body`; no DNS lookup | All | src/freedive/open_links.py, src/freedive/tlds.py | No | tests/test_open_links.py, tests/test_open_links_release_checks.py |
| BRN-09 | Guide drawing verbs: `point X Y`/`#N` with a label, `circle`, `arrow`, `highlight`, `box`, `ellipse`, `line`, `stroke`, `step`, `label`, `card`, `text`, `pen`, `marker`, `erase`, `answer`, `clear`, `ink` prefix; element-anchored shapes; budget and limits; 0-1000 grid scaling | All | src/freedive/draw.py | No | tests/test_draw.py, tests/test_guide.py, tests/test_drive_draw_and_turns.py, tests/test_drive_signature_and_stroke_limit.py |
| BRN-10 | Coordinate spaces (`auto`, `pixels`, `norm1000`) and per-model grid conversion | All | src/freedive/config.py (`coordinate_space`), src/freedive/brain/loop.py | No | tests/test_coordinates.py, tests/test_model_space_qwen35_holo_1509.py, tests/test_demo_coordinates.py |
| BRN-11 | Stream guard: runs each streamed line once (repeated or reordered chunks, retries) | All | src/freedive/brain/stream_guard.py | No | tests/test_stream_repeats.py |
| BRN-12 | Turn robustness: repeated-plan detection, retry after a model blip or an unreadable reply, refused turns stop, settle/feedback wait, frame wait budget | All | src/freedive/brain/loop.py | Model provider | tests/test_planner_repeats.py, tests/test_model_blip_retry.py, tests/test_unreadable_reply_retry.py, tests/test_refused_turns_stop_1226.py, tests/test_settle_race.py, tests/test_frame_wait_budget.py |
| BRN-13 | Platform-aware planning: ctrl shortcuts for Windows/Linux clients, from `session.create.platform` | All | src/freedive/platforms.py | No | tests/test_platform.py, tests/test_protocol_spec.py |
| BRN-14 | Brain server: one WebSocket session per app, one acting turn at a time, `session.created` with recipients | All | src/freedive/server/session.py, src/freedive/server/__init__.py | No | tests/test_server.py, tests/test_session_timeout.py, tests/test_disconnect_cleanup.py |
| BRN-15 | Dispatch bridge: planner lines go to `computer.commands`, client acks, `confirm.request`, `clock.report` | All | src/freedive/server/dispatch.py | No | tests/test_server.py, tests/test_clock_report_without_cmd_id_1226.py, tests/test_stop_before_send.py |
| BRN-16 | Wire protocol v1: JSON Schema envelope `{type,id,session,ts,data}`, 13-byte binary media header, 34 event types, capabilities `ax.query`, `ax.elements`, `live`, `voice.out`, `draw`, `draw.visible`, `routines` | All | protocol/freedive-protocol.v1.json, protocol/README.md | No | tests/test_protocol_spec.py, app/Tests/FreediveCoreTests/ProtocolSpecTests.swift, clients/core/tests/spec.rs, clients/protocol/tests/spec.rs |
| BRN-17 | Owner-only local control channel: unix socket in `~/.freedive` (0700); token-protected loopback TCP on Windows | All | src/freedive/server/__init__.py | No | tests/test_shutdown_control.py, tests/test_windows_control.py |
| BRN-18 | Owner-token handshake (HMAC proof) between the app or client and a brain it started; `FREEDIVE_EXIT_WITH_APP` | All | src/freedive/server/__init__.py (`take_owner_token`, `owner_proof`) | No | tests/test_owner_token.py, tests/test_firstrun.py |
| BRN-19 | Live mode agent: one realtime session hears and sees, tools `act`, `find`, `check`, `say`, `draw`, `task`; raw coordinates accepted only near a `find` result | All (brain), driven from macOS | src/freedive/live/agent.py | Live provider key | tests/test_live.py, tests/test_live_act_limit.py, tests/test_live_agent_refs.py, tests/test_live_burst.py |
| BRN-20 | Live target resolver: accessibility tree first, then a grounding model (`grounder`, default `gemini-computer-use:gemini-3.5-flash-lite`) | All | src/freedive/live/resolve.py | Grounder provider key (accessibility path needs none) | tests/test_live.py, tests/test_transient_targets.py |
| BRN-21 | Live backends: `gemini-live:` (default `gemini-live-1`), `gemini-duplex:` (`gemini-live-duplex-1`, full duplex), `openai-realtime:`, `qwen:` (experimental, CLI only), `fake:`; same-vendor fallbacks | All | src/freedive/live/__init__.py, src/freedive/live/gemini.py, src/freedive/live/interactions.py, src/freedive/live/openai.py, src/freedive/live/qwen.py, src/freedive/live/fake.py | Gemini, OpenAI or DashScope key | tests/test_live.py, tests/test_live_duplex.py, tests/test_live_late_disconnect_1374.py |
| BRN-22 | Pointer lane: `point "instruction"` handed to a Dexter-1 server; returned clicks, scrolls and drags pass the gate; `wss://` or loopback only unless `FREEDIVE_DEXTER_ALLOW_CLEARTEXT=1` | All | src/freedive/point/__init__.py, src/freedive/point/dexter.py, src/freedive/point/gestures.py, src/freedive/point/wire.py | A user-run Dexter server (`FREEDIVE_DEXTER_URL`, optional `FREEDIVE_DEXTER_KEY`) | tests/test_pointer.py, tests/test_gestures.py, tests/test_point_decline.py |
| BRN-23 | Default model: the benchmark's best model that passed every safety check, per provider (`model_picks.json`); a model you choose wins | All | src/freedive/first_model.py, src/freedive/model_picks.json | No | tests/test_first_model.py, tests/test_bench_report.py |
| BRN-24 | Session memory (`memory.set`) and "insert answer" (`answer.insert` types the answer through the gate) | All (sent by macOS) | src/freedive/server/session.py | No | tests/test_companion.py, tests/test_acting_lock.py |
| BRN-25 | Rust port of the line grammar, key names, links, element tables, mapping and draw budget (library only, parity-tested) | OS-neutral | clients/brain/lines/src/lib.rs, clients/brain/pycompat/src/lib.rs | No | clients/brain/lines/tests/parity.rs, clients/brain/lines/tests/act_parity.rs, tests/test_lines_parity_fixture.py |

## 3. Actions / executor

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| ACT-01 | Command to OS events, pure, so dry-run prints exactly what live would post | All | src/freedive/act/events.py | No | tests/test_act.py, tests/test_guide.py, tests/test_windows_input.py |
| ACT-02 | Executor: posts live or prints in dry-run, releases held keys and buttons | macOS, Windows | src/freedive/act/executor.py, src/freedive/act/backend.py | No | tests/test_act.py, tests/test_let_go_where_pressed.py, tests/test_mouse_hold.py |
| ACT-03 | Screenshot pixels to global points (Retina, multiple displays, negative origins) | All | src/freedive/act/mapping.py | No | tests/test_act.py, tests/test_mouse_hold.py |
| ACT-04 | Quartz CGEvent injection, tagged so the input monitor ignores it | macOS | src/freedive/act/quartz.py | Accessibility permission | tests/test_brain.py, tests/test_stop_before_send.py |
| ACT-05 | SendInput injection, tagged in `dwExtraInfo`; per-character pacing for drive typing | Windows | src/freedive/act/windows.py, src/freedive/_win32.py | No | tests/test_windows_input.py, tests/test_windows_drive_type_pacing.py |
| ACT-06 | Key names to virtual key codes and modifiers; chord parsing | All | src/freedive/act/keys.py | No | tests/test_session_chords.py, tests/test_act.py |
| ACT-07 | AX helpers: read the element under a point, press it (fail soft) | macOS | src/freedive/act/ax.py | Accessibility permission | tests/test_brain.py |
| ACT-08 | Bring the target app back to the front before keyboard input after a terminal prompt | macOS, Windows | src/freedive/act/focus.py | No | tests/test_cli_refocus.py |
| ACT-09 | `copy X Y W H`: the brain crops the frame and the client puts the image on the clipboard | All (brain), macOS client | src/freedive/commands.py, app/Sources/FreediveCore/Commands.swift | No | tests/test_background_recovery.py, app/Tests/FreediveClientTests/InstantClientTests.swift |
| ACT-10 | Background `open` without taking focus, and a note when Background cannot open | macOS | src/freedive/server/session.py, app/Sources/FreediveCore/OpenTarget.swift | No | tests/test_background_open_note.py, app/Tests/FreediveCoreTests/OpenCommandTests.swift |

## 4. Safety

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| SAF-01 | Safety gate ordering: hard deny, then always-confirm, then decider risk score (with timeout and offline fallback), then risky-name floor | All | src/freedive/safety/gate.py | Decider key (the `local` fallback needs none) | tests/test_gate_round3.py, tests/test_gate_round4.py, tests/test_gate_round5.py, tests/test_safety_decider_fallback.py |
| SAF-02 | Hard deny: dangerous shell text, typing `sudo` into a terminal, typing a Freedive agent command with its checks off (starting one asks) | All | src/freedive/safety/gate.py | No | tests/test_gate_self_launch.py, tests/test_gate_typed_line.py, tests/test_gate_bypasses.py, tests/test_hold_bypass_probes.py |
| SAF-03 | Always confirm: delete combos, quit app, close window/tab, send shortcuts, typed text with a line break | All | src/freedive/safety/gate.py | No | tests/test_gate_quit_close.py, tests/test_gate_focus_holds.py |
| SAF-04 | Risk floor: target elements named Send, Delete, Pay or Submit, and risky dialog buttons, ask even on a low score | All | src/freedive/safety/gate.py | No | tests/test_gate_floor.py, tests/test_risk_word_forms.py, tests/test_gate_rust_dialog.py |
| SAF-05 | Fast path: plain one-line `type #N` and `press #N` on ordinary named text fields skip the decider | All | src/freedive/safety/gate.py (`fast_name_ok`) | No | tests/test_gate_fast_path.py |
| SAF-06 | Confirmations off (`confirmations=false`, `--no-confirm`, Settings > Safety): quit and close still ask; deny still applies | All | src/freedive/safety/gate.py, src/freedive/config.py | No | tests/test_gate_quit_close.py, tests/test_gate_never_laxer.py |
| SAF-07 | Dry-run reports `confirm` as "would ask"; live terminal prompts discard type-ahead; no answer means no | macOS, Windows | src/freedive/safety/terminal.py | No | tests/test_confirm_typeahead.py, tests/test_gate_preview.py |
| SAF-08 | Kill switch: Esc twice within 1 s stops everything and releases held keys | All | src/freedive/safety/killswitch.py | No | tests/test_brain.py, tests/test_stop_before_send.py, tests/test_windows_hook.py |
| SAF-09 | User input interrupts the agent: listen-only CGEventTap on macOS, LL hooks on Windows; the agent's own events are ignored | macOS, Windows | src/freedive/act/interrupt.py, src/freedive/act/interrupt_win.py | Input Monitoring (macOS) | tests/test_windows_hook.py, tests/test_brain.py |
| SAF-10 | One acting agent per computer: an exclusive lock file in the home folder | All | src/freedive/safety/acting.py | No | tests/test_acting_lock.py |
| SAF-11 | Egress allowlist: MCP or client-named providers and deciders must match the user's config, `allowed_providers`/`allowed_deciders`, or local loopback servers | All | src/freedive/safety/egress.py | No | tests/test_egress_allowlist.py |
| SAF-12 | A local planner keeps the safety check and STT local unless a hosted one is named; `--only-named-hosted` | All | src/freedive/safety/egress.py (`keep_local`, `keep_unnamed_local`) | No | tests/test_local_planner_keeps_jobs_local_1220.py, tests/test_hosted_services_disclosed_1250.py |
| SAF-13 | Routines: session-only named plans, replay gated again (no raw commands or AX values serialized) | All (brain) | src/freedive/server/routines.py, src/freedive/tasks/routines.py | No | tests/test_routines.py, tests/test_routine_steps.py, tests/test_routine_errors.py, tests/test_routine_replay_asks_again.py |
| SAF-14 | Rust port of the safety gate (deny rules, risk rules, keys, pending list), parity- and backtracking-tested | OS-neutral | clients/brain/gate/src/lib.rs | No | clients/brain/gate/tests/parity.rs, clients/brain/gate/tests/backtracking.rs, tests/test_gate_parity_fixture.py, tests/test_gate_backtracking.py |
| SAF-15 | Untrusted working-directory config cannot reroute traffic, keys or the decider | All | src/freedive/config.py (`CWD_CONFIG_UNTRUSTED`) | No | tests/test_config_path.py |

## 5. Voice & speech

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| VOI-01 | Audio sources: paced or fast WAV files, live microphone (`voice` extra), resampling | macOS, Windows | src/freedive/audio/sources.py | No | tests/test_audio_resample.py, tests/test_wav_truncation.py, tests/test_wav_write_validation.py, tests/test_windows_microphone.py |
| VOI-02 | Energy VAD with adaptive noise floor, hangover and noise escape | All | src/freedive/audio/vad.py | No | tests/test_vad_noise_escape.py, tests/test_vad_empty_frame.py |
| VOI-03 | Voice pipeline: partial transcripts and an "addressed to agent" decision start the work before you finish talking | All | src/freedive/audio/voice.py | STT and decider | tests/test_voice_e2e.py, tests/test_voice_partial_cancel.py, tests/test_voice_snapshots.py, tests/test_voice_decision_errors.py |
| VOI-04 | Early transcription in the end-of-speech pause (`stt_early` auto/on/off) | All | src/freedive/audio/early.py | STT | tests/test_early_stt.py |
| VOI-05 | Utterance checks: silence is never transcribed; non-speech tags dropped | All | src/freedive/audio/utterance.py | No | tests/test_canary_language.py, tests/test_voice_file_stt_errors.py |
| VOI-06 | STT specs: `openai:`, `groq:`, `openai-compatible:`, `gemini:`, `deepseek:asr`, `whisper-local[:model]`, `off`, `fake:` | All | src/freedive/audio/stt.py (`make_stt`) | Key per hosted STT; whisper-local needs a loopback server | tests/test_voice_local.py, tests/test_key_vendor_aliases.py, tests/test_server.py |
| VOI-07 | whisper-local: loopback only, no redirects, no proxy, no key; Live refused while on | macOS | src/freedive/audio/stt.py (`LocalWhisper`, `loopback_url`, `voice_stays_local`) | A local whisper.cpp server | tests/test_voice_e2e.py, tests/test_missing_key_544.py, tests/test_issue544_local_voice.py |
| VOI-08 | On-device models `parakeet:v3`, `canary:180m-flash`, `whisper:small`, `whisper:turbo` (ONNX Runtime). Pinned revision with SHA-256 check; reuses Handy's copy; preload at serve | All | src/freedive/audio/local_speech.py | Hugging Face for the one-time download | tests/test_local_speech.py, tests/test_speech_model_storage.py, tests/test_canary_language.py |
| VOI-09 | Spoken language `stt_language` / `--stt-language` (ISO 639-1 or auto), named in the planner prompt | All | src/freedive/audio/stt.py (`normalize_language`) | No | tests/test_audio_cli.py, tests/test_canary_language.py |
| VOI-10 | Push-to-talk audio over the session (binary frames), stop and stale-audio handling, speech fallback | All | src/freedive/server/session.py | STT | tests/test_issue264_ptt.py, tests/test_session_audio_stop.py, tests/test_stale_voice.py, tests/test_speech_fallback.py |
| VOI-11 | Missing STT key: keeps listening and reports each failure once, pointing to `--stt`/`--decider` | All | src/freedive/audio/stt.py (`missing_key`), src/freedive/cli.py | No | tests/test_voice_missing_key.py, tests/test_voice_session_errors.py, tests/test_voice_startup.py |
| VOI-12 | Spoken replies: `say` lines and the `voice.out` capability (TTS runs in the client) | All (brain), macOS | src/freedive/commands.py, app/Sources/FreediveClient/Speech.swift | OpenAI key only for the OpenAI voice | app/Tests/FreediveClientTests/SpokenReplyTests.swift, tests/test_commands.py |
| VOI-13 | Microphone failure reported once before retrying; keeps listening | macOS, Windows | src/freedive/audio/voice.py, src/freedive/audio/sources.py | No | tests/test_mic_feedback.py |

## 6. Screen capture

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| CAP-01 | Continuous change-gated capture loop with heartbeat, downscale (`max_edge` 1280) and JPEG quality 70 | macOS, Windows | src/freedive/capture/capturer.py, src/freedive/capture/gate.py | Screen Recording (macOS) | tests/test_frame_counts.py, tests/test_cli_capture_loss.py |
| CAP-02 | Backends: ScreenCaptureKit with app exclusion by bundle id; mss fallback | macOS, Windows | src/freedive/capture/backends.py | Screen Recording | tests/test_mss_capture.py |
| CAP-03 | Display enumeration and cursor position (Quartz, Win32) | macOS, Windows | src/freedive/capture/displays.py, src/freedive/capture/displays_win.py | No | tests/test_windows_display.py |
| CAP-04 | Timestamped frame ring buffer with async wait | All | src/freedive/capture/ring.py | No | tests/test_frames_held.py, tests/test_frame_hold_recovery.py |
| CAP-05 | Frames from the client over the session (`media.frame.meta` plus binary), notifications | All | src/freedive/server/session.py | No | tests/test_frame_receive.py, tests/test_frame_notifications.py |
| CAP-06 | Private-mode frame guard for tests and benchmarks (`lit_outside`) | All | src/freedive/privacy.py | No | tests/test_privacy.py |

## 7. Providers / models

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| PRV-01 | Provider registry `vendor:model` with lazy imports and plain HTTP adapters (no vendor SDKs) | All | src/freedive/providers/__init__.py, src/freedive/providers/_http.py, src/freedive/providers/base.py | Per vendor | tests/test_providers.py, tests/test_providers_plus.py, tests/test_http_client_loops.py |
| PRV-02 | `openai:` / `openai-responses:` (Responses API, streamed) | All | src/freedive/providers/openai_responses.py | OPENAI_API_KEY | tests/test_openai_adapters.py |
| PRV-03 | `openai-realtime:` / `realtime:` (WebSocket) | All | src/freedive/providers/openai_realtime.py | OPENAI_API_KEY | tests/test_providers.py, tests/test_live.py |
| PRV-04 | `anthropic:` / `claude:` (Messages API, streamed) | All | src/freedive/providers/anthropic.py | ANTHROPIC_API_KEY | tests/test_providers.py |
| PRV-05 | `gemini:` / `google:` (streamed, thinking budget) | All | src/freedive/providers/gemini.py | GEMINI_API_KEY | tests/test_gemini_providers.py, tests/test_gemini_thinking_budget.py |
| PRV-06 | `gemini-live:` (audio and frames in, 1 fps cap, context compression, resumption) | All | src/freedive/providers/gemini_live.py | GEMINI_API_KEY | tests/test_gemini_providers.py, tests/test_live.py |
| PRV-07 | `gemini-computer-use:` (native computerUse actions to command lines, 0-999 grid) | All | src/freedive/providers/gemini_computer_use.py | GEMINI_API_KEY | tests/test_gemini_providers.py, tests/test_coordinates.py, tests/test_mouse_hold.py |
| PRV-08 | `openrouter:<model id>` (with reasoning settings) | All | src/freedive/providers/openrouter.py | OPENROUTER_API_KEY | tests/test_openrouter_reasoning.py, tests/test_providers_plus.py |
| PRV-09 | `deepseek:` (Chat Completions, thinking off; `deepseek-v4-pro` is text only) | All | src/freedive/providers/deepseek.py | DEEPSEEK_API_KEY | tests/test_providers.py |
| PRV-10 | `vercel:<provider/model>` (Vercel AI Gateway) | All | src/freedive/providers/vercel.py | AI_GATEWAY_API_KEY | tests/test_providers_plus.py, tests/test_app_provider.py |
| PRV-11 | `ollama:`, `lmstudio:`, `vllm:`, `openai-compatible:` local or self-hosted servers; optional `OLLAMA_API_KEY`; `[base_urls]` and `[keys]` config; cleartext to remote hosts refused | All | src/freedive/providers/openai_compatible.py, src/freedive/config.py | Local server (key optional) | tests/test_ollama_api_key_1276.py, tests/test_local_timeout_1225.py, tests/test_doctor_local_servers.py |
| PRV-12 | `chatgpt:` / `codex:` ChatGPT plan through the user's Codex CLI app-server, locked down to one tool | All | src/freedive/providers/chatgpt.py | ChatGPT sign-in through `codex login` | tests/test_chatgpt_provider.py |
| PRV-13 | `fake:` scripted providers (`fake:demo`, fixture scripts) for the demo and tests | All | src/freedive/providers/fake.py | No | tests/test_fake_script_file.py, tests/test_demo_coordinates.py |
| PRV-14 | SSE parsing, warm provider connections, model error wording, key redaction in errors | All | src/freedive/providers/_http.py | No | tests/test_provider_sse.py, tests/test_provider_warm.py, tests/test_model_errors.py |
| PRV-15 | Decider registry: `local`/`heuristic`, `openai:` (Decisions API), `gemini-decision[:model]` / `gemini:gemini-decision-2`, `structured:<provider>`, `jev[...]` / `jev:openrouter:...`, `nemotron[:model]`, `fake` | All | src/freedive/decide/__init__.py, src/freedive/decide/base.py | Per backend (local and nemotron need no key) | tests/test_openai_adapters.py, tests/test_gemini_decider.py, tests/test_nemotron_decider.py, tests/test_decide_malformed.py |
| PRV-16 | Offline heuristic decider (default without a key; gate fallback on timeout) | All | src/freedive/decide/local.py | No | tests/test_local_decider.py, tests/test_local_decider_word_forms.py |
| PRV-17 | Key lookup from env at call time; `--key-env`; vendor aliases; missing-key fallbacks | All | src/freedive/config.py (`DEFAULT_KEY_ENVS`, `api_key`) | No | tests/test_key_vendor_aliases.py, tests/test_missing_key.py, tests/test_missing_key_544.py |
| PRV-18 | App's model choice passed to the brain (`--app-provider`); config and env win | All | src/freedive/config.py (`_app_provider`) | No | tests/test_app_provider.py |

## 8. Modes

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| MOD-01 | Dry-run: plans and maps events, posts nothing; default for the CLI and the protocol | All | src/freedive/server/session.py, src/freedive/cli.py, protocol/freedive-protocol.v1.json (`x-modes`) | No | tests/test_protocol_spec.py, tests/test_gate_preview.py |
| MOD-02 | Background (app default): acts in the target app through AX or per-pid events; the pointer never moves; Cmd+A selection check | macOS (Windows and Linux clients with `--private`) | app/Sources/FreediveClient/Executor.swift, src/freedive/server/session.py | No | tests/test_background_recovery.py, tests/test_issue86_background_done.py, app/Tests/FreediveClientTests/BackgroundSelectAllTests.swift |
| MOD-03 | Drive: real mouse and keyboard; needs "Allow Drive mode" consent; your input takes over | macOS | app/Sources/FreediveClient/EventPoster.swift, src/freedive/server/session.py | No | tests/test_private_drive_shortcuts.py, app/Tests/FreediveClientTests/PlanningTakeoverTests.swift |
| MOD-04 | Guide: explains, points and draws; every acting command refused by the client | All | src/freedive/draw.py, app/Sources/FreediveClient/UI/DrawOverlay.swift | Model provider | tests/test_guide.py, app/Tests/FreediveClientTests/GuideTests.swift, app/Tests/FreediveClientTests/GuideEndToEndTests.swift |
| MOD-05 | Private mode (one app): frames, accessibility and `open` limited to the shared app; fails closed | macOS, Windows, Linux clients | app/Sources/FreediveCore/CapturePlan.swift, clients/core/src/privacy.rs | No | app/Tests/FreediveCoreTests/CapturePlanTests.swift, clients/core/tests/session_fake.rs |
| MOD-06 | Mode switching while idle (`freedive_set_mode`, popover segments) | All | src/freedive/mcp/__init__.py, app/Sources/FreediveApp/Components.swift | No | tests/test_server.py |

## 9. MCP

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| MCP-01 | stdio MCP server (FastMCP) | All | src/freedive/mcp/__init__.py (`build`, `run`) | No | tests/test_server.py |
| MCP-02 | HTTP transport bound to 127.0.0.1 only; bearer token from `FREEDIVE_MCP_TOKEN` (32+ characters), constant-time compare, 401 otherwise | All | src/freedive/mcp/__init__.py (`LocalHTTP`) | Token | tests/test_server.py |
| MCP-03 | `freedive_observe`: latest JPEG, frame seq, mode, label, tasks | All | src/freedive/mcp/__init__.py | No | tests/test_server.py |
| MCP-04 | `freedive_run_task` (text, mode, provider, decider; egress-checked) and `freedive_task_status` / `freedive_tasks` with outcome `needs_input`, `completed`, `stopped` | All | src/freedive/mcp/__init__.py | Model provider | tests/test_mcp_task_outcome.py, tests/test_task_ids_across_sessions.py, tests/test_egress_allowlist.py |
| MCP-05 | `freedive_act`: command lines through the gate in the current mode | All | src/freedive/mcp/__init__.py | No | tests/test_mcp_tool_errors.py |
| MCP-06 | `freedive_decide`: predicate, choice and score questions | All | src/freedive/mcp/__init__.py | Decider key | tests/test_mcp_decide_label.py |
| MCP-07 | `freedive_point`: one instruction to the pointer lane | All | src/freedive/mcp/__init__.py | Dexter server | tests/test_pointer.py |
| MCP-08 | `freedive_stop` and `freedive_set_mode` (drive consent only from the app) | All | src/freedive/mcp/__init__.py | No | tests/test_server.py, tests/test_mcp_tool_errors.py |
| MCP-09 | Without an app connected, the MCP bridge captures the screen itself and runs dry-run only | macOS, Windows | src/freedive/mcp/__init__.py (`Bridge`) | No | tests/test_server.py |

## 10. Background tasks

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| TSK-01 | SQLite task store: active, queued, done and stopped tasks with notes and history | All | src/freedive/tasks/__init__.py | No | tests/test_task_queries.py, tests/test_task_updates.py, tests/test_data_dir.py |
| TSK-02 | Planner task lines `task add/activate/done`, `note`; client `task.activate/dismiss/finish`; `task.updated` events | All | src/freedive/server/session.py, src/freedive/commands.py | No | tests/test_task_note_ack.py, tests/test_task_asked.py, tests/test_commands.py |
| TSK-03 | Task ids unique across sessions; failures named plainly | All | src/freedive/server/__init__.py (`_task_id_start`), src/freedive/server/session.py | No | tests/test_task_ids_across_sessions.py, tests/test_task_failure_messages.py |
| TSK-04 | CLI task history and task input | macOS, Windows | src/freedive/cli.py | No | tests/test_cli_task_history.py, tests/test_cli_task_input.py |
| TSK-05 | Mac app task list and history UI | macOS | app/Sources/FreediveApp/AppState.swift, app/Sources/FreediveApp/HistoryView.swift | No | app/Tests/FreediveAppTests/TaskBookTests.swift, app/Tests/FreediveAppTests/HistoryViewTests.swift |

## 11. Updates

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| UPD-01 | Update check: one GET to the GitHub releases API with `User-Agent: Freedive-update-check`, no ids | All | src/freedive/update.py (`check`) | GitHub API | tests/test_update.py |
| UPD-02 | Download and verify: Ed25519-signed `freedive-update.json` against shipped public keys, SHA-256 of the installer, 0700 folder | All | src/freedive/update.py (`download`), src/freedive/update_keys.json | GitHub Releases | tests/test_update.py |
| UPD-03 | Mac update UI: "Check for Updates…", opt-in daily check, install, rollback ("Go back to Freedive X…") | macOS | app/Sources/FreediveApp/UpdateController.swift, app/Sources/FreediveCore/UpdateCheck.swift, app/Sources/FreediveCore/UpdateInstall.swift | GitHub Releases | app/Tests/FreediveCoreTests/UpdateCheckTests.swift, app/Tests/FreediveCoreTests/UpdateInstallTests.swift, app/Tests/FreediveAppTests/UpdateSettingsTests.swift |
| UPD-04 | Headless `freedive-client update check/install/brain/rollback` and the e2e update script against a fake GitHub | macOS | app/Sources/freedive-client/Update.swift, app/scripts/e2e_update.sh | Local only | app/scripts/e2e_update.sh (itself), tests/fake_github.py |

## 12. Diagnostics / doctor

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| DOC-01 | Terminal permissions: Screen Recording, Accessibility and Input Monitoring on macOS; capture, input injection elevation and microphone on Windows | macOS, Windows | src/freedive/cli.py (`_perm_checks`) | No | tests/test_doctor_ping.py, tests/test_windows_policy.py |
| DOC-02 | Freedive.app's own permissions, read from `readiness.json` | macOS | src/freedive/app_status.py | No | tests/test_app_status.py |
| DOC-03 | Displays and cursor position | macOS, Windows | src/freedive/cli.py (`cmd_doctor`) | No | none found |
| DOC-04 | Provider keys, names only (openai, anthropic, gemini, openrouter, deepseek, vercel, openai-compatible, typesafe, deepgram) | All | src/freedive/cli.py (`cmd_doctor`) | No | tests/test_doctor_ping.py |
| DOC-05 | Local OpenAI-compatible servers reachable (ollama, lmstudio, vllm; no proxy) | All | src/freedive/cli.py (`_local_servers`) | Local servers | tests/test_doctor_local_servers.py |
| DOC-06 | Data folder report: private, writable, size of each store | All | src/freedive/datadir.py | No | tests/test_doctor_data_folder.py |
| DOC-07 | Configured provider, decider and STT; the app's selected model and whether its key is available; brain running on 8765 | All | src/freedive/cli.py (`selected_key_report`) | No | tests/test_doctor_selected_local.py |
| DOC-08 | `--ping`: 20-token text request per provider; inconclusive counts as a failure | All | src/freedive/cli.py (`_ping`, `_ping_specs`) | Provider keys (charges may apply) | tests/test_doctor_ping.py |
| DOC-09 | Pointer lane, voice/STT, ChatGPT plan and agent-CLI sign-in checks | All | src/freedive/cli.py (`pointer_check`, `voice_check`, `chatgpt_plan_check`), src/freedive/accounts.py | Runs the `codex`/`claude`/`agy` status commands | tests/test_accounts.py, tests/test_accounts_timeout.py, tests/test_pointer.py |
| DOC-10 | Numbered plain-words fix list with the System Settings page; a note when terminal permissions matter only for `run` | All | src/freedive/cli.py (`doctor_fixes`, `doctor_notes`) | No | tests/test_report_width.py, tests/test_firstrun.py |
| DOC-11 | Signed-in agent CLIs detected without reading their credential files | macOS | src/freedive/accounts.py | Vendor CLIs installed | tests/test_accounts.py |

## 13. Privacy / telemetry

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| PRI-01 | No telemetry: local JSONL timing logs only under `runs/` (frames not stored, typed text is) | All | src/freedive/telemetry.py | No | tests/test_replay.py, tests/test_safety_tasks_capture.py |
| PRI-02 | Six per-action clocks (observation, transport, inference, dispatch, app response, feedback) and the timing table | All | src/freedive/clock.py, src/freedive/brain/__init__.py (`timing_table`) | No | tests/test_timing_table.py, tests/test_clock_report_without_cmd_id_1226.py |
| PRI-03 | Credential redaction in errors and logs | All | src/freedive/redact.py | No | tests/test_redact.py |
| PRI-04 | Hosted-services disclosure (`session.created` recipients); clients ask for consent before the first frame | All | src/freedive/server/session.py, clients/core/src/disclosure.rs | No | tests/test_hosted_services_disclosed_1250.py, app/Tests/FreediveAppTests/BrainReportedRecipientsTests.swift |
| PRI-05 | Per-app notes sent only while that app is the target or frontmost; `app_notes = false` turns them off; never change safety | All | src/freedive/app_notes.py | No | tests/test_app_notes.py |
| PRI-06 | Data folder `~/.freedive` and storage paths owner-only | All | src/freedive/config.py (`data_dir`), src/freedive/datadir.py | No | tests/test_storage_paths.py, tests/test_data_dir.py |
| PRI-07 | Element tables accepted only from clients limited to one target app; password fields never read | All | src/freedive/elements.py | No | tests/test_elements.py, app/Tests/FreediveClientTests/SecureFieldMaskTests.swift |
| PRI-08 | Mac data-flow disclosure (onboarding and menu bar "Screen → provider") | macOS | app/Sources/FreediveCore/Disclosure.swift | No | app/Tests/FreediveCoreTests/DisclosureTests.swift |

## 14. macOS app

Per-control detail is in [macos-app-features.md](macos-app-features.md).

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| MAC-01 | App entry and launch modes: normal, `--shot NAME`, `--self-test DIR`, `--render-onboarding DIR` | macOS | app/Sources/FreediveApp/main.swift | No | none found (dispatcher) |
| MAC-02 | Menu-bar status item with activity icon; right-click menu (Check for Updates, rollback, Settings) | macOS | app/Sources/FreediveApp/main.swift | GitHub for updates | app/Tests/FreediveAppTests/MenuBarActivityTests.swift, app/Tests/FreediveAppTests/UpdateSettingsTests.swift |
| MAC-03 | Popover: ask field, model offer, Recent with "See all", footer (History, Settings, Quit) | macOS | app/Sources/FreediveApp/PopoverView.swift | Model through the brain | app/Tests/FreediveAppTests/PopoverLayoutTests.swift |
| MAC-04 | Popover mode switch (Dry-run, Background, Drive, Guide) | macOS | app/Sources/FreediveApp/Components.swift | No | app/Tests/FreediveClientTests/PlanningTakeoverTests.swift (mode logic) |
| MAC-05 | Popover Live toggle | macOS | app/Sources/FreediveApp/PopoverView.swift, app/Sources/FreediveApp/AppState.swift | Live provider key | app/Tests/FreediveAppTests/LiveRefusedTests.swift, app/Tests/FreediveAppTests/LiveReconnectFailureTests.swift |
| MAC-06 | Floating command box when the menu-bar icon is hidden (notch) or on Dock reopen | macOS | app/Sources/FreediveCore/CommandBox.swift | No | app/Tests/FreediveCoreTests/CommandBoxTests.swift |
| MAC-07 | Onboarding flow and window | macOS | app/Sources/FreediveApp/OnboardingView.swift, app/Sources/FreediveCore/Onboarding.swift | Depends on the step | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift, app/Tests/FreediveAppTests/OnboardingAccessibilityTests.swift |
| MAC-08 | Onboarding: pick agent (detected CLI accounts, manual providers, Demo, key entry) | macOS | app/Sources/FreediveApp/OnboardingAgentStep.swift | Provider key or ChatGPT sign-in (Demo needs none) | app/Tests/FreediveAppTests/OnboardingManualProvidersTests.swift, app/Tests/FreediveAppTests/OnboardingModelChangeTests.swift |
| MAC-09 | Onboarding: "See it work first" instant dry run with no model and no permission | macOS | app/Sources/FreediveApp/OnboardingAgentStep.swift | No | app/Tests/FreediveAppTests/FirstLookTests.swift |
| MAC-10 | Onboarding: what is sent and to whom (whole screen or Private); consent | macOS | app/Sources/FreediveApp/ShareView.swift | No | app/Tests/FreediveCoreTests/DisclosureTests.swift (wording) |
| MAC-11 | Onboarding: permissions (Screen Recording, Accessibility, Microphone), auto-advance, Quit & Reopen | macOS | app/Sources/FreediveClient/PermissionAdvance.swift, app/Sources/FreediveCore/ControlPermission.swift | No | app/Tests/FreediveClientTests/PermissionAdvanceTests.swift, app/Tests/FreediveCoreTests/ControlPermissionTests.swift |
| MAC-12 | Onboarding: voice step (on-device speech model choice) | macOS | app/Sources/FreediveApp/OnboardingVoiceStep.swift | Model download | app/Tests/FreediveAppTests/SpeechModelsTests.swift |
| MAC-13 | Onboarding: practice dry run on a practice stage | macOS | app/Sources/FreediveApp/OnboardingView.swift, app/Sources/FreediveApp/OnboardingArt.swift | Model (Demo works) | none found |
| MAC-14 | Settings window with 7 panes: General, Voice, Models, Safety, Shortcuts, Privacy, About | macOS | app/Sources/FreediveApp/SettingsView.swift | Depends on the pane | none found (view); logic tests per pane below |
| MAC-15 | Settings > General: behaviour, drawing on screen, startup (launch at login, daily update check), brain auto-start, run onboarding again | macOS | app/Sources/FreediveApp/SettingsView.swift, app/Sources/FreediveClient/Companion.swift | No | app/Tests/FreediveAppTests/UpdateSettingsTests.swift, app/Tests/FreediveClientTests/CompanionClientTests.swift |
| MAC-16 | Settings > Voice: microphone, cloud or local STT, language, models on this Mac, spoken replies | macOS | app/Sources/FreediveApp/SettingsView.swift, app/Sources/FreediveApp/SpeechModel.swift | OpenAI for cloud STT/TTS | app/Tests/FreediveAppTests/SpeechModelsTests.swift |
| MAC-17 | Settings > Models: brain URL and status, provider/model, model picks note, ChatGPT plan row, API keys in Keychain with key check | macOS | app/Sources/FreediveApp/SettingsView.swift, app/Sources/FreediveCore/KeyCheck.swift | Provider keys | app/Tests/FreediveCoreTests/KeyCheckTests.swift, app/Tests/FreediveClientTests/KeychainDraftTests.swift |
| MAC-18 | Settings > Safety: confirmations, countdown, Allow Drive mode, Esc-Esc, pointer tolerance (sensitive, standard, assistive) | macOS | app/Sources/FreediveApp/SettingsView.swift, app/Sources/FreediveCore/Safety.swift | No | app/Tests/FreediveCoreTests/PointerToleranceTests.swift, app/Tests/FreediveCoreTests/SafetyTests.swift |
| MAC-19 | Settings > Shortcuts: push to talk (⌃Space, or ⌃⇧Space with several input sources), open command box, extra stop, confirm/cancel; recorder | macOS | app/Sources/FreediveApp/ShortcutRecorder.swift, app/Sources/FreediveCore/Shortcuts.swift | No | app/Tests/FreediveCoreTests/SystemShortcutsTests.swift |
| MAC-20 | Settings > Privacy: capture mode and shared app, what the model sees, memory, notes for one app, permissions | macOS | app/Sources/FreediveApp/SettingsView.swift, app/Sources/FreediveApp/AppNotesModel.swift, app/Sources/FreediveCore/Memory.swift | Brain (`notes --json`) | app/Tests/FreediveCoreTests/AppNotesTests.swift, app/Tests/FreediveCoreTests/CompanionTests.swift |
| MAC-21 | Settings > About: version, "Copy a report" diagnostic (keys and screen text redacted) | macOS | app/Sources/FreediveCore/DiagnosticReport.swift, app/Sources/FreediveApp/AppState+Report.swift | No | app/Tests/FreediveAppTests/DiagnosticReportAppTests.swift |
| MAC-22 | History view with per-action timing | macOS | app/Sources/FreediveApp/HistoryView.swift | No | app/Tests/FreediveAppTests/HistoryViewTests.swift |
| MAC-23 | Global hotkeys and push to talk (microphone open only while held) | macOS | app/Sources/FreediveApp/main.swift (`Hotkey`), app/Sources/FreediveClient/Audio.swift | Microphone permission | app/Tests/FreediveClientTests/MicTapFormatTests.swift, app/Tests/FreediveAppTests/ListeningAudioWatchTests.swift |
| MAC-24 | Companion overlay with states (idle, listening, thinking, working, waiting, paused, error, done), flight to targets, notices | macOS | app/Sources/FreediveClient/UI/Overlay.swift, app/Sources/FreediveClient/UI/BuddyModel.swift, app/Sources/FreediveClient/UI/Flight.swift, app/Sources/FreediveCore/CompanionNotice.swift | No | app/Tests/FreediveClientTests/FlightDispatchTests.swift, app/Tests/FreediveCoreTests/CompanionNoticeTests.swift, app/Tests/FreediveAppTests/CompanionRecoveryTests.swift |
| MAC-25 | Confirmation pill: countdown, Cancel/Now, Return/Esc | macOS | app/Sources/FreediveClient/UI/Overlay.swift | No | app/Tests/FreediveClientTests/ConfirmPillTests.swift |
| MAC-26 | Draw overlay (Guide ink, answer cards, Esc clears) and offscreen draw shots | macOS | app/Sources/FreediveClient/UI/DrawOverlay.swift, app/Sources/FreediveClient/UI/DrawLayer.swift, app/Sources/FreediveCore/Draw.swift | No | app/Tests/FreediveClientTests/DrawClientTests.swift, app/Tests/FreediveCoreTests/DrawTests.swift, app/Tests/FreediveCoreTests/GuideParserTests.swift |
| MAC-27 | ScreenCaptureKit capture, crop to target, display moves, frame gate | macOS | app/Sources/FreediveClient/Capture.swift, app/Sources/FreediveClient/FrameGate.swift | Screen Recording | app/Tests/FreediveClientTests/CaptureStartTests.swift, app/Tests/FreediveClientTests/QuietStreamTests.swift, app/Tests/FreediveClientTests/FrameGateDriftTests.swift |
| MAC-28 | Secure field masking (fails closed) and own-window exclusion | macOS | app/Sources/FreediveClient/SecureFieldMask.swift, app/Sources/FreediveClient/OwnWindows.swift | No | app/Tests/FreediveClientTests/SecureFieldMaskTests.swift, app/Tests/FreediveClientTests/MaskTests.swift |
| MAC-29 | Command parser, executor (AX press, focus, insert, value; per-pid or HID events), event planning, injected-input tag | macOS | app/Sources/FreediveCore/Commands.swift, app/Sources/FreediveClient/Executor.swift, app/Sources/FreediveCore/EventPlan.swift, app/Sources/FreediveClient/EventPoster.swift | Accessibility | app/Tests/FreediveCoreTests/ParserTests.swift, app/Tests/FreediveClientTests/ClientTests.swift, app/Tests/FreediveCoreTests/MappingAndPlanTests.swift |
| MAC-30 | Accessibility tree, element table, `ax.query` search | macOS | app/Sources/FreediveClient/AX.swift, app/Sources/FreediveCore/ElementTable.swift, app/Sources/FreediveClient/LiveSupport.swift | Accessibility | app/Tests/FreediveCoreTests/ElementTableTests.swift, app/Tests/FreediveClientTests/AXSearchTests.swift |
| MAC-31 | Input tap and takeover arbiter, kill switch | macOS | app/Sources/FreediveClient/InputTap.swift, app/Sources/FreediveCore/Safety.swift | Input Monitoring if required | app/Tests/FreediveClientTests/PlanningTakeoverTests.swift, app/Tests/FreediveCoreTests/SafetyTests.swift |
| MAC-32 | Keyboard layout and key names | macOS | app/Sources/FreediveClient/KeyboardLayout.swift, app/Sources/FreediveCore/Keys.swift | No | app/Tests/FreediveClientTests/ClientTests.swift |
| MAC-33 | Open targets: apps by localized name, folders, URLs, mailto | macOS | app/Sources/FreediveCore/OpenTarget.swift, app/Sources/FreediveClient/ApplicationNames.swift | No | app/Tests/FreediveCoreTests/OpenCommandTests.swift, app/Tests/FreediveClientTests/ApplicationNamesTests.swift |
| MAC-34 | Keychain key storage; keys passed only to the brain process env | macOS | app/Sources/FreediveClient/KeychainWrite.swift, app/Sources/FreediveClient/KeychainDraft.swift | macOS Keychain | app/Tests/FreediveClientTests/KeychainDraftTests.swift, app/Tests/FreediveClientTests/KeysEndToEndTests.swift |
| MAC-35 | Brain auto-start from `.venv`, `uv` or the bundled runtime; owner token; foreign-listener refusal; restart on key or model change | macOS | app/Sources/FreediveClient/BrainProcess.swift, app/Sources/FreediveCore/BrainLaunch.swift | Python brain | app/Tests/FreediveClientTests/BrainProcessTests.swift, app/Tests/FreediveClientTests/BrainProofTests.swift, app/Tests/FreediveAppTests/ForeignBrainTests.swift |
| MAC-36 | Brain log `~/Library/Logs/Freedive/brain.log` (rotated, 0600) | macOS | app/Sources/FreediveCore/BrainLogs.swift | No | app/Tests/FreediveCoreTests/BrainLogsTests.swift |
| MAC-37 | Brain connection, protocol types, media frames, seen-command dedupe, client session orchestration | macOS | app/Sources/FreediveClient/BrainConnection.swift, app/Sources/FreediveClient/ClientSession.swift, app/Sources/FreediveCore/Protocol.swift | Brain | app/Tests/FreediveCoreTests/ProtocolTests.swift, app/Tests/FreediveCoreTests/SeenCommandsTests.swift, app/Tests/FreediveClientTests/ClientTests.swift |
| MAC-38 | Microphone capture and device choice; Apple on-device speech fallback | macOS | app/Sources/FreediveClient/Audio.swift, app/Sources/FreediveClient/OnDeviceSpeech.swift | Microphone permission | app/Tests/FreediveClientTests/DiscreteMicrophoneTests.swift, app/Tests/FreediveClientTests/OnDeviceSpeechTests.swift |
| MAC-39 | Speech model download and install state | macOS | app/Sources/FreediveCore/SpeechInstall.swift, app/Sources/FreediveApp/SpeechModel.swift | Hugging Face through the brain | app/Tests/FreediveCoreTests/SpeechInstallTests.swift |
| MAC-40 | Spoken replies (system voice or OpenAI voice) | macOS | app/Sources/FreediveClient/Speech.swift | OpenAI key for the OpenAI voice | app/Tests/FreediveClientTests/SpokenReplyTests.swift |
| MAC-41 | Sign in with ChatGPT (Codex) and agent account detection | macOS | app/Sources/FreediveCore/ChatGPTPlan.swift, app/Sources/FreediveApp/ChatGPTPlanOption.swift, app/Sources/FreediveCore/AgentAccounts.swift | ChatGPT/Codex | app/Tests/FreediveCoreTests/ChatGPTPlanTests.swift, app/Tests/FreediveCoreTests/ChatGPTSignInTests.swift, app/Tests/FreediveCoreTests/AgentAccountsTests.swift |
| MAC-42 | Model choice and first working model (`ModelPicks` from model_picks.json) | macOS | app/Sources/FreediveCore/ModelChoice.swift, app/Sources/FreediveCore/ModelPicks.swift, app/Sources/FreediveApp/AppState+FirstModel.swift | Saved keys or Ollama | app/Tests/FreediveCoreTests/ModelChoiceTests.swift, app/Tests/FreediveCoreTests/FirstWorkingModelTests.swift, app/Tests/FreediveAppTests/FirstModelAppTests.swift |
| MAC-43 | `readiness.json` in `~/Library/Application Support/Freedive/` (permissions, key saved, shortcut; no key or text) | macOS | app/Sources/FreediveCore/InputReadiness.swift | No | app/Tests/FreediveAppTests/InputReadinessAppTests.swift |
| MAC-44 | Self-test (isolated Demo dry run with its own brain; writes result.json) | macOS | app/Sources/FreediveApp/SelfTest.swift | Python brain, no key | none found |
| MAC-45 | Screenshot shots (`--shot popover`, onboarding, settings, history) | macOS | app/Sources/FreediveApp/Shots.swift | No | app/Tests/FreediveAppTests/ShotsSettingsTests.swift |
| MAC-46 | Headless `freedive-client`: `connect`, `act`, `ax`, `locate`, `read`, `hit`, `elements`, `overlay-demo`, `draw-shots`, `doctor`, `update`, `help` | macOS | app/Sources/freedive-client/main.swift, app/Sources/freedive-client/Connect.swift, app/Sources/freedive-client/Probe.swift | `connect` needs a brain | app/Tests/FreediveClientTests/HeadlessLiveTests.swift; app/scripts/e2e_background.sh |
| MAC-47 | FixtureApp test target (search, Send with confirm, Archive, password popover, menu scenarios) | macOS | app/Sources/FixtureApp/main.swift | No | app/scripts/e2e_background.sh, app/scripts/e2e_guide.sh |
| MAC-48 | End-to-end scripts: Background typing on FixtureApp, Guide mode, update | macOS | app/scripts/e2e_background.sh, app/scripts/e2e_guide.sh, app/scripts/e2e_update.sh | Python brain (fake model) | themselves |
| MAC-49 | Swift test runner using only the Command Line Tools; UI and draw screenshots; owner-only brain control helper | macOS | app/scripts/test.sh, app/scripts/ui-shots.sh, app/scripts/draw-shots.sh, app/scripts/brain_ctl.py | No | app/scripts/test.sh (itself) |

## 15. Windows client

`clients/core` is shared by the Windows and Linux binaries; those rows are listed once here with "Windows, Linux".

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| WIN-01 | Shared argument parser: `--brain` (default `ws://127.0.0.1:8765/v1/session`), `--text`, `--mode dry-run/background/guide` (drive refused), `--private`, `--seconds` (30), `--fake`, `--yes`, `-h` | Windows, Linux | clients/core/src/runner.rs | No | clients/core/src/runner.rs (unit) |
| WIN-02 | Exit codes: 0 done or connection check, 1 failure, 2 bad args, 3 another Freedive is running | Windows, Linux | clients/core/src/runner.rs | No | clients/core/src/runner.rs (unit) |
| WIN-03 | Connection check: without `--text` it sends no frame | Windows, Linux | clients/core/src/runner.rs | Brain WebSocket | clients/core/tests/brain_e2e.rs, clients/linux/tests/bare_launch.rs |
| WIN-04 | `--fake` backends (fixture frame, scripted AX tree, recording input) | Windows, Linux | clients/core/src/fakes.rs | No | clients/core/tests/session_fake.rs |
| WIN-05 | Loopback-only transport (`ws://`, path `/v1/session`, no credentials in the URL) | Windows, Linux | clients/core/src/transport.rs | Local brain | clients/core/src/transport.rs (unit) |
| WIN-06 | Consent before the first frame, saved in `~/.freedive/client-consent.json`; `--yes` | Windows, Linux | clients/core/src/consent.rs, clients/core/src/disclosure.rs | No | clients/core/src/consent.rs (unit), clients/core/src/disclosure.rs (unit) |
| WIN-07 | Owner-token proof before acting; tries up to 10 ports on | Windows, Linux | clients/core/src/owner.rs | Brain | clients/core/src/owner.rs (unit), clients/core/tests/brain_e2e.rs |
| WIN-08 | Session loop, mode gate, guide refuses acting lines, confirmations denied with no UI | Windows, Linux | clients/core/src/session.rs, clients/core/src/safety.rs | Brain | clients/core/tests/session_fake.rs, clients/core/src/safety.rs (unit) |
| WIN-09 | Esc-twice and takeover arbiter; held keys released | Windows, Linux | clients/core/src/safety.rs, clients/core/src/session.rs | No | clients/core/tests/session_fake.rs, clients/core/tests/brain_e2e.rs |
| WIN-10 | Private-mode policy: pid plus start time, fails closed, secure fields skipped | Windows, Linux | clients/core/src/privacy.rs | No | clients/core/src/privacy.rs (unit), clients/core/tests/spec.rs, tests/test_gate_rust_dialog.py |
| WIN-11 | Client line grammar and event planning; media header; protocol types | Windows, Linux | clients/core/src/lines.rs, clients/core/src/plan.rs, clients/core/src/media.rs, clients/protocol/src/lib.rs | No | clients/core/src/plan.rs (unit), clients/protocol/tests/spec.rs |
| WIN-12 | Windows.Graphics.Capture (primary display, or per-window on black in Private), WIC JPEG, 1920 px fit | Windows | clients/windows/src/win/capture.rs, clients/windows/src/frame.rs, clients/windows/src/win/jpeg.rs | No | clients/windows/src/frame.rs (unit), clients/windows/tests/e2e_windows.rs |
| WIN-13 | Window list and process identity; `--private` by executable name (terminal hosts refused) | Windows | clients/windows/src/winlist.rs, clients/windows/src/win/probe.rs, clients/windows/src/win/mod.rs | No | clients/windows/src/winlist.rs (unit) |
| WIN-14 | Per-monitor DPI v2; Private uses the target's monitor | Windows | clients/windows/src/win/mod.rs | No | clients/core/src/privacy.rs (unit), clients/core/tests/session_fake.rs |
| WIN-15 | UI Automation element tables (password fields never read) | Windows | clients/windows/src/uia.rs, clients/windows/src/win/ax.rs | No | clients/windows/src/uia.rs (unit), clients/windows/tests/e2e_windows.rs |
| WIN-16 | Background acting through UIA patterns and window messages; pointer never moves | Windows | clients/windows/src/background.rs, clients/windows/src/win/input.rs | No | clients/windows/src/background.rs (unit), clients/windows/tests/e2e_windows.rs |
| WIN-17 | Drive input through SendInput with pacing and layout keys (code present; CLI refuses drive) | Windows | clients/windows/src/keys.rs, clients/windows/src/win/input.rs | No | clients/windows/src/keys.rs (unit), clients/windows/tests/e2e_windows.rs |
| WIN-18 | Low-level keyboard and mouse hooks for Esc-twice and takeover | Windows | clients/windows/src/hooks.rs, clients/windows/src/win/monitor.rs | No | clients/windows/src/hooks.rs (unit), clients/windows/tests/e2e_windows.rs |
| WIN-19 | Bundled brain auto-start (`python.exe -I -B -m freedive.cli serve --only-named-hosted`, 60 s wait) | Windows | clients/windows/src/brain.rs | Brain may use a hosted model | clients/windows/src/brain.rs (unit), clients/windows/tests/brain_connection_hint.rs |
| WIN-20 | Platform reported to the brain (ctrl shortcuts) | Windows | clients/windows/src/lib.rs | Brain | clients/windows/tests/brain_platform.rs |
| WIN-21 | Windows fixture app for e2e | Windows | clients/windows/src/bin/fixture.rs | No | clients/windows/tests/e2e_windows.rs |
| WIN-22 | Python brain on Windows: Win32 displays, SendInput, LL hooks, microphone, loopback control port | Windows | src/freedive/capture/displays_win.py, src/freedive/act/windows.py, src/freedive/act/interrupt_win.py | No | tests/test_windows_display.py, tests/test_windows_input.py, tests/test_windows_hook.py, tests/test_windows_microphone.py, tests/test_windows_control.py, tests/test_windows_policy.py |
| WIN-23 | Client run against the real Python brain with the fake model | Windows, Linux | clients/scripts/fake_brain.py, clients/core/tests/brain_e2e.rs | Local brain | clients/core/tests/brain_e2e.rs |

## 16. Linux client

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| LNX-01 | Shared core flags (WIN-01 to WIN-11) plus `--max-width N` (default 1920, 320-7680) | Linux | clients/linux/src/lib.rs, clients/linux/src/pixels.rs | No | clients/linux/src/lib.rs (unit), clients/linux/src/pixels.rs (unit) |
| LNX-02 | Session detection: X11, Wayland or none | Linux | clients/linux/src/display.rs | X11/Wayland session | clients/linux/src/display.rs (unit) |
| LNX-03 | X11 capture: root window plus RandR; Private uses Composite pixmaps on black, gated by Damage | Linux | clients/linux/src/x11.rs, clients/linux/src/windows.rs | X11 | clients/linux/src/windows.rs (unit), clients/linux/tests/xvfb_e2e.rs |
| LNX-04 | Wayland capture: ScreenCast portal and PipeWire (SHM, DMA-BUF), `pipewire` cargo feature | Linux | clients/linux/src/portal.rs, clients/linux/src/portal_dbus.rs, clients/linux/src/pw.rs | xdg-desktop-portal, PipeWire | clients/linux/src/portal.rs (unit), clients/linux/src/pw.rs (unit) |
| LNX-05 | Target selection `--private NAME` or `pid:N` (comm, exe, WM_CLASS, AT-SPI name; ambiguity refused) | Linux | clients/linux/src/target.rs, clients/linux/src/proc.rs | AT-SPI bus | clients/linux/src/target.rs (unit), clients/linux/tests/xvfb_e2e.rs |
| LNX-06 | AT-SPI accessibility for the target only; password text never read | Linux | clients/linux/src/atspi.rs, clients/linux/src/atspi_dbus.rs, clients/linux/src/ax.rs | AT-SPI bus | clients/linux/src/atspi.rs (unit), clients/linux/tests/xvfb_e2e.rs |
| LNX-07 | Background acting through AT-SPI Action, EditableText and GrabFocus only | Linux | clients/linux/src/input.rs, clients/linux/src/ax.rs | AT-SPI bus | clients/linux/src/input.rs (unit), clients/linux/tests/xvfb_e2e.rs |
| LNX-08 | Drive input through XTest or the RemoteDesktop portal; keysym mapping (code present; CLI refuses drive) | Linux | clients/linux/src/x11.rs, clients/linux/src/keysyms.rs, clients/linux/src/portal_dbus.rs | X11 or portal | clients/linux/src/keysyms.rs (unit), clients/linux/tests/xvfb_e2e.rs |
| LNX-09 | Kill switch: XInput2 raw events; on Wayland the GlobalShortcuts portal (`FREEDIVE_APP_ID`, default `ai.freedive.app`); acting refused without a monitor | Linux | clients/linux/src/monitor.rs | X11 or GlobalShortcuts portal | clients/linux/src/monitor.rs (unit), clients/linux/tests/xvfb_e2e.rs |
| LNX-10 | Xvfb e2e harness with private D-Bus, at-spi2-core and GTK fixtures | Linux | clients/linux/scripts/e2e.sh, clients/linux/fixtures/gtk_fixture.py | Xvfb, at-spi2-core, PyGObject | clients/linux/tests/xvfb_e2e.rs |

## 17. Installers / packaging

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| PKG-01 | One-line installer: SHA256SUMS check before install, no sudo, macOS 14+ DMG to /Applications or ~/Applications, quarantine cleared after the check, Linux AppImage to `~/.local/bin/freedive`, Windows prints the MSI link; env `FREEDIVE_RELEASE_URL`, `FREEDIVE_OS`, `FREEDIVE_ARCH`, `FREEDIVE_INSTALL_DIR`, `FREEDIVE_NO_OPEN`; refuses an unrendered `{{` repo | macOS, Linux, Windows (link only) | docs/install.sh | GitHub Releases | tests/test_install_script.py |
| PKG-02 | Source install (`make app`): `.venv` brain (with `local-stt` on Python 3.12/3.13), `brain.json`, Swift 6 check, app bundle; flags `--debug`, `--brain`, `--open` | macOS 14+ | scripts/install.sh | PyPI | tests/test_bundle_signing.py |
| PKG-03 | App bundler and signing: ad-hoc, stable self-signed identity, Developer ID; FixtureApp bundle | macOS | app/scripts/bundle.sh, app/scripts/local-identity.sh, app/Resources/Freedive-Info.plist, app/Resources/Freedive.entitlements | Developer ID optional | tests/test_bundle_signing.py |
| PKG-04 | DMG build: pinned runtime and hash-locked brain, signing, leak check, optional notarization; `dist/Freedive.dmg` and SHA256SUMS | macOS arm64 | scripts/build_dmg.sh, scripts/dmg_brain.py, scripts/brain-lock.txt | Apple credentials optional | tests/test_bundle_signing.py |
| PKG-05 | DMG check: mounts the image and runs the app's self-test (Demo dry run) | macOS | scripts/check_dmg.sh | No | none found (run in release.yml) |
| PKG-06 | Windows MSI: WiX 5, pinned embeddable Python 3.13, hash-locked deps, Start menu entry, PATH `bin\`, ARP links | Windows | clients/windows/packaging/build-msi.ps1, clients/windows/packaging/Freedive.wxs, scripts/brain-lock-windows.txt | python.org, PyPI, NuGet downloads | tests/test_windows_msi_python.py, tests/test_windows_msi_installer.py, tests/test_msi_wix.py, tests/test_msi_paths.py, tests/test_msi_rustflags.py |
| PKG-07 | MSI table check and install/uninstall check | Windows | scripts/ci/check_msi.py, clients/windows/packaging/check-msi.ps1 | Admin Windows (CI) | tests/test_check_msi.py |
| PKG-08 | Windows `.cmd` launchers (Start menu task loop, brain launcher, `bin` shim) | Windows | clients/windows/packaging/freedive.cmd, clients/windows/packaging/freedive-brain.cmd, clients/windows/packaging/bin/freedive-brain.cmd | Local brain | tests/test_windows_msi_installer.py, tests/test_check_msi.py |
| PKG-09 | Linux AppImage build (pinned CPython and appimagetool, `--no-pipewire`, path-leak checks) | Linux x86_64 | clients/linux/packaging/build-appimage.sh | GitHub downloads (pinned) | tests/test_linux_appimage_pipewire.py |
| PKG-10 | AppRun launcher: `brain` / `client` subcommands, libpipewire hint, owner token, signal cleanup; `.desktop` file and icon | Linux | clients/linux/packaging/AppRun, clients/linux/packaging/freedive.desktop, clients/linux/packaging/freedive.svg | Local brain | tests/test_linux_appimage_pipewire.py, tests/test_linux_appimage_signals.py |
| PKG-11 | Homebrew cask template (filled at release; not published) | macOS | packaging/homebrew/freedive.rb, scripts/ci/fill_cask.py | GitHub Releases | tests/test_ci_gate.py |
| PKG-12 | Release workflow: tag = version, DMG, AppImage, MSI, SBOM, SHA256SUMS, provenance attestation, draft release with notes | CI | .github/workflows/release.yml, scripts/ci/release_files.py, docs/release-notes/v0.3.0.md | GitHub token; Apple secrets optional | tests/test_release_files.py, tests/test_version.py |
| PKG-13 | CI workflow (lint, schema, Python on 3 OSes, Rust, Linux e2e, Swift, install, gitleaks, audit, workflow policy, MSI); CodeQL; Scorecard | CI | .github/workflows/ci.yml, .github/workflows/codeql.yml, .github/workflows/scorecard.yml, scripts/ci/gate.py, scripts/ci/tools.sh | No secrets | tests/test_ci_gate.py, scripts/ci/test_tools.sh |
| PKG-14 | Makefile targets: app, app-debug, app-stable, app-adhoc, forget-signing, brain-only, brain, doctor, demo, dmg, dmg-check, test*, check-windows/linux, e2e-linux, appimage-linux, ci*, fmt, bench-speed, bench-report, clean | macOS (some Linux, Windows) | Makefile | Varies | tests/test_bundle_signing.py, scripts/ci/test_tools.sh |
| PKG-15 | Dependency pins and Python extras (`dev`, `voice`, `local-stt`); `.env.example` | All | pyproject.toml, .env.example | No | tests/test_ci_gate.py |

## 18. Website

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| WEB-01 | Home page: meta/OG card, JSON-LD SoftwareApplication, "What's new", direct download links (DMG, MSI, AppImage), curl install line, links to llms.txt and the sitemap; no JavaScript | Web | docs/index.html, docs/style.css | GitHub Pages and Releases | tests/test_site_facts.py |
| WEB-02 | 404 page | Web | docs/404.html | No | none found |
| WEB-03 | Comparison and alternatives pages (factual tables and FAQ JSON-LD) | Web | docs/best-openai-skydive-alternatives/index.html, docs/freedive-vs-openai-skydive/index.html, docs/freedive-vs-opensky/index.html | No | tests/test_site_facts.py |
| WEB-04 | Platform pages (Windows, Linux, France/EU) | Web | docs/openai-skydive-alternative-windows/index.html, docs/openai-skydive-alternative-linux/index.html, docs/openai-skydive-alternative-france-eu/index.html | No | tests/test_site_facts.py |
| WEB-05 | "What leaves your computer" page | Web | docs/what-leaves-your-computer/index.html | No | tests/test_site_facts.py |
| WEB-06 | llms.txt, robots.txt, sitemap.xml (5 URLs) | Web | docs/llms.txt, docs/robots.txt, docs/sitemap.xml | No | tests/test_site_facts.py (llms.txt only) |
| WEB-07 | Assets: favicon.svg, og.png, logos, hero GIF; IndexNow-style key file | Web | docs/favicon.svg, docs/og.png, docs/assets/, docs/dee8404ce0aee35aaf893b67ccdd3dc5.txt | No | none found |
| WEB-08 | Installer served from the site | Web | docs/install.sh | GitHub Releases | tests/test_install_script.py |
| WEB-09 | Release notes (release body) | Web, CI | docs/release-notes/v0.2.0.md, docs/release-notes/v0.3.0.md | No | none found |

## 19. Benchmarks

| ID | Feature | Platforms | Entry point (file) | Needs credentials/external service? | Covered by tests (file) |
|---|---|---|---|---|---|
| BEN-01 | Offline speed bench from end of speech to endpoint, feedback, first action and answer (fake models with seeded latencies, simulated FixtureApp) | All | scripts/bench_speed.py | No | tests/test_bench_speed.py |
| BEN-02 | Renders BENCHMARKS.md and `model_picks.json` from raw runs; `--check` fails if stale | All | scripts/bench_report.py | No | tests/test_bench_report.py |
| BEN-03 | Committed raw runs (speed, endpoint, planner models partial) | Data | benchmarks/speed-baseline.json, benchmarks/endpoint-baseline.json, benchmarks/models/partial.json | No | tests/test_bench_report.py |
| BEN-04 | `freedive bench live` and `bench capture` (see CLI-10, CLI-11) | macOS, Windows | src/freedive/bench_live.py, src/freedive/cli.py | Provider keys | tests/test_bench_live.py |
| BEN-05 | Everyday-requests bench: 10 cases, stub model, simulated Mac, real brain | All | tests/bench/everyday_requests/test_everyday_requests.py | No | tests/bench/everyday_requests/test_everyday_requests.py |
| BEN-06 | Pointer bench: AX lookup vs the Dexter lane | macOS | app/scripts/bench_pointer.py | Dexter server | none found |
| BEN-07 | BENCHMARKS.md: planner models, offline speed, push to talk, Codex planner, busy-screen frames, end of speech | Docs | BENCHMARKS.md | No | tests/test_bench_report.py |

## Unverified / open questions

1. **Routines have no shipped sender.** The brain accepts `routines.set` when a client advertises the `routines` capability (src/freedive/server/routines.py, SAF-13). The Mac client's capability list (`["ax.query", "ax.elements", "live", "voice.out"]` plus `draw`/`draw.visible`) does not include it, and the Rust clients do not send it. Parity only needs the brain-side behaviour, but confirm whether any client should use it.
2. **`deepgram` has a key but no backend.** `freedive doctor` lists a `deepgram` key (`DEEPGRAM_API_KEY` in `DEFAULT_KEY_ENVS`), but `make_stt` has no Deepgram backend. `dashscope` (Qwen Live) has a key entry and is not listed by doctor.
3. **Drive mode is unreachable in the Windows and Linux clients.** The input code exists (WIN-17, LNX-08), but `parse_args` always refuses `--mode drive`.
4. **Wayland has never run on a real system.** Portal and PipeWire capture (LNX-04) has unit tests only. The source and clients/README.md say it was never run on a real system.
5. **Dead branch for remote brains.** clients/README.md describes consent naming a remote brain, but `transport.rs` refuses non-loopback brains before consent, so that branch cannot run.
6. **Unchecked claims in the Mac app.** These come from the subsystem survey and were not independently re-read: popover Live toggle, onboarding practice stage, Settings pane section lists. Check them against macos-app-features.md.
7. **No direct tests.** `bench capture` (CLI-10), doctor display listing (DOC-03), self-test (MAC-44), DMG check (PKG-05), 404, assets and release notes have no test file.
8. **Resolved 2026-12-19: site domain and repository.** Every former upstream-domain URL now points at `https://rohitmaxxx.github.io/freedive/`; the installer, updater feed and MSI ARP links name `rohitmaxxx/freedive` ([ADR 0002](../decisions/0002-rebrand-by-deterministic-rename.md), [ADR 0004](../decisions/0004-publishing-and-update-channel.md)).
9. **Missing files referenced in the tree.** `tests/test_site_facts.py` and `tests/test_install_script.py` look for a templated site source `scripts/public/site/`, which is not in the tree. `docs/bench-everyday.md` and `app/scripts/bench_pointer.sh` are referenced but missing.
