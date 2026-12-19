# 004: Planner line protocol, command vocabulary and execution

| Field | Value |
|---|---|
| Status | Completed |
| Platforms | All (brain); execution on macOS (app and CLI), Windows (CLI, Rust client) |
| Inventory IDs | BRN-01, BRN-02, BRN-03, BRN-04, BRN-05, BRN-06, BRN-07, BRN-08, BRN-10, BRN-11, BRN-12, BRN-13, BRN-25, ACT-01, ACT-02, ACT-03, ACT-04, ACT-05, ACT-06, ACT-07, ACT-08, ACT-09, ACT-10, CLI-02, CLI-03, MAC-29, MAC-30, MAC-32, MAC-33 |
| Related specs | 005-decider-fast-decision-model, 006-safety-gate-and-confirmations, 007-kill-switch-and-user-takeover, 008-input-modes, 009-guide-drawing-and-pointing, 012-brain-server-protocol-and-owner-token |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The planner loop sends the newest screen frame plus context to a model and reads back a stream of plain-text command lines. Each complete line is parsed by a constrained grammar, passed through the safety gate (spec 006) and dispatched at once, while the model is still streaming. Instant commands ("scroll down", "next tab", "open example.com") skip the model. Lines become OS events through a pure mapping (so dry-run prints exactly what live would post), then through Quartz (macOS CLI), SendInput (Windows CLI), the macOS app's executor (AX first, then per-pid or HID events) or the Rust clients (spec 021/022).

## 2. Business requirements

