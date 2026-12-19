# 014: Background tasks, routines and history

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (brain task store and routines); CLI on macOS and Windows; History UI on macOS |
| Inventory IDs | TSK-01, TSK-02, TSK-03, TSK-04, TSK-05, SAF-13, MAC-22 |
| Related specs | 012-brain-server-protocol-and-owner-token, 013-mcp-server, 016-macos-settings-and-popover, 006-safety-gate-and-confirmations |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

Freedive tracks every request as a task: active, queued, done or stopped, with notes and history, in a SQLite store owned by the brain. The planner manages tasks with `task add/activate/done` and `note` lines, clients steer them with `task.activate`, `task.dismiss` and `task.finish`, and the brain reports each change as `task.updated`. The Mac app keeps its own task history (`history.json`) with per-action timing and shows it in the History window. Routines are named, session-only plans that the brain can replay, and every replay goes through the gate again.

## 2. Business requirements

- BR-1: Users and calling agents can see what Freedive is doing, what it did, and how each task ended.
- BR-2: Several requests can wait in a queue without losing the active one.
- BR-3: A task id never points at a different task, even across reconnects and brain restarts.
- BR-4: Replaying a saved plan is never less safe than planning it fresh.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | The task store (`<data_dir>/tasks.sqlite`, tables `tasks`, `notes`, `history`) keeps tasks with status `active`, `queued` or `done` plus a stopped flag, notes per task and history rows. Adding a second task queues it; activating one queues the previous active task in one transaction. Its folder is created 0700. | `src/freedive/tasks/__init__.py` (`TaskStore`), `src/freedive/datadir.py` (`TASKS_FILE`) | TSK-01 |
| FR-2 | Planner lines `task add "..."`, `task activate N`, `task done`, `note "..."` change the store; a `note` waits for the client's acknowledgement and keeps its original target. | `src/freedive/commands.py`, `src/freedive/server/session.py` | TSK-02 |
| FR-3 | Client events `task.activate` (restart, keeping origin), `task.dismiss` (stopped and done), `task.finish` (done); unknown ids are `bad_event`. The brain sends `task.updated {task_id, state, title, notes, routine, origin}` when state, stopped flag, origin or notes change, covering both sides of a switch, and retries only the undelivered task. | `src/freedive/server/session.py` | TSK-02 |
| FR-4 | Task ids come from one brain-wide counter (`_task_id_start`, separate ranges per hub) so ids are unique across sessions and restarts. Failures are named plainly: each status has its own one-line, bounded message; model errors name the model; proxy passwords are hidden; `stuck` never repeats typed text; `asked` is noted, not an error. | `src/freedive/server/__init__.py`, `src/freedive/server/session.py` | TSK-03 |
| FR-5 | `freedive run` uses the store for its own task history: a new request never uses the previous task for notes, another CLI process cannot redirect a pending note, an unfinished task can be reactivated, and an empty run stops before confirmation or session setup. | `src/freedive/cli.py` | TSK-04 |
| FR-6 | The Mac app's `TaskBook` records task updates and per-command steps with their clocks, keyed per session run, keeps the newest 200 finished records plus this session's unfinished ones, and still loads older `history.json` files. A restarted brain starts a new record for the same task id. | `app/Sources/FreediveApp/AppState.swift` (`TaskBook`) | TSK-05 |
| FR-7 | History window (780 x 520): sidebar grouped Today / Yesterday / Earlier; "Search tasks" filters titles case-insensitively with surrounding whitespace trimmed ("No tasks yet", "No tasks match your search"); detail header with day, time, mode, actions, duration and waited time; clock legend See, Send, Think, Act, App, Check with "Waited for you" hatch; per-action bars; **Replay in Dry-run** (sets mode `dry-run` and sends the title with `replay: true`, never remembered); **Copy log** ("line \t N.NN s" per step). | `app/Sources/FreediveApp/HistoryView.swift` | MAC-22 |
| FR-8 | Routines: with the `routines` capability, `routines.set` (max 32 routines, name max 80 chars, 1-40 steps of `press`/`focus`/`type`/`plan` with `role` and `label`) replaces the session's routines without starting a task. Only the request and portable element references are recorded, never raw commands or AX values; sensitive typing disqualifies a task; replay resolves steps on the current elements with zero planner requests, asks again for every risky press, hands changed labels back to normal planning, and stops on Esc twice. `task.updated.routine` offers a candidate only for successful user tasks in Private mode. | `src/freedive/server/routines.py`, `src/freedive/tasks/routines.py` | SAF-13 |

## 4. Non-functional requirements

- History retention: 200 finished records (app); the brain store has no cap.
- `routines.set` errors name the routine, step and field; a bad registration is atomic.
- Notes published to the planner: only the last eight tasks in task order for live status.
- Tests are offline (in-memory or temp SQLite, fake planner).

