# 012: Brain server, WebSocket protocol and owner-token handshake

| Field | Value |
|---|---|
| Status | Completed |
| Platforms | All (brain on macOS, Windows, Linux); Mac app launcher macOS |
| Inventory IDs | BRN-14, BRN-15, BRN-16, BRN-17, BRN-18, BRN-24, CLI-01, CLI-12, CLI-17, CLI-18, SAF-11, SAF-12, MAC-35, MAC-36, MAC-37 |
| Related specs | 004-planner-line-protocol-and-command-vocabulary, 006-safety-gate-and-confirmations, 013-mcp-server, 020-privacy-disclosure-and-redaction, 021-windows-client, 022-linux-client |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The Python brain (`freedive serve`) is the local hub every client talks to. It listens on `ws://127.0.0.1:8765/v1/session`, runs one session per client connection, speaks wire protocol v1 (`protocol/freedive-protocol.v1.json`), and dispatches planner lines to the client as `computer.commands`. A launcher (the Mac app, the Windows client, the Linux `AppRun`) starts the brain with a per-launch owner token and proves ownership with an HMAC; only the owner can loosen session settings. This spec also covers the `freedive` CLI entry point, configuration loading, terminal column widths, the egress allowlist, and the Mac app's brain launch, log and connection layers.

## 2. Business requirements

