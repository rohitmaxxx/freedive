# 019: Diagnostics (doctor, readiness.json, self-test, replay and clocks)

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (`doctor`, `replay`); macOS (`readiness.json`, self-test); permission rows macOS and Windows |
| Inventory IDs | DOC-01, DOC-02, DOC-03, DOC-04, DOC-05, DOC-06, DOC-07, DOC-08, DOC-09, DOC-10, CLI-07, CLI-09, MAC-43, MAC-44, PRI-02 |
| Related specs | 011-chatgpt-codex-sign-in (DOC-11), 010-providers-and-model-selection, 001-voice-push-to-talk-and-speech-to-text, 023-installers-and-packaging, 020-privacy-disclosure-and-redaction |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

`freedive doctor` tells a user (or an AI install agent) what is missing and how to fix it: permissions, displays, provider keys (names only), local model servers, the data folder, the selected model, the pointer lane, voice, the ChatGPT plan and signed-in agent CLIs, with an optional `--ping`. It reads the Mac app's own permission state from `readiness.json`, which the app writes. `Freedive --self-test DIR` proves an installed app works with an isolated Demo dry run. `freedive replay` prints a recorded run with its six-clock timing table.

## 2. Business requirements

- BR-1: A user can get from install to a working setup by reading one report with numbered, plain-words fixes.
- BR-2: The report never prints secrets and never spends money unless asked (`--ping`).
- BR-3: A release build can be checked on a clean Mac without a key, permission or user data.
- BR-4: Latency can be explained per action after the fact.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | `doctor` accepts the shared flags plus `--ping`, `--ping-spec SPEC` (repeatable), `--stt SPEC`, `--stt-language CODE`; it always exits 0; an explicit config error is reported before permission checks. | `src/freedive/cli.py` (`cmd_doctor`) | CLI-07 |
| FR-2 | Terminal permission rows: Screen Recording, Accessibility and Input Monitoring on macOS (`_perm_checks_macos`); "Screen capture", "Input injection" and "Microphone" on Windows (`_perm_checks_windows`), the microphone checked by format query without recording, with a timeout. | `src/freedive/cli.py` (`_perm_checks`) | DOC-01 |
| FR-3 | Freedive.app's own permissions come from `~/Library/Application Support/Freedive/readiness.json`: missing grants name Freedive, not the terminal; an installed app without a check says to open it once; unreadable or foreign files are ignored; the check's age is shown in words. | `src/freedive/app_status.py` | DOC-02 |
| FR-4 | Displays and the cursor position are listed. | `src/freedive/cli.py` (`cmd_doctor`) | DOC-03 |
| FR-5 | Provider keys are reported by name only (openai, anthropic, gemini, openrouter, deepseek, vercel, openai-compatible, typesafe, deepgram), never values. | `src/freedive/cli.py` (`cmd_doctor`) | DOC-04 |
| FR-6 | Local OpenAI-compatible servers (ollama, lmstudio, vllm) count as up only on HTTP 200 with OpenAI-style JSON and at least one model; loopback skips any proxy; `OLLAMA_API_KEY` is sent as bearer auth when set. | `src/freedive/cli.py` (`_local_servers`) | DOC-05 |
| FR-7 | Data folder report: private or shared, writable, size of each store (tasks, notes, catalog); an unreadable store is named; reporting writes nothing. | `src/freedive/datadir.py` | DOC-06 |
| FR-8 | Configured provider, decider and STT; the app's selected model and whether its key is saved; a selected local provider that cannot serve is flagged; "Brain on 127.0.0.1:8765: running / not running". | `src/freedive/cli.py` (`selected_key_report`) | DOC-07 |
| FR-9 | `--ping` sends a text request of at most 20 tokens to each provider with a key (or each `--ping-spec`); an empty or thought-only reply counts as a failure; a shared key never turns a text ping into a Live session; plain `doctor` never pings. | `src/freedive/cli.py` (`_ping`, `_ping_specs`) | DOC-08 |
| FR-10 | Pointer lane (`pointer_check`), voice/STT (`voice_check`, including on-device models and the local whisper server), ChatGPT plan (`chatgpt_plan_check`) and agent-CLI sign-in lines (`accounts.detect`, which runs `codex`/`claude`/`agy` status commands with a timeout and no keys). | `src/freedive/cli.py`, `src/freedive/accounts.py` | DOC-09 |
| FR-11 | A numbered fix list in plain words naming the System Settings page; when the app is installed, terminal-only fixes are left out with a note that terminal permissions matter only for `run`. Lines wrap to the terminal width and keep their numbers. | `src/freedive/cli.py` (`doctor_fixes`, `doctor_notes`) | DOC-10 |
| FR-12 | The Mac app writes `readiness.json` at launch and on each request (`AppState.recordStatus`): permissions, whether a key is saved, provider, talk-shortcut problem; never a key or request text. A missing permission blocks a typed request with a notice and keeps the draft. | `app/Sources/FreediveCore/InputReadiness.swift`, `app/Sources/FreediveApp/AppState.swift` | MAC-43 |
| FR-13 | `Freedive --self-test DIR` walks onboarding to the Demo model, checks the disclosure gate holds, accepts it, starts its own brain on a free loopback port in a throwaway defaults suite (no Keychain, no capture, no input tap, gray frames), waits for the scripted dry run, writes `DIR/result.json`, `DIR/brain.log` and three onboarding PNGs, and exits 0 when the dry run finished (1 otherwise). | `app/Sources/FreediveApp/SelfTest.swift` | MAC-44 |
| FR-14 | Six per-action clocks (observation, transport, inference, dispatch, app response, feedback) are measured on the session clock, sent as `clock.report` (`obs`, `net`, `inf`, `line`, `disp`, `app`, `fb`) and printed as a column-aligned timing table. | `src/freedive/clock.py`, `src/freedive/brain/__init__.py` (`timing_table`) | PRI-02 |
| FR-15 | `freedive replay [run]` prints a JSONL run and its timing table; a directory picks the newest `*.jsonl` by modification time; devices and FIFOs are refused; a UTF-8 BOM is accepted only at byte 0; an incomplete tail shows the timings before it and exits 1. | `src/freedive/cli.py` (`cmd_replay`), `src/freedive/telemetry.py` | CLI-09 |

