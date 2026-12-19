# 021: Windows client

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | Windows x64 (`freedive-windows`); shared core (`clients/core`) also used by Linux |
| Inventory IDs | WIN-01, WIN-02, WIN-03, WIN-04, WIN-05, WIN-06, WIN-07, WIN-08, WIN-09, WIN-10, WIN-11, WIN-12, WIN-13, WIN-14, WIN-15, WIN-16, WIN-17, WIN-18, WIN-19, WIN-20, WIN-21, WIN-22, WIN-23 |
| Related specs | 012-brain-server-protocol-and-owner-token, 006-safety-gate-and-confirmations, 007-kill-switch-and-user-takeover, 008-input-modes, 020-privacy-disclosure-and-redaction, 022-linux-client, 023-installers-and-packaging, 030-remote-brain-consent-path |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

`freedive-windows` is a headless Rust client (`clients/windows/`) that connects to the local Python brain over the v1 WebSocket protocol, sends screen frames and UI Automation element tables, and runs the command lines the brain returns through a mode gate. It shares its argument parser, session loop, safety rules, privacy policy, owner-proof handshake and consent with the Linux client (`clients/core/`). Only `clients/windows/src/win/` calls Windows APIs (`#[cfg(windows)]`); every decision is in pure modules tested on any OS. The MSI ships it together with a bundled brain that it can start itself. The Python brain also runs natively on Windows (Win32 displays, SendInput, low-level hooks, microphone, loopback control port).

## 2. Business requirements