- BR-1: Every client (macOS, Windows, Linux, headless) uses one documented, versioned protocol, so the brain stays OS-neutral.
- BR-2: Only the app that started a brain may turn confirmations off, grant Drive, or pick any Live provider; other local processes and web pages must not.
- BR-3: The user's own configuration decides where screen and voice data go; a cloned repository or an MCP caller cannot reroute it.
- BR-4: The Mac app starts, restarts and stops its brain without the user touching a terminal, and passes keys only to that brain.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | `freedive` console script and `python -m freedive` share one parser; `--version` prints `freedive <version>`; flags cannot be abbreviated (`allow_abbrev=False`). | `src/freedive/cli.py` (`_ExactArgs`), `src/freedive/__main__.py` | CLI-01 |
| FR-2 | Config is loaded in order: built-in defaults, `~/.config/freedive/config.toml`, then `./freedive.toml` with keys in `CWD_CONFIG_UNTRUSTED` dropped (and named in a warning), then `FREEDIVE_<FIELD>` env, then flags. Non-regular files (directory, FIFO, device) are refused. A `ConfigError` prints `error: ...` and exits 2. | `src/freedive/config.py` (`load_config`, `CWD_CONFIG_UNTRUSTED`) | CLI-17 |
| FR-3 | Terminal output is measured in display columns (CJK and emoji count as 2), so tables and wrapped lines align. | `src/freedive/console.py` | CLI-18 |
| FR-4 | `serve` binds `--host` (default `127.0.0.1`) and `--port` (default 8765) and accepts `--provider`, `--decider`, `--stt`, `--config`, `--app-provider`, `--stt-language`, `--runs-dir`, `--pointer`, `--only-named-hosted`. A port out of range, a busy port, an unresolvable host or an invalid pointer lane exits 2 with a plain message. | `src/freedive/cli.py` (`cmd_serve`) | CLI-12 |
| FR-5 | Only path `/v1/session` is served (others close 1008); only handshakes without an `Origin` header are accepted; messages are at most 8 MiB; the first text frame must be `session.create` within 10 s or the socket closes 1008. | `src/freedive/server/__init__.py` (`Hub.websocket`, `serve`) | BRN-14 |
| FR-6 | One session per connection; one acting turn at a time per session (a busy session answers `error bad_event` "Invalid event or busy session"); `session.created` carries `session`, `brain` (`"freedive/0.2"`), `provider`, `decider`, `stt`, `routines`, `voice_local` (the hosted recipients). | `src/freedive/server/session.py` | BRN-14 |
| FR-7 | The dispatch bridge sends each planner line as one `computer.commands` message, waits up to 30 s for `computer.command.results`, emits `computer.safety.started`/`finished`, `confirm.request` (60 s countdown) and `clock.report`. A result without a `cmd_id` is skipped, not the batch. | `src/freedive/server/dispatch.py` (`WireSink`, `WireGate`, `SessionBrain`) | BRN-15 |
| FR-8 | Protocol v1: envelope `{type,id,session,ts,data}` with `additionalProperties: false`; 13-byte binary header `>BdI` (kind, ts, seq) for `screen_frame` (1), `audio_in` (2), `voice_out` (3); 34 event types; capabilities `ax.query`, `ax.elements`, `live`, `voice.out`, `draw`, `draw.visible`, `routines`. Brain, Swift and Rust types match the schema. | `protocol/freedive-protocol.v1.json`, `protocol/README.md`, `app/Sources/FreediveCore/Protocol.swift`, `clients/protocol/src/lib.rs` | BRN-16 |
| FR-9 | A local control channel serves `freedive mcp`: a unix socket `~/.freedive/control-<port>.sock` in a 0700 folder (POSIX), or a loopback TCP port plus `secrets.token_hex(32)` token in `~/.freedive/control-<port>.json` (Windows). One JSON line in, one out, 5 s timeout. | `src/freedive/server/__init__.py` (`socket_path`, `Hub.control`, `_start_windows_control`) | BRN-17 |
| FR-10 | Owner token: the launcher passes a fresh 32-byte token only as `FREEDIVE_OWNER_TOKEN`; the brain pops it once (min 32 chars). The client sends `owner_nonce` (32-128 alphanumeric) and `owner_proof = hex(HMAC-SHA256(token, "freedive owner app\n" + nonce))`; the brain compares in constant time, accepts each nonce once, drops a legacy `owner_token`, and answers with `HMAC-SHA256(token, "freedive owner brain\n" + nonce)`. A token-bound brain closes other sessions with 1008 "this brain serves only the app that started it". `FREEDIVE_EXIT_WITH_APP=1` exits the brain when the app's stdin closes. | `src/freedive/server/__init__.py` (`take_owner_token`, `owner_proof`) | BRN-18 |
| FR-11 | Owner-only settings: `confirmations:false` honoured only from the owner; `drive_consent:true` from others only with config `drive_allowed = true`; a non-owner Live provider must pass `egress.check`. Any client may make a session stricter. | `src/freedive/server/session.py` | BRN-18 |
| FR-12 | `memory.set` (max 2,000 chars) reaches the planner only, for this session, never logged; `answer.insert` (1-2,000 chars) types the cleaned text as one gated `type` line, refused off the shared app in Private mode; failure sends `error insert`. | `src/freedive/server/session.py` | BRN-24 |
| FR-13 | Egress allowlist: a provider or decider named by an MCP caller or client must be the user's configured one, listed in `allowed_providers`/`allowed_deciders`, or a loopback server; `./freedive.toml` cannot widen it. | `src/freedive/safety/egress.py` (`check`) | SAF-11 |
| FR-14 | A local planner keeps the safety check and speech-to-text local unless a hosted one is named (flag, `FREEDIVE_DECIDER`/`FREEDIVE_STT`, user config); `--only-named-hosted` applies the same rule to every unnamed hosted job. | `src/freedive/safety/egress.py` (`keep_local`, `keep_unnamed_local`) | SAF-12 |
| FR-15 | The Mac app auto-starts the brain only for a loopback URL, from the bundled runtime, a recorded or adjacent `.venv`, or `uv`, with `-I -B -u` for the bundled Python; it strips inherited `*_API_KEY` and token env, passes only the selected provider's, the Live model's and `OPENAI_API_KEY` keys, refuses a listener it did not start, moves to the next free port when another program holds 8765, and restarts on a key, model or voice change (`BrainLaunch.fingerprint`). | `app/Sources/FreediveClient/BrainProcess.swift`, `app/Sources/FreediveCore/BrainLaunch.swift` | MAC-35 |
| FR-16 | The brain's output goes to `~/Library/Logs/Freedive/brain.log`, rotated to `.1`-`.3`, mode 0600; an empty log is not rotated. | `app/Sources/FreediveCore/BrainLogs.swift` | MAC-36 |
| FR-17 | The Mac client connection: protocol types, big-endian media frames, seen-command dedupe (a command delivered again runs once; bounded memory; new session restarts numbering), and session orchestration (`ClientSession`) that sends nothing before the owner proof verifies and closes a brain that does not answer `session.create` in 10 s. | `app/Sources/FreediveClient/BrainConnection.swift`, `app/Sources/FreediveClient/ClientSession.swift`, `app/Sources/FreediveCore/Protocol.swift` | MAC-37 |

