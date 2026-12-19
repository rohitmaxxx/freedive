# 007: Kill switch and user takeover

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (brain logic); macOS (CLI CGEventTap, app InputTap), Windows (CLI LL hooks); Rust clients in specs 021/022 |
| Inventory IDs | SAF-08, SAF-09, SAF-10, MAC-31 |
| Related specs | 006-safety-gate-and-confirmations, 008-input-modes, 021-windows-client, 022-linux-client |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The user can always stop the agent. Pressing Esc twice within 1 s stops everything and releases held keys and buttons, in every mode and even when idle. In Drive and Dry-run, any real key, click, scroll or deliberate pointer motion while the agent is busy interrupts it (takeover), judged with a pointer tolerance. The agent's own posted events carry a tag and are ignored. Only one agent may act on the computer at a time, enforced by an exclusive lock file.

## 2. Business requirements

- BR-1: A user must be able to stop an acting agent instantly from any app, without finding a window.
- BR-2: Touching the mouse or keyboard must hand control back to the user (Drive).
- BR-3: The agent must not mistake its own input for the user's.
- BR-4: Two agents must never fight over the same mouse and keyboard.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | `KillSwitch`: an Esc key-down within `window_s` = 1.0 s of the previous one triggers a stop with reason "Esc pressed twice"; a slower pair does not. The flag is thread-safe and sticky. | `src/freedive/safety/killswitch.py` | SAF-08 |
| FR-2 | A stop cancels the run, skips queued lines and releases held keys and buttons (a held mouse lets go where it went down); a stop that lands between gate and post sends nothing; a yes given after a stop sends nothing. | `src/freedive/brain/loop.py`, `src/freedive/act/executor.py`, `src/freedive/server/dispatch.py` | SAF-08 |
| FR-3 | CLI input monitor: listen-only CGEventTap on macOS, low-level keyboard/mouse hooks on Windows; events tagged by the agent are ignored; user input interrupts a live run; the keys that answer a terminal confirmation are not a takeover; a key is judged by when it was pressed. | `src/freedive/act/interrupt.py`, `src/freedive/act/interrupt_win.py` | SAF-09 |
| FR-4 | `freedive run --live` refuses to start ("refusing --live without the input monitor") when the monitor cannot be installed; without `--live` it warns that Esc x2 and interruption are off. | `src/freedive/cli.py` (`_run_async`) | SAF-09 |
| FR-5 | Client stop reaches the brain as `computer.input.nack {scope: user-input\|escape\|permission, cmd_ids, released}`; the brain calls `Session.stop()`, drops pending commands and needs a fresh frame; `escape` also stops Live. | `src/freedive/server/session.py` | SAF-08, SAF-09 |
| FR-6 | One acting agent per computer: an exclusive lock `~/.freedive/acting.lock` (`flock` / `msvcrt.locking`), fixed per user and not affected by `--data-dir`; live runs and routine replays take it; dry-run and Guide do not; a second holder is refused (`agent_acting`), an unwritable home is refused with a plain message (`acting_lock`). | `src/freedive/safety/acting.py` | SAF-10 |
| FR-7 | macOS app: listen-only `InputTap` feeds `KillSwitch` (Esc twice, always on, cannot be changed) and `InputArbiter` (interrupts only when busy; ignores own tagged events and repeated modifier state; a real modifier press or release takes over). | `app/Sources/FreediveClient/InputTap.swift`, `app/Sources/FreediveCore/Safety.swift` | MAC-31 |
| FR-8 | Pointer tolerance `pointerTolerance`: `sensitive` (stops on two events), `standard` (default; counts events at any distance), `assistive` (ignores drift below 48 points); only motion is tolerant, clicks, keys and Esc always stop; used in Drive and Dry-run; Background keeps Standard and never takes over (Esc twice still stops). | `app/Sources/FreediveCore/Safety.swift` (`PointerTolerance`) | MAC-31 |
| FR-9 | Takeover during planning stops pending planning before the first command; typing during Guide, Background or a confirmation does not cancel the task. Esc once stops speaking and clears drawings (not a kill). | `app/Sources/FreediveClient/ClientSession.swift` | MAC-31 |

## 4. Non-functional requirements