- BR-1: Windows users can run Freedive tasks in dry-run, Background (one app) or Guide mode from a terminal or the Start menu.
- BR-2: Nothing is captured or sent before the user agrees to the named recipients.
- BR-3: The client acts only through a brain it can verify, and never on apps other than the bound target in Private mode.
- BR-4: The user can always stop the agent (Esc twice, or taking over the mouse/keyboard).
- BR-5: Every decision can be tested on macOS/Linux CI without a Windows desktop.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Parse `--brain` (default `ws://127.0.0.1:8765/v1/session`), `--text`, `--mode dry-run\|background\|guide`, `--private`, `--seconds` (default 30), `--fake`, `--yes`, `-h`. `--mode drive` is refused ("drive mode needs the app's consent flow…"). `background` without `--private` is refused. Blank `--text` is refused | `clients/core/src/runner.rs` `parse_args` | WIN-01 |
| FR-2 | Exit codes: 0 task done or connection check; 1 failure (reason on stderr); 2 bad arguments or no real backends; 3 another Freedive's brain refused the run (`ANOTHER_FREEDIVE_EXIT`) | `runner.rs` `exit_code`, `main` | WIN-02 |
| FR-3 | Without `--text`, connect, print `connected, no screen sent (no --text: connection check only)` and exit; build no screen or input backend; send no frame | `runner.rs` `NO_SCREEN_SENT` | WIN-03 |
| FR-4 | `--fake` uses fixture frame, scripted AX tree and an input recorder; never touches the real screen, pointer or keyboard; skips consent | `clients/core/src/fakes.rs` | WIN-04 |
| FR-5 | Transport speaks plain `ws://` only to loopback (`127.0.0.1`, `::1`, `localhost`), path `/v1/session`, no credentials in the URL; bounded reader queue | `clients/core/src/transport.rs` `loopback_addr` | WIN-05 |
| FR-6 | Before the first frame of a real run, print the hosted services from `session.created` (provider, decider, stt) and wait for Enter; `--yes` accepts; no terminal and no `--yes` sends nothing. The yes is kept per recipient set in `%USERPROFILE%\.freedive\client-consent.json`; a new company asks again; a corrupt file asks again | `clients/core/src/consent.rs`, `clients/core/src/disclosure.rs` | WIN-06 |
| FR-7 | Owner proof: with `FREEDIVE_OWNER_TOKEN` + `FREEDIVE_OWNER_BRAIN`, send `owner_nonce` and `owner_proof = HMAC-SHA256(token, "freedive owner app\n" + nonce)`; require the brain's `"freedive owner brain\n"` proof back before acting on anything; a brain the launch did not start is used but printed as `brain not verified: this launch did not start the brain`. When another program holds the port, move the brain to the next free port (up to `MORE_PORTS` = 10) | `clients/core/src/owner.rs` | WIN-07 |
| FR-8 | Session loop: frames + `media.frame.meta`, `ax.elements`; every brain line checked against the session mode (`check_mode`); Guide refuses every acting line; every `confirm.request` is denied (`ConfirmPolicy::Deny`) | `clients/core/src/session.rs`, `clients/core/src/safety.rs` | WIN-08 |
| FR-9 | Esc twice within 1 s stops everything and nacks later commands; user input interrupts (takeover); held keys and buttons released on stop, failure and exit; Background never takes over but Esc twice still stops | `clients/core/src/safety.rs`, `session.rs` | WIN-09 |
| FR-10 | Private mode binds to pid + process start time, fails closed on a foreign frame or pid reuse, crops to the target, never lists secure fields or other apps' names | `clients/core/src/privacy.rs` | WIN-10 |
| FR-11 | Client line grammar (`move`, `click`, `drag`, `scroll`, `type`, `press`, `hold`/`release`, `wait`, `open`, `press #N`, `type #N`, `focus #N`), OS-neutral event planning, 13-byte media header `>BdI`, protocol types matching the schema | `clients/core/src/lines.rs`, `plan.rs`, `media.rs`, `clients/protocol/src/lib.rs` | WIN-11 |
| FR-12 | Capture with Windows.Graphics.Capture: primary display for full screen; per target window composited on black in Private mode; D3D11 readback; WIC JPEG; fitted to 1920 px | `clients/windows/src/win/capture.rs`, `frame.rs`, `win/jpeg.rs` | WIN-12 |
| FR-13 | Window list (visible, uncloaked) and process identity; `--private NAME` by executable name; terminal hosts (Windows Terminal) and the Store frame host itself refused; Store apps resolved through the frame host | `clients/windows/src/winlist.rs`, `win/probe.rs` | WIN-13 |
| FR-14 | Per-monitor DPI v2; Private mode announces and uses the target's monitor; monitor changes drop only affected streams | `clients/windows/src/win/mod.rs`, `winlist.rs` | WIN-14 |
| FR-15 | UI Automation element tables for the target only; password fields and their subtrees never read; values read for plain fields only | `clients/windows/src/uia.rs`, `win/ax.rs` | WIN-15 |
| FR-16 | Background acting: UIA patterns (Invoke, Toggle, Select, Value, SetFocus) for element lines, posted window messages for raw lines; the pointer never moves; modifier shortcuts and focus-stealing actions refused | `clients/windows/src/background.rs`, `win/input.rs` | WIN-16 |
| FR-17 | Drive input via SendInput tagged `EVENT_TAG` in `dwExtraInfo`, one character per call with pacing, layout keys, modifier guard while the user holds one, stays on target in Private mode. Code present; the CLI refuses drive | `clients/windows/src/keys.rs`, `win/input.rs` | WIN-17 |
| FR-18 | WH_KEYBOARD_LL + WH_MOUSE_LL hooks on their own thread, always `CallNextHookEx`; user Esc twice kills; agent-tagged input ignored | `clients/windows/src/hooks.rs`, `win/monitor.rs` | WIN-18 |
| FR-19 | When nothing listens at `--brain` and the MSI's `brain\python\` exists, start `python.exe -I -B -m freedive.cli serve --only-named-hosted`, wait up to 60 s, stop it at the end; report a brain that exits or dies with its own output | `clients/windows/src/brain.rs` | WIN-19 |
| FR-20 | `CLIENT_NAME = "freedive-windows/<major>.<minor>"`; core derives `platform: "windows"` so the brain plans Ctrl shortcuts | `clients/windows/src/lib.rs`, `clients/protocol/src/lib.rs` | WIN-20 |
| FR-21 | `freedive-fixture`: Win32 window with Name field, Password field and a button for end-to-end tests | `clients/windows/src/bin/fixture.rs` | WIN-21 |
| FR-22 | Python brain on Windows: Win32 displays and cursor in physical pixels, SendInput (tagged, UTF-16, 1,000-char Drive `type` cap), LL hooks (`--no-tap` only in dry-run), microphone checks without recording, loopback control port with run token | `src/freedive/capture/displays_win.py`, `src/freedive/act/windows.py`, `src/freedive/act/interrupt_win.py`, `src/freedive/server/__init__.py` | WIN-22 |
| FR-23 | The client runs against the real Python brain with the scripted fake model (`clients/scripts/fake_brain.py`, loopback, no key) | `clients/core/tests/brain_e2e.rs` | WIN-23 |