- BR-1: The agent must act on what the model plans with minimal latency (dispatch per line, not per reply).
- BR-2: The model's only way to affect the computer is a small, auditable line grammar; it has no shell or file API.
- BR-3: Common requests must work without a model call or key (instant commands).
- BR-4: The same line must behave identically across Python, Rust and Swift parsers.
- BR-5: A broken, repeating or refusing model must stop cleanly instead of looping.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | The planner loop takes the newest frame, streams the reply and dispatches each line as soon as it is complete; lines after `done`, after a rejected line in the same reply, or after a cut-off reply never run. | `src/freedive/brain/loop.py` | BRN-01 |
| FR-2 | The planner prompt carries the task, per-app notes, the element table (labelled untrusted), platform keys and the spoken language. | `src/freedive/brain/prompt.py` | BRN-02 |
| FR-3 | The parser is lenient: bullets, code fences, `click(10, 20)`, smart quotes and verb aliases (`hover`, `hotkey`, `key`, `sleep`, `doubleclick`, `rightclick`, `write`, `finish`); prose lines are kept apart and never executed; numeric bounds and cut-off quoted text are rejected. | `src/freedive/commands.py` (`VERB_ALIASES`, `parse_line`, `LineParser`) | BRN-03 |
| FR-4 | Vocabulary: `move`, `click [button] [xN]`, `double`, `drag`, `scroll`, `type` (max 2,000 chars, `MAX_TYPE_CHARS`), `press`, `hold`/`release` (key or mouse), `wait` (max 10,000 ms), `inspect`, `say`, `done`, `task add/activate/done`, `note`, `open` (max 200 chars), `copy X Y W H` (min 8 px). Mutating set: `click double drag type press hold scroll open copy` plus element verbs. Mouse drawing is capped at 6 strokes and 40 held points per turn. | `src/freedive/commands.py` (`VERBS`, `MUTATING`, `MAX_STROKES_PER_TURN`, `MAX_STROKE_POINTS`) | BRN-04 |
| FR-5 | Element commands `press #N`, `click #N`, `type #N "..."`, `focus #N` resolve against the turn's accessibility table (max 150 elements); without a usable table they are rejected; the client re-checks role, name and frame and refuses with `stale_target`. | `src/freedive/elements.py`, `app/Sources/FreediveCore/ElementTable.swift` | BRN-05 |
| FR-6 | Instant commands with no model call: scroll up/down [N], page/half page, "another page", next/previous tab, zoom in/out, `press <chord>`, click/double/right click at the pointer, `type <text>`, `open <app/folder/link>`, "again"/"a little more" within 15 s of a scroll (`REPEAT_WINDOW_S`). Every instant line passes the gate and the mode. | `src/freedive/instant.py` | BRN-06 |
| FR-7 | Browser-only shortcuts (find, back, forward, reload, new tab) run locally only when a browser is the target/front app; undo stays global; English and Spanish phrases; per-platform chords. | `src/freedive/instant.py` (`_SHORTCUT_PHRASES`, `BROWSER_ONLY`) | BRN-07 |
| FR-8 | `open` rules: bare domains with a real IANA TLD become `https://`; `mailto:` only with `subject`/`body`; other schemes refused (`open_scheme_refused`); malformed links refused (`open_invalid_url`); no DNS lookup. | `src/freedive/open_links.py`, `src/freedive/tlds.py` | BRN-08 |
| FR-9 | Coordinate spaces `auto`, `pixels`, `norm1000` (config `coordinate_space`); `auto` uses the provider's own space; grid lines are converted to frame pixels; a grid line without a frame size, or that collapses to one pixel, is refused. | `src/freedive/commands.py` (`coordinate_space`, `grid_to_frame`), `src/freedive/brain/loop.py` | BRN-10 |
| FR-10 | Stream guard runs each streamed line exactly once across repeated, reordered or restarted chunks; a restart with a different plan stops the turn. | `src/freedive/brain/stream_guard.py` | BRN-11 |
| FR-11 | Turn robustness: repeated-plan detection (status `stuck`), one retry after a model blip (honouring `Retry-After` up to 5 s) or an unreadable reply, only before any line of the turn went out; turns of only refused lines stop early; settle/feedback wait by capture time; frame wait uses the remaining deadline. Default turns: 6, Drive 10 (`DEFAULT_MAX_TURNS`, `DRIVE_MAX_TURNS`). | `src/freedive/brain/loop.py`, `src/freedive/config.py` | BRN-12 |
| FR-12 | Platform-aware planning: `session.create.platform` (`macos`/`windows`/`linux`) selects ctrl vs cmd shortcuts in prompts, instant commands and gate rules; absent, the brain's own OS is used. | `src/freedive/platforms.py` | BRN-13 |
| FR-13 | A Rust port of the line grammar, key names, links, element tables, mapping and draw budget exists as a library and is parity-tested against Python fixtures. | `clients/brain/lines/src/lib.rs`, `clients/brain/pycompat/src/lib.rs` | BRN-25 |
| FR-14 | Command-to-event mapping is pure; dry-run prints the exact events live would post. | `src/freedive/act/events.py` | ACT-01 |
| FR-15 | The executor posts live or records in dry-run and always releases held keys and buttons (where the mouse went down) at the end, on failure and on stop. | `src/freedive/act/executor.py`, `src/freedive/act/backend.py` | ACT-02 |
| FR-16 | Screenshot pixels map to global points across Retina scale, multiple displays and negative origins. | `src/freedive/act/mapping.py` | ACT-03 |
| FR-17 | macOS CLI injection uses Quartz CGEvents tagged so the input monitor ignores them. | `src/freedive/act/quartz.py` | ACT-04 |
| FR-18 | Windows CLI injection uses SendInput tagged in `dwExtraInfo`; Drive typing sends one character per call with a measured pause; a Windows Drive `type` line over 1,000 characters is refused before it gets a command id. | `src/freedive/act/windows.py`, `src/freedive/_win32.py` | ACT-05 |
| FR-19 | Key names map to virtual key codes and modifiers; chord parsing (`cmd+shift+t`, aliases, layout punctuation). | `src/freedive/act/keys.py` | ACT-06 |
| FR-20 | AX helpers read the element under a point and press it, failing soft. | `src/freedive/act/ax.py` | ACT-07 |
| FR-21 | After a terminal prompt, keyboard lines are sent only once the target app is back in front; a target that does not return refuses the line. | `src/freedive/act/focus.py` | ACT-08 |
| FR-22 | `copy X Y W H`: the brain crops the frame and sends `image {png,width,height}`; the macOS client puts the picture on the clipboard only when acting. | `src/freedive/commands.py`, `app/Sources/FreediveCore/Commands.swift` | ACT-09 |
| FR-23 | Background `open` does not take focus; when the opened app stays behind, the brain adds a note that keys go to it; when Background cannot open, a note is fed back. | `src/freedive/server/session.py`, `app/Sources/FreediveCore/OpenTarget.swift` | ACT-10 |
| FR-24 | `freedive run` runs the loop in the terminal, dry-run by default, with `--text`, `--provider`, `--decider`, `--max-turns`, `--fps`, `--runs-dir`, `--quiet`; with no input it prints `nothing to do` and exits 2. | `src/freedive/cli.py` (`cmd_run`, `_run_async`) | CLI-02 |
| FR-25 | `run --live` asks the user to type `live` (type-ahead discarded; `--yes-live` skips); refused with a `fake:` provider and, on Windows, with `--no-tap`. | `src/freedive/cli.py`, `src/freedive/safety/terminal.py` | CLI-03 |
| FR-26 | macOS client: Swift parser, executor (AX press, focus, insert, value; per-pid or HID events), event planning and the injected-input tag `Freedive.eventTag`. | `app/Sources/FreediveCore/Commands.swift`, `app/Sources/FreediveClient/Executor.swift`, `app/Sources/FreediveCore/EventPlan.swift`, `app/Sources/FreediveClient/EventPoster.swift` | MAC-29 |
| FR-27 | macOS accessibility tree, element table (actionable first, reading order, capped, secure fields never listed) and `ax.query` search. | `app/Sources/FreediveClient/AX.swift`, `app/Sources/FreediveCore/ElementTable.swift`, `app/Sources/FreediveClient/LiveSupport.swift` | MAC-30 |
| FR-28 | macOS keyboard layout and key names resolve to fixed codes, including shifted and Option punctuation. | `app/Sources/FreediveClient/KeyboardLayout.swift`, `app/Sources/FreediveCore/Keys.swift` | MAC-32 |
| FR-29 | macOS `open` targets: apps by exact localized name, existing plain folders, URLs, mailto; never a file, package or program; ambiguous names refused. | `app/Sources/FreediveCore/OpenTarget.swift`, `app/Sources/FreediveClient/ApplicationNames.swift` | MAC-33 |