- Kill window 1.0 s; listen-only taps and hooks never swallow events.
- Agent tag: macOS `Freedive.eventTag = 0x05C7_D1FE`; Windows `dwExtraInfo` tag `OUR_TAG`.
- Tests never synthesize real user input; the Windows hook smoke test installs and removes the hook only (Windows-only).

## 5. User journeys

1. Agent is typing in Drive; the user presses Esc twice: typing stops mid-chunk, held keys are released, the label goes to "Paused"/"Listening".
2. User grabs the mouse during a Drive run: the arbiter interrupts; the brain receives `computer.input.nack {scope: "user-input"}` and stops.
3. A second `freedive run --live` starts while the app acts: it exits with "another agent is acting".

## 6. UI requirements

- CLI: "input tap on: Esc twice within 1 s stops everything; your input pauses the agent", "KILL SWITCH: Esc x2, stopping", warning when the monitor is off.
- macOS Settings > Safety: read-only "Stop: Esc twice, always on"; "Pointer tolerance: Sensitive / Standard / Assistive" (spec 016). Shortcuts pane shows "Esc Esc" read-only.
- Onboarding practice: "Press Esc twice to stop everything, any time." (spec 015).

## 7. API requirements

- Wire: `computer.input.nack`; `computer.label.updated` `Paused`/`Listening` (clients drop pending commands and release held input); error codes `agent_acting`, `acting_lock`.
- CLI: `run --no-tap` disables the monitor (dry-run only on Windows).
- `session.create` / UserDefaults `pointerTolerance` (reconnects on change).

## 8. Data requirements

- `~/.freedive/acting.lock` (exclusive lock, per user).
- UserDefaults `pointerTolerance` (`sensitive`/`standard`/`assistive`).

## 9. Security requirements