## 5. User journeys

1. User asks two things in a row: the second is queued; when the first finishes the second becomes active; the popover "Now" card and Recent update from `task.updated`.
2. User opens History, searches "chrome", reads per-action clocks, clicks **Replay in Dry-run**: the global mode becomes Dry-run and the task runs without being remembered.
3. An MCP caller polls a task id after the app reconnects: it gets "unknown task", not someone else's task.
4. A routine saved in Private mode is replayed by name; a Send press asks again.

## 6. UI requirements

History window strings: "Search tasks", "No tasks yet", "No tasks match your search", "Today", "Yesterday", "Earlier", "Waited for you", **Replay in Dry-run**, **Copy log**. Popover task cards are in spec 016.

## 7. API requirements

- Wire: `task.activate`, `task.dismiss`, `task.finish` (`task_id` int or string); `task.updated` (`state` `active`/`queued`/`done`/`stopped`, `origin` `user`/`model`); `routines.set`; `input.text.append` with `replay`, `routine_only`.
- Planner grammar: `task add "TEXT"`, `task activate N`, `task done`, `note "TEXT"`.
- MCP views of tasks: spec 013.

## 8. Data requirements

| Data | Location | Notes |
|---|---|---|
| Task store | `~/.freedive/tasks.sqlite` (`data_dir`, `FREEDIVE_DATA_DIR`) | Folder 0700; tables `tasks`, `notes`, `history` |
| App history | `~/Library/Application Support/Freedive/history.json` | 200 finished records; older formats still load |
| Routines | Session memory only | Never persisted; no cross-session catalogue |

## 9. Security requirements