## 4. Non-functional requirements

| Item | Requirement |
|---|---|
| Limits | 8 MiB per WebSocket message; JPEG frames over 16 MP refused; push-to-talk buffer max 120 s; `ax.result` wait 2 s; command result wait 30 s; confirm countdown 60 s. |
| Timeouts | `session.create` within 10 s; control channel read 5 s. |
| Versioning | Path `/v1/session` and schema `x-version: 1`. Adding an optional field keeps v1; removing/renaming needs v2 at a new path. |
| Robustness | Malformed media does not end a session; port probes do not log handshake tracebacks; disconnect cleanup releases resources without sending. |
| Tests | Offline only: fake providers, synthetic frames, loopback sockets. |

## 5. User journeys

1. Mac app launch: app makes a token, starts the brain on loopback, connects, sends `session.create` with nonce and proof, checks the brain's proof, then streams frames.
2. Developer: `freedive serve --provider fake:demo`; a headless client connects as a non-owner and can only make settings stricter.
3. Port taken by another program: the app starts its brain on the next free port and shows `movedNote`; a foreign brain on the port gets no session (`foreignListenerNote`).
4. A web page tries `new WebSocket("ws://127.0.0.1:8765/v1/session")`: refused (Origin header present).

## 6. UI requirements

Mac app strings (from `BrainLaunch`/`ClientSession`):
- "The brain did not answer in time, so nothing was sent to it." (no `session.created` in 10 s)
- "Another program is answering on the brain's port…" (failed owner proof)
- `BrainLaunch.notInstalledMessage`: "Freedive could not find its brain. In the Freedive folder, run: make app"
- `foreignListenerNote`, `movedNote`, `externalBrainNote` in the popover brain line and Settings > Models.

## 7. API requirements

- CLI: `freedive --version`, `freedive serve [...]` (FR-4). `serve` stdout: `brain python: …`, `note: …`, `brain listening on ws://HOST:PORT/v1/session (provider=… decider=…)`.
- Wire events (client to brain): `session.create`, `input.text.append`, `input.audio.end`, `computer.command.results`, `computer.input.nack`, `task.activate`, `task.dismiss`, `task.finish`, `confirm.reply`, `client.state`, `media.frame.meta`, `live.start`, `live.stop`, `ax.result`, `ax.elements`, `memory.set`, `routines.set`, `answer.insert`, `draw.event`.
- Wire events (brain to client): `session.created`, `computer.label.updated`, `computer.safety.started`, `computer.safety.finished` (`allow`/`confirm`/`block`), `confirm.request`, `computer.commands`, `clock.report`, `say`, `ink.draw`, `task.updated`, `error`, `live.state`, `live.transcript`, `live.activity`, `ax.query`.
- Error codes: `bad_event`, `missing_key`, `dry_run_only`, `audio`, `audio_busy`, `audio_empty`, `timeout`, `task`, `error`, `max_turns`, `stuck`, `stopped`, `unverified`, `instant`, `insert`, `agent_acting`, `acting_lock`. Close code 1008.
- Env: `FREEDIVE_<FIELD>`, `FREEDIVE_OWNER_TOKEN`, `FREEDIVE_EXIT_WITH_APP`, `FREEDIVE_APP_KEYS` (key names only), `FREEDIVE_DECIDER`, `FREEDIVE_STT`.

## 8. Data requirements

| Data | Location | Protection |
|---|---|---|
| User config | `~/.config/freedive/config.toml` | User file; key values never stored, only env var names (`[keys]`, `key_envs`) |
| Working-dir config | `./freedive.toml` | `CWD_CONFIG_UNTRUSTED` keys dropped (e.g. `provider`, `decider`, `stt`, `base_urls`, `keys`, `confirmations`, `drive_allowed`, `allowed_providers`, `data_dir`, `runs_dir`) |
| Control socket / token file | `~/.freedive/control-<port>.sock` / `control-<port>.json` | Folder 0700 (tightened if only readable by others, refused if writable); token file removed on exit |
| Brain log | `~/Library/Logs/Freedive/brain.log` + `.1`-`.3` | 0600 |
| Brain location (source install) | `~/Library/Application Support/Freedive/brain.json` | Written by `scripts/install.sh` |
| Session memory | In memory, per session | Never logged |