## 4. Non-functional requirements

- Instant path: "scroll down" text to posted event under 50 ms with no network (`test_done_check_scroll_down_text_to_posted_event_under_50_ms_no_network`).
- Text typed in 20 UTF-16 unit chunks on macOS; Windows Drive typing ≤ 1,000 chars per line to fit the 30 s result wait at 15 ms/char.
- Stream guard buffers are bounded (pending chunks capped).
- Tests stay offline: fake providers, synthetic frames, no real injection.
- Python, Rust and Swift parsers agree on the shared fixture `clients/brain/lines/tests/fixtures/lines_cases.json`.

## 5. User journeys

1. User says "scroll down": the instant path builds `scroll down`, the gate allows it, the client scrolls; no model call.
2. User types "find the invoice from Acme and open it": planner streams `click 412 300`, then `type #4 "Acme"`; each line is gated and dispatched as it arrives; the model ends with `done "Opened the invoice"`.
3. Terminal user runs `freedive run --text "..."`: dry-run prints each line and its mapped OS events. With `--live` the user types `live`, then input is posted.
4. Model repeats the same click three times with no screen change: the run stops with `stuck`.

## 6. UI requirements

- CLI dry-run output: each command line followed by its mapped events unless `--quiet`.
- `run --live` prompt: "LIVE mode moves your mouse and types on this computer. Esc twice stops it." then a request to type `live`.
- Refusal text with `fake:`: "refusing --live: … is a scripted model that does not look at the screen, so it runs in dry-run only. Pick a real model for --live."
- Windows `--no-tap` refusal: "Windows live input requires the Esc and user-input hooks. Remove --no-tap."