## 4. Non-functional requirements

- `doctor` exit code is always 0; it must not hang on a stuck vendor CLI or microphone query (timeouts).
- Report width: never runs past the terminal, with a floor for very narrow terminals.
- `--ping` may incur charges and is opt-in.
- Self-test asks for no permission and touches no user setting.

## 5. User journeys

1. New user runs `freedive doctor`: sees "Screen Recording: MISSING" for the app, a key report, and a fix list "1. Open System Settings > Privacy & Security > Screen Recording and turn on Freedive".
2. User runs `freedive doctor --ping` to confirm the key works.
3. Release check: `scripts/check_dmg.sh` mounts the DMG and runs `Freedive --self-test DIR` against the bundled brain.
4. User reports slowness; maintainer asks for `freedive replay runs/` output and reads the six clocks.

## 6. UI requirements

- Terminal report sections and the numbered fix list (plain words, System Settings page names).
- Mac app: permission problems show as a pill line plus the full text in the answer card, for example "Screen Recording is off for Freedive…"; the draft is kept.

## 7. API requirements

- `freedive doctor [--config] [--key-env] [--display] [--exclude-app] [--capture-backend] [--ping] [--ping-spec SPEC]... [--stt SPEC] [--stt-language CODE]`
- `freedive replay [run.jsonl|dir]` (exit 1: no runs, unreadable file, incomplete tail)
- `Freedive --self-test DIR` (exit 0 ok, 1 failed, 2 setup error)
- Wire: `clock.report {cmd_id, obs, net, inf, line, disp, app, fb}`

## 8. Data requirements