- SEC-1: Routine replay is gated again; a yes given while recording is not saved.
- SEC-2: No client can upload command lines or typed values through `routines.set`; credentials in the request disqualify it.
- SEC-3: Routines are not reachable through History or MCP.
- SEC-4: Failure messages are bounded, single-line and redact proxy passwords.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Adding a second task queues it; activating it queues the first; notes attach to the active task; unknown ids return none. | FR-1 |
| AC-2 | The task store creates a private data folder, tightens a folder others can only read, and refuses one others can write. | FR-1 |
| AC-3 | Planner task and note lines parse to their operations. | FR-2 |
| AC-4 | A note waits for acknowledgement, keeps its target, and a stop while it is pending is handled. | FR-2 |
| AC-5 | `task.dismiss`, `task.activate` and `task.finish` change state and emit `task.updated`; finish ends `completed`, dismiss ends `stopped`. | FR-3 |
| AC-6 | Updates include both sides of a switch and note/origin changes; only the undelivered task is retried. | FR-3 |
| AC-7 | Ids keep counting across many reconnects and brain restarts, from separate ranges per hub. | FR-4 |
| AC-8 | Each status has its own bounded one-line message; unexpected exceptions are named; proxy passwords are hidden; `asked` is not an error. | FR-4 |
| AC-9 | The CLI never reuses the previous task for notes, cannot be redirected by another process, can reactivate an unfinished task, and stops an empty run before setup. | FR-5 |
| AC-10 | `TaskBook` keeps only the newest finished runs without dropping pending ones, starts a new record after a brain restart, loads older history files, and ignores stale steps and clocks. | FR-6 |
| AC-11 | History search trims surrounding whitespace, and the detail ignores a selection hidden by search. | FR-7 |
| AC-12 | Replay in Dry-run is sent as a replay and never remembered. | FR-7 |
| AC-13 | The History sidebar groups tasks under Today, Yesterday and Earlier. | FR-7 |
| AC-14 | **Copy log** puts one "line \t N.NN s" row per step on the pasteboard. | FR-7 |
| AC-15 | A saved routine replays on the current elements with zero planner requests; changed labels hand the rest to planning; Esc and busy are handled. | FR-8 |
| AC-16 | Every replay of a risky press asks again; a routine cannot type credentials or its own text. | FR-8 |
| AC-17 | Only the request and portable references are recorded; sensitive typing disqualifies the task; a modified file cannot supply commands. | FR-8 |
| AC-18 | `routines.set` errors name the list, entry, field and step; duplicates and limits are reported. | FR-8 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_safety_tasks_capture.py; tests/test_task_queries.py | `test_task_store`; `test_summary_fetches_only_unfinished_tasks_in_id_order`, `test_session_notes_skip_unrelated_tasks` | Python |
| AC-2 | tests/test_data_dir.py | `test_task_store_creates_a_private_data_dir`, `test_brain_tightens_a_dir_others_could_only_read`, `test_brain_still_refuses_a_dir_others_could_write` | Python |
| AC-3 | tests/test_commands.py | `test_basic_verbs` | Python |
| AC-4 | tests/test_task_note_ack.py | `test_note_waits_for_acknowledgement`, `test_note_keeps_the_original_target_while_waiting`, `test_stop_while_a_note_is_pending` | Python |
| AC-5 | tests/test_server.py; tests/test_mcp_task_outcome.py | `test_confirmation_approval_and_task_events`; `test_the_user_closing_an_asked_task_ends_needs_input`, `test_activating_a_second_task_queues_the_first_in_one_step` | Python |
| AC-6 | tests/test_task_updates.py | `test_updates_include_both_sides_of_a_switch_and_note_and_origin_changes`, `test_retry_only_the_undelivered_task`, `test_note_added_during_delivery_survives_cancellation` | Python |
| AC-7 | tests/test_task_ids_across_sessions.py | `test_ids_keep_counting_across_many_reconnects`, `test_an_id_from_before_a_brain_restart_never_answers_for_a_newer_task`, `test_hubs_get_numeric_json_safe_ids_from_separate_ranges` | Python |
| AC-8 | tests/test_task_failure_messages.py; tests/test_task_asked.py | `test_each_status_has_its_own_message`, `test_message_is_bounded`, `test_unexpected_exception_is_named_not_hidden`, `test_planner_proxy_error_hides_the_password`, `test_stuck_never_repeats_typed_text`; `test_asked_is_noted_not_an_error` | Python |
| AC-9 | tests/test_cli_task_history.py; tests/test_cli_task_input.py | `test_new_request_never_uses_the_previous_task_for_notes`, `test_another_cli_process_cannot_redirect_a_pending_note`, `test_an_unfinished_task_can_be_explicitly_reactivated`; `test_empty_run_stops_before_confirmation_or_session_setup` | Python |
| AC-10 | app/Tests/FreediveAppTests/TaskBookTests.swift | `taskHistoryRetainsOnlyNewestFinishedRunsWithoutDroppingPendingRuns`, `aRestartedBrainStartsANewRecordForTheSameTaskID`, `olderHistoryFilesStillLoad`, `stepsAndClocksIgnoreStaleRecordsFromHistory` | Swift |
| AC-11 | app/Tests/FreediveAppTests/HistoryViewTests.swift | `historySearchIgnoresLeadingAndTrailingWhitespace`, `historyDetailIgnoresASelectionHiddenBySearch` | Swift |
| AC-12 | app/Tests/FreediveClientTests/CompanionClientTests.swift; tests/test_companion.py | `historyReplayIsSentAsAReplayAndNeverRemembered`; `test_history_replay_is_never_a_user_task` | Swift, Python |
| AC-13 | none found | - | manual |
| AC-14 | none found | - | manual |
| AC-15 | tests/test_routines.py | `test_save_then_replay_uses_the_current_elements_and_zero_planner_requests`, `test_changed_label_hands_only_the_remaining_work_to_normal_planning`, `test_escape_and_busy_during_replay` | Python |
| AC-16 | tests/test_routine_replay_asks_again.py | `test_every_replay_of_a_risky_press_asks_again`, `test_a_yes_given_while_recording_is_not_saved_and_replay_asks_again`, `test_a_routine_cannot_type_credentials_or_its_own_text`, `test_esc_twice_during_a_replay_stops_before_the_next_step` | Python |
| AC-17 | tests/test_routine_steps.py | `test_record_only_the_request_and_portable_references`, `test_sensitive_typing_disqualifies_the_whole_task_and_cannot_replay`, `test_a_modified_file_cannot_supply_arbitrary_commands_or_typed_values` | Python |
| AC-18 | tests/test_routine_errors.py | `test_the_list_itself_is_named`, `test_a_bad_step_names_the_routine_and_the_step`, `test_a_duplicate_names_the_name_and_both_entries`, `test_the_limit_says_how_many_arrived` | Python |

## 12. Implementation status

- Status: In progress. Shipped. AC-1 to AC-12 and AC-15 to AC-18 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: TSK-01, TSK-02, TSK-03, TSK-04, TSK-05, SAF-13, MAC-22.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-13 | No test found for the Today/Yesterday/Earlier grouping in `HistoryView.swift` (logic sits inside the view). | A Swift test on the grouping function with fixed dates, or a `--shot history` screenshot check. |
| AC-14 | No test found for **Copy log** (docs/features/macos-app-features.md section 7: "none found"). | A Swift test that reads the pasteboard after the action. |

Known gaps (not ACs):
- No shipped client advertises the `routines` capability, so routines run only in tests today (docs/features/feature-inventory.md, open question 1).
- **Replay in Dry-run** switches the global mode for good (docs/features/macos-app-features.md, inconsistency 6).