## 7. API requirements

- Wire: lines travel in `computer.commands` (`WireCommand` fields `cmd_id`, `line`, `seq`, `frame_seq`, `mode`, `target`, `element {table,n}`, `ax_only`, `image`); results in `computer.command.results` with `observed.via` (`ax-press`, `ax-focus`, `ax-insert`, `ax-value`, `ax-confirm`, `pid-events`, `hid-events`, `dry-run`, `noop`, `overlay`).
- Client refusals: `stale_target`, `no_frame_mapping`, `no_target_app`, `off_target_window`, `off_target_element`, `element_disabled`, `background_focus`, `bad_command`; brain-side `ax_focus_failed`, `open_not_found`, `off_target_app`, `open_scheme_refused`, `open_invalid_url`.
- CLI `run` exit codes: 0 (`done`, `asked`, `max_turns`, or `unverified` in dry-run), 1 other status, 2 refusal/usage, 130 Ctrl+C.
- Config/env: `coordinate_space` / `FREEDIVE_COORDINATE_SPACE`, `max_turns` / `FREEDIVE_MAX_TURNS` (negative refused), `fps` (4.0), `runs_dir` (`runs`).

## 8. Data requirements

- Element table: `table` id, `frame_seq`, `frame`, up to 150 `AXElement` rows (`n`, `role`, `title`, `label`, …, `x y w h`, `layer`, `dialog`).
- Run log JSONL under `runs_dir` (spec 019/020): commands and typed text, no frames.
- Parity fixtures: `clients/brain/lines/tests/fixtures/lines_cases.json` (recorded with Python 3.13 / Unicode 15.1.0).

## 9. Security requirements