## 4. Non-functional requirements

- Pure decision code compiles and is tested on any OS; `make check-windows` type-checks `win/` for `x86_64-pc-windows-msvc` from macOS/Linux; clippy `-D warnings` for that target.
- Toolchain 1.98.1 (rustup); every dependency pinned `=x.y.z`; `--locked`; `windows` crate `=0.62.2`.
- Default task timeout `--seconds 30`; bundled brain start wait 60 s.
- Drive typing pacing: one character per `SendInput` call (Python brain caps a Windows Drive `type` line at 1,000 characters to fit the 30 s result wait at 15 ms).
- No VC++ runtime DLL dependency (`+crt-static`, checked by `scripts/ci/check_msi.py imports`).

## 5. User journeys

1. Connection check: `freedive-windows` (no `--text`) → connects → prints the connection-check line → exit 0, no frame.
2. Dry-run task: `freedive-windows --text "open notepad"` → recipients printed → Enter → frames sent → commands planned, nothing posted → exit 0.
3. Background task: `freedive-windows --mode background --private notepad --text "type hello"` → bound to Notepad instance → UIA/window messages → pointer never moves.
4. Start menu (MSI): `freedive.cmd` starts the brain with a fresh owner token, asks for tasks, runs the client in dry-run.
5. Stop: user presses Esc twice → client nacks, releases held input, stops.

## 6. UI requirements

Terminal only. Exact strings: `connected, no screen sent (no --text: connection check only)`; `brain not verified: this launch did not start the brain`; `background mode acts on one app: add --private APP, for example --private notepad`; `drive mode needs the app's consent flow, which this headless client does not have`; a refused brain prints how to start one (`a_refused_brain_says_how_to_start_one`). Hosted services are named as companies; an older brain that does not report a job is named "an unknown service".

## 7. API requirements

- CLI: see FR-1; exit codes FR-2.
- Wire: `session.create` (`platform: "windows"`, `modes`, `mode`, `capabilities`, `input_backend`, `target_app`, `capture`, `owner_nonce`, `owner_proof`), `media.frame.meta` + binary `screen_frame`, `ax.elements`, `computer.command.results` (`observed.via`), `computer.input.nack`, `confirm.reply` (always `approved: false`). Receives `session.created`, `computer.commands`, `confirm.request`, `ax.query`, `say`, `ink.draw`, `error`.
- Env: `FREEDIVE_OWNER_TOKEN`, `FREEDIVE_OWNER_BRAIN`; tests: `FREEDIVE_PYTHON`, `FREEDIVE_WINDOWS_E2E`.

## 8. Data requirements

- `%USERPROFILE%\.freedive\client-consent.json`: accepted recipient sets.
- `~/.freedive/control-<port>.json` (`{port, token}`) written by the Windows brain for the MCP bridge, removed on exit.
- No keys stored by the client; keys come from the shell environment.

## 9. Security requirements