## 9. Security requirements

- SEC-1: Loopback bind by default; `origins=[None]` keeps browsers out.
- SEC-2: The raw owner token never crosses the socket; role labels stop proof replay in the other direction; nonces are single use.
- SEC-3: The brain pops `FREEDIVE_OWNER_TOKEN` before starting any child process.
- SEC-4: Non-owner clients cannot turn confirmations off, get Drive without `drive_allowed`, or route Live to an unconfigured provider.
- SEC-5: Error messages pass through `redact()` before they are sent.
- SEC-6: The app hands keys only through the child environment, never in arguments, files or the WebSocket.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | An abbreviated flag (`--yes` for `--yes-live`) is a parse error; whole flags parse. | FR-1 |
| AC-2 | `python -m freedive` prints usage and passes the exit code through; the package reports the release version. | FR-1 |
| AC-3 | Invalid env values or a malformed config exit 2 with a clean message; directory, FIFO and device config paths are refused. | FR-2 |
| AC-4 | A cloned repo's `./freedive.toml` cannot set the egress allowlist or name a hosted job. | FR-2, FR-13, FR-14 |
| AC-5 | Display width counts columns, not characters; a wide command is cut to the column. | FR-3 |
| AC-6 | `serve` refuses an out-of-range port, an unresolvable host and a busy port with a plain message. | FR-4 |
| AC-7 | The brain rejects browser origins and a bad first frame; malformed displays in `session.create` are rejected. | FR-5 |
| AC-8 | A session that hits its time limit reports a stopped task with a timeout reason; a disconnected session cleans up without sending. | FR-6 |
| AC-9 | `session.created` reports the speech-to-text recipient. | FR-6 |
| AC-10 | Streaming lines reach the client as commands; confirmation approval and task events flow; a result without `cmd_id` is skipped, not the batch. | FR-7 |
| AC-11 | The schema is valid, every example validates, the envelope enum covers every event once, and the brain sends/receives exactly the schema's events. | FR-8 |
| AC-12 | Swift and Rust protocol types decode every schema example and encode only spec keys; unknown fields are refused. | FR-8, FR-17 |
| AC-13 | The Windows control port requires the run token and removes its endpoint; cancelling the brain cancels a control request in flight. | FR-9 |
| AC-14 | A token-bound brain gives another local client no session; the brain proves the token only to the app; the token leaves the environment and session data. | FR-10 |
| AC-15 | The brain exits when the app closes its stdin (`FREEDIVE_EXIT_WITH_APP`). | FR-10 |
| AC-16 | A non-owner cannot turn confirmations off, allow Drive, or pick a cloud Live provider; `drive_allowed` in the brain's config lets it ask for Drive; any client may make a session stricter. | FR-11 |
| AC-17 | Memory reaches the planner only and stays out of run logs; `answer.insert` goes through the gate, is blocked for dangerous text, waits when the gate asks, and strips control characters. | FR-12 |
| AC-18 | An unconfigured cloud backend is refused; configured, local and allowlisted ones pass; an MCP caller cannot route a task to an unconfigured cloud. | FR-13 |
| AC-19 | A local planner keeps the decider and voice local; `--only-named-hosted` keeps unnamed jobs local and keeps what the user named. | FR-14 |
| AC-20 | The app only auto-starts local URLs; the owner token is fresh and only in the child environment; inherited keys are stripped and only the selected provider's key is passed. | FR-15 |
| AC-21 | The app's preferred brain order is bundled, recorded `.venv`, adjacent `.venv`, then `uv`, with a plain message otherwise; a key change changes the fingerprint. | FR-15 |
| AC-22 | The app opens no session to a listener it did not start, refuses a proof from another nonce, and sends a proof, never the token, in `session.create`. | FR-15, FR-17 |
| AC-23 | Brain logs rotate keeping the last three, stay private, and an empty log is not moved aside. | FR-16 |
| AC-24 | A command delivered twice runs once; seen-command memory is bounded; envelopes and big-endian media frames round-trip. | FR-17 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_cli_exact_flags.py | `test_a_flag_prefix_is_an_error`, `test_whole_flags_still_parse` | Python |
| AC-2 | tests/test_python_dash_m.py; tests/test_version.py | `test_python_dash_m_prints_usage`, `test_python_dash_m_passes_the_exit_code_through`; `test_the_package_reports_it` | Python |
| AC-3 | tests/test_config_errors.py; tests/test_config_path.py; tests/test_config_validation.py; tests/test_config_key_map_types.py | `test_cli_exits_2_on_invalid_numeric_env`, `test_cli_reports_invalid_env_var_cleanly`; `test_a_directory_is_refused`, `test_a_fifo_is_refused_instead_of_blocking`, `test_a_character_device_is_refused_instead_of_being_read`; `test_quoted_number_is_rejected_at_load_time`; `test_invalid_provider_maps_fail_at_config_load` | Python |
| AC-4 | tests/test_egress_allowlist.py; tests/test_local_planner_keeps_jobs_local_1220.py | `test_a_cloned_repos_config_cannot_widen_the_allowlist`; `test_a_cloned_repo_config_cannot_name_a_hosted_job` | Python |
| AC-5 | tests/test_timing_table.py | `test_display_width_counts_columns_not_characters`, `test_a_long_wide_command_is_cut_to_the_column_not_the_character_count` | Python |
| AC-6 | tests/test_serve_args.py; tests/test_firstrun.py | `test_a_port_outside_the_range_is_refused`, `test_a_host_that_cannot_be_resolved_is_refused`; `test_serve_explains_a_busy_port_on_any_platform` | Python |
| AC-7 | tests/test_server.py | `test_brain_rejects_browser_origins_and_bad_handshakes`, `test_session_create_rejects_malformed_displays`, `test_malformed_media_does_not_end_session` | Python |
| AC-8 | tests/test_session_timeout.py; tests/test_disconnect_cleanup.py | `test_session_timeout_reports_a_stopped_task_with_a_timeout_reason`; `test_closing_a_disconnected_session_releases_resources_without_sending` | Python |
| AC-9 | tests/test_hosted_services_disclosed_1250.py | `test_session_created_reports_speech_to_text` | Python |
| AC-10 | tests/test_server.py; tests/test_clock_report_without_cmd_id_1226.py | `test_streaming_and_audio`, `test_confirmation_approval_and_task_events`; `test_a_result_without_a_command_id_is_skipped_not_the_batch` | Python |
| AC-11 | tests/test_protocol_spec.py | `test_schema_is_valid_and_examples_validate`, `test_envelope_enum_and_dispatch_cover_every_event_once`, `test_brain_receives_exactly_the_client_events`, `test_brain_emits_exactly_the_brain_events_with_known_fields`, `test_media_header_and_modes_match_the_brain` | Python |
| AC-12 | app/Tests/FreediveCoreTests/ProtocolSpecTests.swift; clients/protocol/tests/spec.rs; clients/core/tests/spec.rs | `everySpecExampleDecodesIntoItsSwiftType`, `clientPayloadsEncodeOnlySpecKeys`; `unknown_fields_and_wrong_directions_are_refused`, `every_client_example_decodes_for_each_of_its_events`; `every_brain_example_parses`, `same_events_media_header_and_modes` | Swift, Rust |
| AC-13 | tests/test_windows_control.py; tests/test_shutdown_control.py; tests/test_owner_token.py | `test_control_port_needs_the_run_token_and_removes_its_endpoint`; `test_cancelling_the_brain_cancels_a_control_request_in_flight`; `test_mcp_control_still_reaches_the_apps_session` | Python |
| AC-14 | tests/test_owner_token.py | `test_the_apps_brain_gives_another_local_client_no_session`, `test_the_brain_proves_the_owner_token_only_to_the_app`, `test_the_owner_token_leaves_the_environment_and_the_session_data`, `test_without_an_owner_token_no_client_is_the_owner` | Python |
| AC-15 | tests/test_firstrun.py | `test_brain_exits_when_the_app_closes_its_stdin` | Python |
| AC-16 | tests/test_owner_token.py | `test_another_client_cannot_turn_confirmations_off_or_allow_drive`, `test_another_client_asking_for_drive_at_session_create_is_refused`, `test_another_client_cannot_pick_a_cloud_live_provider`, `test_drive_allowed_in_the_brains_config_lets_other_clients_ask_for_drive`, `test_any_client_may_make_a_session_stricter` | Python |
| AC-17 | tests/test_companion.py | `test_memory_reaches_the_planner_only`, `test_memory_stays_out_of_run_logs`, `test_insert_types_through_the_gate_in_dry_run`, `test_insert_dangerous_text_is_blocked_by_the_gate`, `test_insert_waits_for_the_user_when_the_gate_asks`, `test_insert_strips_control_and_format_characters`, `test_private_mode_insert_types_only_into_the_shared_app` | Python |
| AC-18 | tests/test_egress_allowlist.py | `test_a_cloud_backend_the_user_did_not_configure_is_refused`, `test_configured_and_local_choices_are_allowed`, `test_the_users_allowlist_widens_the_choice`, `test_an_mcp_caller_cannot_route_a_task_to_an_unconfigured_cloud` | Python |
| AC-19 | tests/test_local_planner_keeps_jobs_local_1220.py; tests/test_hosted_services_disclosed_1250.py | `test_a_local_planner_keeps_the_safety_check_and_voice_local`; `test_only_named_hosted_keeps_unnamed_jobs_on_this_computer`, `test_only_named_hosted_keeps_what_the_user_named` | Python |
| AC-20 | app/Tests/FreediveCoreTests/BrainLaunchTests.swift | `onlyLocalURLsAreStarted`, `ownerTokenIsFreshAndOnlyInTheChildEnvironment`, `childEnvironmentCarriesKeychainKeysAndStripsInheritedOnes`, `brainGetsTheSelectedProvidersKeyNotEveryKey` | Swift |
| AC-21 | app/Tests/FreediveCoreTests/BrainLaunchTests.swift | `prefersTheBrainBundledInTheApp`, `prefersRecordedVenvThenVenvNextToTheApp`, `fallsBackToUvThenExplains`, `keyFingerprintChangesWithTheKey` | Swift |
| AC-22 | app/Tests/FreediveAppTests/ForeignBrainTests.swift; app/Tests/FreediveClientTests/BrainProofTests.swift | `aListenerTheAppDidNotStartGetsNoSession`, `noSessionWithoutTheOwnBrainsToken`; `aProofFromAnotherNonceIsRefused`, `sessionCreateCarriesAProofNeverTheToken`, `aBrainWithoutTheProofGetsNothing`, `aListenerThatNeverAnswersIsClosed` | Swift |
| AC-23 | app/Tests/FreediveCoreTests/BrainLogsTests.swift | `onlyTheLastThreeAreKeptAndAllStayPrivate`, `anEmptyLogIsNotMovedAside` | Swift |
| AC-24 | app/Tests/FreediveCoreTests/SeenCommandsTests.swift; app/Tests/FreediveCoreTests/ProtocolTests.swift | `aCommandDeliveredAgainIsNotTakenTwice`, `memoryIsBoundedOldestFirst`, `aNewSessionNumbersFromOneAgain`; `envelopeRoundTrip`, `mediaFrameRoundTripBigEndian` | Swift |