- SEC-1: No line runs without a non-`deny` gate verdict (spec 006); element lines cannot bypass confirmation.
- SEC-2: `open` accepts only http(s), mailto with subject/body, apps and plain folders.
- SEC-3: Element text is marked untrusted in the prompt and risk question; secure fields are never listed.
- SEC-4: Injected events carry the agent tag so takeover ignores them; held input is always released.
- SEC-5: `type` capped at 2,000 chars; stuck error messages omit typed text.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Lines dispatch while the model is still streaming; lines after `done` never run. | FR-1 |
| AC-2 | A reply cut before a newline runs nothing; a finished reply's unterminated last line runs. | FR-1 |
| AC-3 | The prompt lists elements in the model's coordinate space and marks element text untrusted. | FR-2 |
| AC-4 | Lenient forms parse; prose is ignored; out-of-bound numbers and cut-off quotes are rejected. | FR-3, FR-4 |
| AC-5 | Element lines parse against the table and are rejected without a usable table; an element command still needs confirmation when risky. | FR-5 |
| AC-6 | Instant grammar matches the documented phrases; anything else goes to the model; "again" only works within 15 s of a scroll; instant lines pass gate and mode. | FR-6 |
| AC-7 | Browser shortcuts run locally only with a browser in front; undo stays global; English/Spanish phrases map to one chord per platform. | FR-7 |
| AC-8 | Unknown schemes and malformed links are refused; mail drafts allow only subject/body; bare domains need an IANA TLD. | FR-8 |
| AC-9 | Grid points land on fixture targets in full and cropped frames; pixel space is unchanged; unknown space or missing frame size is refused. | FR-9 |
| AC-10 | Repeated or reordered chunks produce each line once; a restart with another plan stops the turn. | FR-10 |
| AC-11 | A model blip or unreadable reply before any line is retried once; a second failure stops with a clear message; no retry after a line went out. | FR-11 |
| AC-12 | Repeated plans stop the run; turns of only refused lines stop early; Drive gets 10 turns, other modes 6. | FR-11 |
| AC-13 | Windows sessions plan ctrl shortcuts end to end; the gate uses the client's platform. | FR-12 |
| AC-14 | Rust line parser, key names, links, element tables, event plans and draw budgets match the Python fixture. | FR-13 |
| AC-15 | Mapping covers Retina, a secondary display with negative origin, clicks, chords, drags and scroll direction. | FR-14, FR-16, FR-19 |
| AC-16 | Dry-run records and posts nothing; a cancelled or failed run releases held input where it went down. | FR-15 |
| AC-17 | Windows SendInput events use absolute virtual-desk coordinates, scan codes and the agent tag; Drive typing paces one char per call; 1,001 chars are refused. | FR-18 |
| AC-18 | Live typing ignores its own tagged events and stops on Esc twice. | FR-17 |
| AC-19 | After a terminal prompt, a keyboard line waits for the target to return and refuses if it does not. | FR-21 |
| AC-20 | `copy` sends the frame region as a picture; the Mac client puts it on the clipboard only when acting. | FR-22 |
| AC-21 | A Background `open` that leaves the app behind adds a note; Background links route without activating the handler. | FR-23 |
| AC-22 | `run` with no task exits 2 before confirmation; `--live` is refused with a `fake:` provider and with `--no-tap` on Windows. | FR-24, FR-25 |
| AC-23 | The `live` prompt ignores `live` typed before it opens and accepts it after. | FR-25 |
| AC-24 | Swift parser matches basic verbs, lenient forms and rejections; dry-run plans but posts nothing; the wire mode cannot upgrade input. | FR-26 |
| AC-25 | The Swift element table lists actionable elements first, caps, never lists secure fields and stale-checks role, name and frame. | FR-27, FR-5 |
| AC-26 | macOS layout resolves named keys and shifted/Option punctuation to fixed codes. | FR-28 |
| AC-27 | macOS `open` resolves folders and apps, refuses files, missing paths and traversal, and refuses ambiguous localized names. | FR-29 |
| AC-28 | The AX element chain under a pointer target is read and handed to the decider with the newest frame; element commands plan no OS events in the Swift core. | FR-20, FR-26 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_brain.py | `test_commands_dispatch_while_model_is_still_streaming`, `test_lines_after_done_never_run` | Python |
| AC-2 | tests/test_reply_cut.py | `test_a_reply_cut_before_any_newline_runs_nothing`, `test_a_finished_reply_still_runs_its_unterminated_last_line` | Python |
| AC-3 | tests/test_elements.py | `test_prompt_lists_elements_in_the_models_space`, `test_risk_question_marks_element_text_as_untrusted` | Python |
| AC-4 | tests/test_commands.py | `test_lenient_forms`, `test_prose_is_ignored`, `test_numeric_bounds`, `test_cut_off_quoted_text_is_rejected`, `test_basic_verbs` | Python |
| AC-5 | tests/test_elements.py | `test_element_lines_parse_against_the_table`, `test_element_lines_are_rejected_without_a_usable_table`, `test_element_command_cannot_bypass_confirmation` | Python |
| AC-6 | tests/test_instant.py | `test_grammar_matches`, `test_everything_else_goes_to_the_model`, `test_again_and_a_little_more_only_within_15_s_of_a_scroll`, `test_instant_runs_through_gate_and_mode`, `test_done_check_scroll_down_text_to_posted_event_under_50_ms_no_network` | Python |
| AC-7 | tests/test_instant_browser_only.py; tests/test_instant_shortcuts.py | `test_browser_shortcuts_run_locally_in_a_browser`, `test_browser_shortcuts_go_to_the_model_outside_a_browser`, `test_undo_stays_global`; `test_shortcut_phrases_map_to_one_chord_per_platform` | Python |
| AC-8 | tests/test_open_links.py; tests/test_open_links_release_checks.py | `test_unknown_scheme_never_falls_back_to_a_planner`, `test_malformed_link_is_rejected`, `test_tld_list_is_the_iana_root_zone`; `test_must_deny_schemes`, `test_must_deny_malformed_or_extra_mail_fields`, `test_must_allow_web_links_and_mail_drafts` | Python |
| AC-9 | tests/test_coordinates.py; tests/test_model_space_qwen35_holo_1509.py | `test_grid_points_land_on_the_fixture_in_the_full_frame`, `test_grid_points_land_on_the_fixture_in_the_app_crop`, `test_pixels_space_is_unchanged`, `test_unknown_space_is_refused`, `test_grid_without_frame_size_is_refused`; `test_config_override_still_wins` | Python |
| AC-10 | tests/test_stream_repeats.py | `test_unreliable_delivery_comes_out_once_and_in_order`, `test_the_brain_runs_each_line_once_from_an_unreliable_provider`, `test_a_reply_that_starts_over_with_another_plan_stops_the_turn` | Python |
| AC-11 | tests/test_model_blip_retry.py; tests/test_unreadable_reply_retry.py | `test_a_blip_before_any_line_is_planned_once_more`, `test_two_blips_in_a_row_stop_with_a_next_step`, `test_never_again_once_a_line_of_the_turn_went_out`, `test_retry_after_is_honoured_up_to_five_seconds`; `test_a_second_unreadable_reply_for_the_same_turn_stops_with_a_clear_message` | Python |
| AC-12 | tests/test_planner_repeats.py; tests/test_refused_turns_stop_1226.py; tests/test_drive_draw_and_turns.py | `test_a_failed_done_check_does_not_reset_repeated_clicks`; `test_a_planner_that_only_writes_refused_lines_stops_early`; `test_drive_gets_ten_turns_and_other_modes_keep_six`, `test_a_negative_max_turns_is_refused` | Python |
| AC-13 | tests/test_platform.py | `test_a_windows_session_plans_ctrl_end_to_end`, `test_gate_uses_the_clients_platform_not_the_brains`, `test_session_create_reads_the_platform` | Python |
| AC-14 | clients/brain/lines/tests/parity.rs; clients/brain/lines/tests/act_parity.rs; tests/test_lines_parity_fixture.py | `every_line_parses_like_python`, `key_names_match_python`; `event_plans_match_python`, `element_tables_match_python`, `draw_budgets_match_python`; `test_every_line_parses_the_same` | Rust, Python |
| AC-15 | tests/test_act.py | `test_retina_mapping_to_points`, `test_secondary_display_with_negative_origin`, `test_click_double_and_buttons`, `test_press_combo_flags_and_order`, `test_drag_has_down_moves_up`, `test_parse_combo_plus_and_safety` | Python |
| AC-16 | tests/test_act.py; tests/test_brain.py; tests/test_let_go_where_pressed.py | `test_executor_dry_run_records_and_honours_killswitch`, `test_failed_chord_releases_only_posted_keys`; `test_cancelled_run_releases_held_input`; `test_an_act_batch_that_holds_the_mouse_lets_go_where_it_went_down` | Python |
| AC-17 | tests/test_windows_input.py; tests/test_windows_drive_type_pacing.py | `test_mouse_move_is_absolute_virtual_desk_and_tagged`, `test_key_events_use_virtual_keys_scan_codes_and_tags`, `test_typing_sends_one_character_per_call_with_the_measured_pause`; `test_1000_characters_pass_and_1001_are_refused` | Python |
| AC-18 | tests/test_act.py | `test_live_typing_ignores_earlier_input_and_its_own_tagged_events`, `test_live_typing_stops_on_esc_twice_during_the_last_chunk` | Python |
| AC-19 | tests/test_cli_refocus.py | `test_a_keyboard_line_after_a_prompt_is_sent_only_once_the_target_is_in_front`, `test_a_target_that_does_not_come_back_refuses_the_line_and_types_nothing` | Python |
| AC-20 | tests/test_background_recovery.py; app/Tests/FreediveClientTests/InstantClientTests.swift | `test_copy_sends_the_region_of_the_frame_as_a_picture`, `test_copy_grammar`; `copyPutsThePictureOnTheClipboardOnlyWhenActing` | Python, Swift |
| AC-21 | tests/test_background_open_note.py; app/Tests/FreediveClientTests/InstantClientTests.swift | `test_background_open_says_the_app_stays_behind_and_keys_go_to_it`, `test_no_note_when_the_open_does_not_leave_an_app_behind`; `backgroundLinksRouteToTheHandlerWithoutActivatingIt` | Python, Swift |
| AC-22 | tests/test_cli_task_input.py; tests/test_firstrun.py; tests/test_windows_policy.py | `test_empty_run_stops_before_confirmation_or_session_setup`; `test_cli_refuses_live_with_scripted_model`; `test_windows_cannot_disable_live_hooks` | Python |
| AC-23 | tests/test_confirm_typeahead.py | `test_the_live_prompt_ignores_live_typed_before_it`, `test_the_live_prompt_still_takes_live_typed_after_it` | Python |
| AC-24 | app/Tests/FreediveCoreTests/ParserTests.swift; app/Tests/FreediveClientTests/ClientTests.swift | `basicVerbs`, `lenientForms`, `rejections`, `streamingLineParser`; `dryRunPlansButPostsNothing`, `wireModeCannotUpgradeInput` | Swift |
| AC-25 | app/Tests/FreediveCoreTests/ElementTableTests.swift; app/Tests/FreediveClientTests/AXSearchTests.swift | `tableListsActionableFirstInReadingOrderAndCaps`, `staleCheckComparesRoleNameAndFrame`, `elementLinesParseLikeThePythonGrammar`; `secureFieldsAreNeverListed` | Swift |
| AC-26 | app/Tests/FreediveClientTests/ClientTests.swift; tests/test_act.py | `keyboardLayoutResolvesNamedKeysToFixedCodes`, `keyboardLayoutResolvesShiftedAndOptionPunctuationOverKeypad`; `test_layout_shifted_and_option_punctuation` | Swift, Python |
| AC-27 | app/Tests/FreediveCoreTests/OpenCommandTests.swift; app/Tests/FreediveClientTests/ApplicationNamesTests.swift | `resolvesFoldersAndApps`, `refusesFilesMissingThingsAndTraversal`; `ambiguousIdentityIsRefusedNotHandedToATranslation`, `exactLocalizedNameResolvesOnlyOneBundle` | Swift |
| AC-28 | app/Tests/FreediveCoreTests/ElementTableTests.swift; tests/test_brain.py | `elementCommandsPlanNoOSEvents`; `test_target_decider_sees_the_newest_frame` (stubs `ax_chain`) | Swift, Python |

## 12. Implementation status

- Status: Completed. Shipped. Every AC above is mapped to an automated test; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: BRN-01, BRN-02, BRN-03, BRN-04, BRN-05, BRN-06, BRN-07, BRN-08, BRN-10, BRN-11, BRN-12, BRN-13, BRN-25, ACT-01, ACT-02, ACT-03, ACT-04, ACT-05, ACT-06, ACT-07, ACT-08, ACT-09, ACT-10, CLI-02, CLI-03, MAC-29, MAC-30, MAC-32, MAC-33.
- Date: 2026-12-19.
- Known gaps (not ACs):
  - Real CGEvent/SendInput posting is not exercised by the offline suites by design; the macOS e2e script `app/scripts/e2e_background.sh` covers it outside the suite (spec 025).
  - The Rust line library (BRN-25) is parity-only; shipping Rust clients use their own parser `clients/core/src/lines.rs`, which has no shared fixture.
  - The parity fixture cannot be regenerated from this tree (spec 032).