| Data | Location | Contents |
|---|---|---|
| `readiness.json` | `~/Library/Application Support/Freedive/readiness.json` | `InputReadiness.Status`: permissions, `problems`, provider, `talk_shortcut_problem`; no key, no text |
| Self-test output | `DIR/result.json`, `DIR/brain.log`, PNGs | `bundle`, `port`, `ok`, `disclosure_gate_held`, ... |
| Run logs | `runs/*.jsonl` (`runs_dir`) | Read by `replay` (see spec 020) |

## 9. Security requirements

- SEC-1: Doctor prints key names only; agent CLI output is classified to a category and dropped.
- SEC-2: Vendor CLIs run only from trusted locations with a trimmed environment (no API keys).
- SEC-3: `readiness.json` holds no key, request text or screen content.
- SEC-4: Self-test uses an isolated defaults suite and reads no Keychain item.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Doctor reports explicit config errors before checking permissions. | FR-1 |
| AC-2 | Doctor explains missing permissions and keys and points to a model the user has a key for. | FR-2, FR-5, FR-11 |
| AC-3 | Windows permission rows are "Screen capture", "Input injection", "Microphone" with no macOS fixes. | FR-2 |
| AC-4 | The Windows microphone row checks the format without recording and times out instead of hanging. | FR-2 |
| AC-5 | App permissions from `readiness.json` name Freedive; foreign or unreadable files are ignored; an installed app without a check says to open it once; the file is read from home. | FR-3 |
| AC-6 | Doctor lists the displays and the cursor position. | FR-4 |
| AC-7 | Local servers need HTTP 200 OpenAI JSON with models, skip a loopback proxy and send `OLLAMA_API_KEY`. | FR-6 |
| AC-8 | The data-folder report lists every store with its size, names broken stores, reports shared or unwritable folders, and writes nothing. | FR-7 |
| AC-9 | Doctor names the selected model and its key, and flags a selected local provider that cannot serve. | FR-8 |
| AC-10 | `--ping` uses the configured model; an empty or thought-only reply fails; plain doctor does not ping; a shared key does not open a Live session. | FR-9 |
| AC-11 | Pointer, voice, ChatGPT plan and agent-CLI lines appear, without tokens, with timeouts. | FR-10 |
| AC-12 | The fix list keeps its numbers on a narrow terminal, leaves terminal fixes out when the app is installed, and says the terminal fix does not apply to the app. | FR-11 |
| AC-13 | A typed request without Screen Recording or Accessibility is not sent, says what to turn on, and records the problems for `readiness.json`. | FR-12 |
| AC-14 | Self-test on a built app writes `result.json` with `ok: true` after the Demo dry run and holds the disclosure gate. | FR-13 |
| AC-15 | The timing table counts display columns and every row has the same width; clock reports skip lines without a command id. | FR-14 |
| AC-16 | Replay picks the newest app session, refuses devices and FIFOs, handles a BOM only at byte 0, and shows timings before an incomplete tail. | FR-15 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_config_errors.py | `test_doctor_reports_explicit_config_errors_before_checking_permissions` | Python |
| AC-2 | tests/test_firstrun.py | `test_doctor_explains_missing_permissions_and_keys`, `test_doctor_points_to_a_model_you_have_a_key_for`, `test_doctor_all_good` | Python |
| AC-3 | tests/test_windows_display.py | `test_windows_doctor_permission_rows_need_no_macos_fixes` (Windows-only, `skipif` elsewhere) | Python |
| AC-4 | tests/test_windows_microphone.py | `test_windows_doctor_checks_the_voice_format_without_recording`, `test_a_hanging_format_query_times_out_and_doctor_carries_on` | Python |
| AC-5 | tests/test_app_status.py | `test_missing_grants_name_freedive_not_the_terminal`, `test_unreadable_or_foreign_files_are_ignored`, `test_installed_app_without_a_check_says_to_open_it_once`, `test_check_reads_the_file_from_home` | Python |
| AC-6 | none found | - | manual |
| AC-7 | tests/test_doctor_local_servers.py | `test_local_servers_requires_200_openai_json_and_skips_loopback_proxy`, `test_local_servers_sends_bearer_auth_when_ollama_api_key_is_set` | Python |
| AC-8 | tests/test_doctor_data_folder.py | `test_every_store_is_listed_with_its_size`, `test_a_task_store_that_is_not_a_database_is_named`, `test_a_folder_other_users_can_read_is_reported_as_shared`, `test_a_folder_that_cannot_be_written_is_reported`, `test_reporting_writes_nothing` | Python |
| AC-9 | tests/test_firstrun.py; tests/test_doctor_selected_local.py | `test_doctor_names_the_selected_model_and_its_key`; `test_doctor_flags_selected_local_provider_that_cannot_serve` | Python |
| AC-10 | tests/test_doctor_ping.py | `test_ping_uses_configured_model_even_with_alias`, `test_empty_or_thought_only_reply_is_not_a_success`, `test_plain_doctor_does_not_ping`, `test_shared_key_does_not_turn_a_text_ping_into_a_live_session` | Python |
| AC-11 | tests/test_pointer.py; tests/test_voice_local.py; tests/test_chatgpt_provider.py; tests/test_accounts.py | `test_doctor_pointer_check`; `test_doctor_prints_the_voice_line`; `test_doctor_reports_presence_and_sign_in_without_tokens`; `test_doctor_lines_come_from_detect_only`, `test_a_hanging_cli_times_out_without_holding_up_the_others` | Python |
| AC-12 | tests/test_report_width.py; tests/test_app_status.py; tests/test_missing_key_544.py | `test_the_fix_list_keeps_its_numbers_on_a_narrow_terminal`, `test_no_line_runs_past_the_terminal`; `test_doctor_fixes_leave_the_terminal_out_when_the_app_is_installed`; `test_doctor_says_the_terminal_fix_does_not_apply_to_the_app` | Python |
| AC-13 | app/Tests/FreediveAppTests/InputReadinessAppTests.swift | `typedRequestWithoutScreenRecordingIsNotSentAndSaysWhatToTurnOn`, `typedRequestWithoutAccessibilityIsNotSent` | Swift |
| AC-14 | none found (exercised by `scripts/check_dmg.sh` in the release `dmg` job) | - | manual |
| AC-15 | tests/test_timing_table.py; tests/test_clock_report_without_cmd_id_1226.py | `test_display_width_counts_columns_not_characters`, `test_every_row_is_the_same_width`; `test_report_skips_a_line_that_never_got_a_command_id` | Python |
| AC-16 | tests/test_replay.py; tests/test_replay_path.py; tests/test_replay_bom.py; tests/test_replay_tail.py | `test_replay_selects_latest_app_session_by_modification_time`; `test_replay_refuses_a_character_device`, `test_the_reader_refuses_a_fifo_instead_of_blocking`; `test_replay_rejects_a_bom_anywhere_but_byte_zero`; `test_replay_shows_timings_before_an_incomplete_final_record` | Python |

## 12. Implementation status

- Status: In progress. Shipped. AC-1, AC-2, AC-4, AC-5 and AC-7 to AC-13, AC-15, AC-16 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: DOC-01, DOC-02, DOC-03, DOC-04, DOC-05, DOC-06, DOC-07, DOC-08, DOC-09, DOC-10, CLI-07, CLI-09, MAC-43, MAC-44, PRI-02.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-3 | `tests/test_windows_display.py` is skipped off Windows; verified only by a Windows run of the Python suite. | The CI Python job on Windows. |
| AC-6 | No test for the doctor display and cursor listing (docs/features/feature-inventory.md, open question 7). | A doctor test with a fake display enumerator, or a manual run. |
| AC-14 | No test for `SelfTest.swift`; it runs only in `scripts/check_dmg.sh` (release `dmg` job), which needs a built app and bundled brain. | `make dmg && make dmg-check` on macOS arm64. |

Known gaps (not ACs): doctor lists a `deepgram` key with no backend, and the `dashscope` key is not listed (feature inventory, open question 2).