- SEC-1: Loopback-only transport; non-loopback brains refused before consent.
- SEC-2: No action on brain messages before the owner proof matches; token offered only to the brain named by `FREEDIVE_OWNER_BRAIN`.
- SEC-3: Confirmations always denied (no UI).
- SEC-4: Private mode fails closed; password fields never read; other apps' names never sent (`client_state_never_names_another_app`).
- SEC-5: Hooks are listen-only; agent input tagged and ignored.
- SEC-6: Bundled brain runs isolated (`-I -B`) with `--only-named-hosted`.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Dry-run is the default mode and `--mode drive` is refused by the parser | FR-1, FR-17 |
| AC-2 | `--yes` is a boolean flag (takes no value) | FR-1 |
| AC-3 | Another Freedive's refusal maps to exit 3, other failures to 1 | FR-2 |
| AC-4 | A bare launch connects and sends no frame | FR-3 |
| AC-5 | Full-screen dry-run with fakes plans and posts nothing | FR-4, FR-8 |
| AC-6 | Only loopback brain URLs are accepted | FR-5 |
| AC-7 | A real run names recipients and waits for a yes before the first frame; no answer sends nothing; a new company asks again | FR-6 |
| AC-8 | Owner proofs equal the brain's HMAC construction; HMAC/SHA-256 match standard vectors | FR-7 |
| AC-9 | Nothing the brain sends before its proof is acted on; an owner-token session needs the matching proof | FR-7 |
| AC-10 | Another program on the port moves the client's brain to the next free port | FR-7 |
| AC-11 | Guide mode refuses every acting command and posts nothing | FR-8 |
| AC-12 | Every `confirm.request` is denied and AX queries never read other apps | FR-8 |
| AC-13 | Esc twice within 1 s kills; agent input ignored; user input interrupts | FR-9 |
| AC-14 | Esc twice releases what the agent holds and stops every later command | FR-9 |
| AC-15 | Private mode crops to the target, fails closed and stops for good on pid reuse | FR-10 |
| AC-16 | Element tables hold only the target and skip secure fields | FR-10, FR-15 |
| AC-17 | Client line grammar parses model-written lines and rejects malformed ones | FR-11 |
| AC-18 | Media header round-trips with Python's `>BdI` layout; client payloads fit the schema | FR-11 |
| AC-19 | Private composite holds only target windows on black; frames fit 1920 px keeping aspect | FR-12 |
| AC-20 | Target found by executable name; Windows Terminal refused; Store app resolved via frame host | FR-13 |
| AC-21 | Private session announces the selected display before the first frame; monitor changes drop only their streams | FR-14 |
| AC-22 | UIA mapping never lists password fields or other processes | FR-15 |
| AC-23 | Background acting refuses modifier shortcuts and focus-stealing actions; click is down/up at the planned point | FR-16 |
| AC-24 | Drive records: one character per SendInput call; modifier guard refuses while the user holds one; Private drive stays on target | FR-17 |
| AC-25 | Hook logic: user Esc twice kills, agent input ignored, user clicks take over | FR-18 |
| AC-26 | Bundled brain command is `freedive-brain.cmd` on the client's port; nothing starts outside an install or when a brain listens; a dying brain says why | FR-19 |
| AC-27 | Client name reports the package release; `session.create` carries the platform | FR-20 |
| AC-28 | The real brain plans Ctrl shortcuts for the Windows client | FR-20 |
| AC-29 | Python Windows input: struct layout, tagged absolute moves, UTF-16 typing, one char per call | FR-22 |
| AC-30 | Python Windows hooks filter events and install/stop cleanly; `--no-tap` cannot disable live hooks | FR-22 |
| AC-31 | Windows control port needs the run token and removes its endpoint | FR-22 |
| AC-32 | Windows displays and cursor are physical pixels; microphone check never records | FR-22 |
| AC-33 | Dry-run demo against the real Python brain with the fake model posts nothing; private background demo stays on target | FR-23 |
| AC-34 | On a real Windows desktop: full-screen capture sends the primary display | FR-12, FR-21 |
| AC-35 | On a real Windows desktop: Private Background session types and presses through UI Automation in `freedive-fixture` | FR-15, FR-16, FR-21 |
| AC-36 | On a real Windows desktop: hooks see the user's Esc twice and ignore the agent's | FR-18, FR-21 |
| AC-37 | On a real Windows desktop: Drive holds are tracked, released and kept on the target | FR-17, FR-21 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | clients/core/src/runner.rs | `dry_run_is_the_default_and_drive_is_refused` | Rust |
| AC-2 | clients/core/src/runner.rs | `yes_is_a_flag` | Rust |
| AC-3 | clients/core/src/runner.rs | `a_brain_that_serves_another_freedive_is_named_plainly` | Rust |
| AC-4 | clients/core/src/runner.rs | `a_bare_launch_connects_and_sends_no_frame` | Rust |
| AC-5 | clients/core/tests/session_fake.rs | `full_screen_dry_run_plans_and_posts_nothing` | Rust |
| AC-6 | clients/core/src/transport.rs | `only_loopback_brains` | Rust |
| AC-7 | clients/core/src/runner.rs; clients/core/src/consent.rs | `a_real_run_names_the_recipients_and_waits_for_a_yes_before_the_first_frame`; `no_answer_or_a_no_sends_nothing_and_remembers_nothing`, `enter_accepts_once_per_recipient_set_and_a_new_company_asks_again`, `a_corrupt_consent_file_asks_again_and_is_replaced` | Rust |
| AC-8 | clients/core/src/owner.rs | `proofs_are_the_brains_proofs`, `sha256_and_hmac_match_the_standard_vectors` | Rust |
| AC-9 | clients/core/src/runner.rs | `nothing_the_brain_sends_before_its_proof_is_acted_on`, `a_session_with_an_owner_token_needs_the_brains_matching_proof` | Rust |
| AC-10 | clients/core/src/owner.rs | `another_program_on_the_port_moves_our_brain_to_the_next_free_one` | Rust |
| AC-11 | clients/core/tests/session_fake.rs | `guide_mode_refuses_every_acting_command_and_posts_nothing` | Rust |
| AC-12 | clients/core/tests/session_fake.rs | `confirmations_are_denied_and_queries_never_read_other_apps` | Rust |
| AC-13 | clients/core/src/safety.rs | `escape_twice_within_a_second_kills`, `agent_input_is_ignored_and_user_input_interrupts` | Rust |
| AC-14 | clients/core/tests/session_fake.rs | `escape_twice_releases_what_the_agent_holds`, `escape_twice_nacks_and_stops_every_later_command`, `background_mode_never_takes_over_but_esc_twice_still_stops` | Rust |
| AC-15 | clients/core/src/privacy.rs; clients/core/tests/session_fake.rs | `private_mode_crops_to_the_target_and_fails_closed`, `frame_guard_latches_on_a_foreign_frame_or_pid_reuse`; `private_capture_stops_for_good_when_the_pid_is_reused` | Rust |
| AC-16 | clients/core/src/privacy.rs | `element_table_holds_only_the_target_and_skips_secure_fields` | Rust |
| AC-17 | clients/core/src/lines.rs | `reads_lines_as_models_write_them`, `rejects_malformed_lines` | Rust |
| AC-18 | clients/core/src/media.rs; clients/core/tests/spec.rs | `round_trip_matches_python_struct_layout`; `client_payloads_fit_the_spec`, `same_events_media_header_and_modes` | Rust |
| AC-19 | clients/windows/src/frame.rs | `composite_holds_only_the_target_windows_on_black`, `fit_keeps_both_edges_within_the_cap_and_the_aspect` | Rust |
| AC-20 | clients/windows/src/winlist.rs | `finds_the_target_by_executable_name`, `windows_terminal_itself_is_refused_in_any_case`, `store_notepad_is_found_through_the_frame_host_and_shares_only_its_frame` | Rust |
| AC-21 | clients/core/tests/session_fake.rs; clients/windows/src/winlist.rs | `windows_private_session_announces_the_selected_display_before_the_first_frame`; `moved_monitor_drops_only_its_stream` | Rust |
| AC-22 | clients/windows/src/uia.rs | `maps_controls_and_never_lists_password_fields_or_other_processes` | Rust |
| AC-23 | clients/windows/src/background.rs; clients/windows/src/uia.rs | `modifier_shortcuts_are_refused_in_background`, `a_click_is_down_and_up_at_the_planned_point`; `background_refuses_focus_stealing_actions` | Rust |
| AC-24 | clients/windows/src/keys.rs | `drive_types_one_character_per_sendinput_call`, `modifier_guard_refuses_while_the_user_holds_one`, `private_mode_drive_stays_on_the_target` | Rust |
| AC-25 | clients/windows/src/hooks.rs | `user_escape_twice_kills_and_agent_input_is_ignored`, `user_clicks_take_over_and_unknown_messages_are_skipped` | Rust |
| AC-26 | clients/windows/src/brain.rs | `the_command_is_freedive_brain_cmd_on_the_clients_port`, `nothing_starts_outside_an_install_or_when_a_brain_listens`, `a_brain_that_dies_during_the_run_says_why` | Rust |
| AC-27 | clients/windows/src/lib.rs; clients/core/tests/session_fake.rs | `client_name_reports_the_package_release`; `session_create_carries_the_platform` | Rust |
| AC-28 | clients/windows/tests/brain_platform.rs | `the_brain_plans_ctrl_for_the_windows_client` (skips unless `FREEDIVE_PYTHON` is set) | Rust (env-gated) |
| AC-29 | tests/test_windows_input.py | `test_input_struct_layout_matches_win32`, `test_mouse_move_is_absolute_virtual_desk_and_tagged`, `test_unicode_types_utf16_code_units_without_layout`, `test_typing_sends_one_character_per_call_with_the_measured_pause` | Python |
| AC-30 | tests/test_windows_hook.py; tests/test_windows_policy.py | `test_keyboard_event_filtering`, `test_hooks_install_and_stop_cleanly`; `test_windows_cannot_disable_live_hooks` | Python |
| AC-31 | tests/test_windows_control.py | `test_control_port_needs_the_run_token_and_removes_its_endpoint` | Python |
| AC-32 | tests/test_windows_display.py; tests/test_windows_microphone.py | `test_windows_displays_and_cursor_are_physical_pixels`; `test_windows_doctor_checks_the_voice_format_without_recording` | Python |
| AC-33 | clients/core/tests/brain_e2e.rs | `dry_run_demo_with_the_real_brain_posts_nothing`, `private_background_demo_with_the_real_brain_stays_on_the_target` (skip unless `FREEDIVE_PYTHON` is set) | Rust (env-gated) |
| AC-34 | clients/windows/tests/e2e_windows.rs | `full_screen_capture_sends_the_primary_display` | manual (real Windows, `FREEDIVE_WINDOWS_E2E=1`) |
| AC-35 | clients/windows/tests/e2e_windows.rs | `private_background_session_types_and_presses_through_ui_automation` | manual (real Windows) |
| AC-36 | clients/windows/tests/e2e_windows.rs | `the_hooks_see_the_users_escape_twice_and_ignore_the_agents` | manual (real Windows) |
| AC-37 | clients/windows/tests/e2e_windows.rs | `drive_holds_are_tracked_released_and_kept_on_the_target` | manual (real Windows) |