- SEC-1: Taps are listen-only; agent events are tagged and ignored by takeover (residual risk: another process posting with the same tag, threat model T7).
- SEC-2: Release of held input happens on every stop path.
- SEC-3: Live terminal runs must not start without a working monitor.
- SEC-4: The acting lock path is fixed and not redirectable by config.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Esc twice within 1 s triggers the kill switch; a slower pair does not; tagged events are ignored by the monitor. | FR-1, FR-3 |
| AC-2 | The kill switch stops a planner run and a dry-run executor. | FR-1, FR-2 |
| AC-3 | Live typing stops on Esc twice during the last chunk and ignores its own tagged events. | FR-2, FR-3 |
| AC-4 | A stop between dispatch entry and post sends nothing; a yes after stop sends nothing; the let-go after a stop still runs. | FR-2 |
| AC-5 | Confirmation-answer keys are not a takeover; another key just after the prompt is; a key is judged by its press time. | FR-3 |
| AC-6 | User takeover during CLI typing stops the line and the queued Enter; Esc twice mid-drag lets go where the mouse went down. | FR-2, FR-3 |
| AC-7 | A `computer.input.nack` stops pending work and requires a fresh frame. | FR-5 |
| AC-8 | The acting lock refuses a second holder, holds while a live run acts, is not taken by dry-run or Guide, is fixed per user, and reports an unwritable home plainly. | FR-6 |
| AC-9 | macOS `KillSwitch` fires on Esc twice within one second even when idle; the arbiter interrupts only when busy, ignores own tagged events and jitter, and takes over on a real modifier change. | FR-7 |
| AC-10 | Pointer tolerances behave as specified; Background keeps Standard; takeover uses the tolerance in Drive and Dry-run only. | FR-8 |
| AC-11 | Takeover stops pending planning before the first command; typing during Guide, Background or a confirmation does not cancel. | FR-9 |
| AC-12 | Windows LL hook event filtering recognises Esc (`VK_ESCAPE`) and the agent tag; hooks install and stop cleanly. | FR-3 |
| AC-13 | `run --live` exits 2 with "refusing --live without the input monitor" when the monitor fails to install. | FR-4 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_act.py | `test_input_monitor_logic` | Python |
| AC-2 | tests/test_brain.py; tests/test_act.py | `test_kill_switch_stops_run`; `test_executor_dry_run_records_and_honours_killswitch` | Python |
| AC-3 | tests/test_act.py | `test_live_typing_stops_on_esc_twice_during_the_last_chunk`, `test_live_typing_ignores_earlier_input_and_its_own_tagged_events`, `test_live_typing_honours_a_stop_even_during_the_last_chunk` | Python |
| AC-4 | tests/test_stop_before_send.py | `test_a_stop_between_dispatch_entry_and_post_sends_nothing`, `test_a_yes_given_after_stop_sends_nothing`, `test_the_let_go_after_a_stop_still_runs` | Python |
| AC-5 | tests/test_stop_before_send.py | `test_the_keys_that_answer_a_terminal_confirmation_are_not_a_takeover`, `test_any_other_key_just_after_the_prompt_closes_is_a_takeover`, `test_a_key_is_judged_by_when_it_was_pressed_not_when_the_loop_handles_it` | Python |
| AC-6 | tests/test_cli_stops_on_refusal.py | `test_user_takeover_during_typing_stops_the_line_and_queued_enter`, `test_esc_twice_mid_drag_lets_go_where_the_mouse_went_down` | Python |
| AC-7 | tests/test_server.py | `test_nack_stops_pending_and_requires_fresh_frame` | Python |
| AC-8 | tests/test_acting_lock.py | `test_a_second_holder_is_refused_and_the_lock_is_let_go`, `test_a_live_run_holds_the_lock_while_it_acts`, `test_dry_run_and_guide_do_not_take_it`, `test_the_lock_is_fixed_per_user_not_per_data_dir`, `test_an_unwritable_home_refuses_with_a_plain_message` | Python |
| AC-9 | app/Tests/FreediveCoreTests/SafetyTests.swift; app/Tests/FreediveClientTests/ClientTests.swift | `escapeTwiceWithinOneSecond`, `escapeTwiceKillsEvenWhenIdle`, `arbiterInterruptsOnUserInputOnlyWhenBusy`, `arbiterIgnoresOwnTaggedEvents`, `smallMouseJitterDoesNotInterrupt`, `realModifierPressOrReleaseStillTakesOver`; `tapIgnoresRepeatedModifierStateButNotARealPress` | Swift |
| AC-10 | app/Tests/FreediveCoreTests/PointerToleranceTests.swift; app/Tests/FreediveClientTests/InstantClientTests.swift | `sensitiveStopsOnTwoEvents`, `standardCountsEventsAtAnyDistance`, `assistiveIgnoresDriftBelow48Points`, `onlyMotionChangesClicksKeysAndEscStillStop`, `backgroundKeepsStandard`; `takeoverUsesTheToleranceInDriveAndDryRunOnly` | Swift |
| AC-11 | app/Tests/FreediveClientTests/PlanningTakeoverTests.swift | `stopPendingPlanningBeforeTheFirstCommand`, `takeoverUsesTheExistingInputThresholdAndStopsLateCommands`, `typingDuringGuideBackgroundOrConfirmationDoesNotCancelTheTask` | Swift |
| AC-12 | tests/test_windows_hook.py | `test_keyboard_event_filtering`, `test_mouse_event_filtering`, `test_esc_keycode_is_windows_vk_escape`, `test_hooks_install_and_stop_cleanly` | Python (Windows-only, skipped elsewhere) |
| AC-13 | none found | - | manual |

## 12. Implementation status

- Status: In progress. Shipped. AC-1 to AC-11 are mapped to automated tests and verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: SAF-08, SAF-09, SAF-10, MAC-31.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-12 | `tests/test_windows_hook.py` is marked `skipif(sys.platform != "win32")`; it runs only when the Python suite runs on Windows (CI `python` job on windows-latest). Not confirmed for the 2026-12-19 run. | A Windows run of the Python suite. |
| AC-13 | No test found for the `monitor.error` branch in `src/freedive/cli.py` that refuses `--live`. | A new test that stubs `UserInputMonitor` with `error` set and asserts exit 2 and the message. |

Known gaps (not ACs): real CGEventTap installation needs Input Monitoring on a real Mac and is not exercised by the suites; `freedive run --live --no-tap` is accepted on macOS (threat model T7); Input Monitoring is not listed among the app's permission rows although Drive needs it (macos-app-features inconsistency 7).