Additional coverage (not required for any AC): `app/Tests/FreediveClientTests/BrainProcessTests.swift` (`ownerTokenGoesOnlyToTheBrainWeStarted`, `changedKeyRestartsOurBrain`, `aProgramOnThePortMovesOurBrainToTheNextPort`, `brainExitsWhenTheAppGoesAway`) runs only when the repo `.venv` exists (`.enabled(if: hasVenv)`). `tests/test_windows_control.py::test_windows_serve_and_bridge_end_to_end` runs on Windows only.

## 12. Implementation status

- Status: Completed. Shipped. Every AC above is mapped to an automated test; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: BRN-14, BRN-15, BRN-16, BRN-17, BRN-18, BRN-24, CLI-01, CLI-12, CLI-17, CLI-18, SAF-11, SAF-12, MAC-35, MAC-36, MAC-37.
- Date: 2026-12-19.
- Known gaps (not ACs, from docs/api/protocol.md and docs/security/threat-model.md):
  - `session.created.brain` is `"freedive/0.2"` while the package is 0.3.0.
  - The brain reads `pointer` from `input.audio.end`/`input.text.append`, which the schema does not declare.
  - `serve --host 0.0.0.0` is accepted without a warning; a hand-started brain has no owner token. See 030-remote-brain-consent-path.
  - No shipped client advertises `routines`.