## 12. Implementation status

- Status: In progress. Shipped as a preview in the MSI. AC-1 to AC-27 and AC-29 to AC-32 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: WIN-01 to WIN-23.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-28 | `brain_platform.rs` skips unless `FREEDIVE_PYTHON` points at a Python with the brain; the suite run's environment is not recorded here | `make test-clients` (sets `FREEDIVE_PYTHON`) |
| AC-33 | `brain_e2e.rs` is gated the same way | `make test-clients` |
| AC-34 to AC-36 | `e2e_windows.rs` is `#![cfg(windows)]` and returns at once unless `FREEDIVE_WINDOWS_E2E=1` on a real Windows desktop (CI `rust-windows` job); `freedive-fixture` (WIN-21) is exercised only there | Run on a Windows desktop, one process per test (`--exact <name> --test-threads=1`) |
| AC-37 | Drive input (WIN-17) is unreachable from the CLI; `runner.rs` TODO says none of the drive fixes has run on a real Windows desktop | Consent flow for drive, then the e2e test on real Windows |

Known gaps (not ACs): MSI and `freedive-windows.exe` are unsigned (see 028-windows-code-signing); the `draw` capability is a TODO for the Rust clients (`clients/protocol/src/lib.rs`); `memory.set`, `routines.set`, `answer.insert` and `draw.event` are not sent.
