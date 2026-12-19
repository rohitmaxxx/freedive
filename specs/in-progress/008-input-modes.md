# 008: Input modes (Dry-run, Background, Drive, Guide) and Private mode

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (brain); macOS app (all four modes); Windows and Linux clients (dry-run, background with `--private`, guide; drive refused) |
| Inventory IDs | MOD-01, MOD-02, MOD-03, MOD-05, MOD-06, MAC-04 |
| Related specs | 009-guide-drawing-and-pointing (MOD-04 Guide), 006-safety-gate-and-confirmations, 007-kill-switch-and-user-takeover, 012-brain-server-protocol-and-owner-token, 013-mcp-server, 021-windows-client, 022-linux-client |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

A session runs in one of four modes (`MODES = {"dry-run", "background", "drive", "guide"}`): Dry-run plans and maps events but posts nothing; Background (app default) acts inside the target app through accessibility or per-process events without moving the pointer; Drive uses the real mouse and keyboard and needs explicit consent; Guide explains, points and draws and never acts (spec 009). Private mode (capture `app`) is orthogonal: frames, accessibility and `open` are limited to one shared app, bound to a process, and fail closed. Mode can be switched while idle from the popover segments or MCP `freedive_set_mode`.

## 2. Business requirements

- BR-1: The safe default everywhere is Dry-run.
- BR-2: Users should be able to keep working while the agent acts (Background).
- BR-3: Driving the real mouse and keyboard requires a deliberate opt-in that only the user (through the app) can give.
- BR-4: Users can limit what the agent sees and touches to one app.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Dry-run is the default for the CLI (`run` without `--live`) and the protocol (`x-default-mode: dry-run`); `dry-run` is always added to the session's `modes`; dry-run plans and maps events and posts nothing (`observed.via: dry-run`). | `src/freedive/server/session.py` (`MODES`, `create`), `src/freedive/cli.py`, `protocol/freedive-protocol.v1.json` (`x-modes`) | MOD-01 |
| FR-2 | `validate_mode`: a mode must be in `MODES` and in the client's declared `modes`, else "mode unavailable on this client"; `drive` also needs consent, else "drive requires explicit app consent". During `session.create` this closes the socket; later it is `error bad_event`. | `src/freedive/server/session.py` | MOD-01, MOD-03 |
| FR-3 | Scripted (`fake:`) planners may act only in `dry-run`, `guide`, or `background` bound to a declared `target_app` (`scripted_ok`); otherwise `error dry_run_only`. The app's Demo provider always runs as Dry-run (or Guide). | `src/freedive/server/session.py` (`scripted_ok`), `app/Sources/FreediveCore/BrainLaunch.swift` (`effectiveMode`) | MOD-01 |
| FR-4 | Background (app default): acts in the target app through AX (press, focus, insert, value) or `CGEventPostToPid`; the pointer never moves; no takeover on user input (Esc twice still stops); system-wide shortcuts such as Spotlight are refused and the rest of the turn skipped; refusals (`no_target_app`, `background_focus`) are fed back to the planner at most 2 in a row; `done` after `open` is not checked against the front app. | `app/Sources/FreediveClient/Executor.swift`, `src/freedive/server/session.py`, `src/freedive/server/dispatch.py` | MOD-02 |
| FR-5 | Background text replacement: a Cmd+A select-all is matched only exactly with nothing held; a changed process, focus, value or range refuses the write; a secure value is never read; identical text never appends. | `app/Sources/FreediveClient/Executor.swift` | MOD-02 |
| FR-6 | Drive: real HID events to the frontmost app; needs `driveConsent` ("Allow Drive mode") sent as `drive_consent`; honoured from the owner session, or from any client only with `drive_allowed = true` in the user config (not settable from `./freedive.toml`); without consent the app runs Background (`effectiveMode`); withdrawing consent in Drive stops the run and drops to dry-run; Drive requires Input Monitoring ("Drive requires Input Monitoring"); Drive gets 10 turns. | `app/Sources/FreediveClient/EventPoster.swift`, `src/freedive/server/session.py` (`drive_consent`), `app/Sources/FreediveClient/ClientSession.swift` | MOD-03 |
| FR-7 | Private Drive: keys and shortcuts go only to the shared app; typing stops if focus leaves it; system shortcuts, Spotlight and screenshot chords are refused with the rest of the turn; held keys are released when the target leaves. | `src/freedive/server/session.py`, `app/Sources/FreediveClient/Executor.swift` | MOD-03, MOD-05 |
| FR-8 | Private mode (`capture: "app"`, key `captureMode = app`, `privateApp`): capture is bound to the process (pid plus start time), not the name; only the target's windows are kept (masked, cropped with padding); capture stops when the process exits or its pid is reused; an uncapturable target captures nothing; points over another app are refused (`off_target_window`); `open` limited to the shared app; Rust clients use the same policy. | `app/Sources/FreediveCore/CapturePlan.swift`, `clients/core/src/privacy.rs` | MOD-05 |
| FR-9 | Mode switching while idle: popover/Settings `ModeSegments` (Dry-run, Background, Drive, Guide) write key `mode`; Drive is greyed with tooltip "Turn on Allow Drive mode in Settings first" unless `driveConsent`; a change closes the session (reconnects if Live is on); MCP `freedive_set_mode` works only while idle and cannot grant Drive consent ("Only the app can grant drive consent"); without an app the MCP bridge stays dry-run. | `app/Sources/FreediveApp/Components.swift`, `src/freedive/mcp/__init__.py`, `src/freedive/server/session.py` | MOD-06, MAC-04 |
| FR-10 | Mode notes shown under the segments: Dry-run "Shows what it would do. Nothing is clicked."; Background "Acts in your apps while you keep working. Your pointer stays put."; Drive "Uses your real mouse and keyboard. Move to take over."; Guide "Explains, points and draws. You do the clicking; it never acts."; on Demo, a note that Demo always dry-runs. | `app/Sources/FreediveApp/Components.swift` | MAC-04 |

## 4. Non-functional requirements

- Mode is a wire-level invariant: the client's wire mode cannot upgrade its configured input (`wireModeCannotUpgradeInput`).
- Turn limits: 6 by default, 10 in Drive (spec 004).
- Rust clients re-check every command's mode (`clients/core/src/safety.rs` `check_mode`).

## 5. User journeys

1. New user: app starts in Background; agent types into Notes while the user keeps working in Safari; pointer never moves.
2. User wants Drive: Settings > Safety > "Allow Drive mode"; Drive segment becomes active; moving the mouse takes over.
3. User turns "Allow Drive mode" off while in Drive: mode switches to Background.
4. User picks "Private mode: one app" and Mail: frames show only Mail on black; a click outside Mail is refused.

## 6. UI requirements

- Popover and Settings > General `ModeSegments` with titles Dry-run, Background, Drive, Guide; disabled Drive tooltip text above; mode notes (FR-10).
- Settings > Safety "Allow Drive mode" ("Drive uses your real mouse and keyboard. Press Esc twice to stop.").
- Settings > Privacy and onboarding: "Whole screen" / "Private mode: one app", "App to share" picker.

## 7. API requirements

- `session.create {modes[], mode, drive_consent, capture: screen|app, target_app}`; `client.state {drive_consent}`.
- Errors: "mode unavailable on this client", "drive requires explicit app consent", `dry_run_only`, close 1008 during create.
- MCP `freedive_set_mode {mode}` → `{mode}`; control op `set_mode`.
- Headless client: `--drive-consent` required for `--mode drive` (`app/Sources/freedive-client/Connect.swift`).
- Config: `drive_allowed` (user config only; in `CWD_CONFIG_UNTRUSTED`).

## 8. Data requirements

- UserDefaults: `mode` (default `background`), `driveConsent` (default false), `captureMode` (`screen`/`app`), `privateApp`.

## 9. Security requirements

- SEC-1: Drive consent only from the owner session or `drive_allowed` in the user's own config; MCP cannot grant it.
- SEC-2: Private mode fails closed (process exit, pid reuse, uncapturable target).
- SEC-3: Scripted planners cannot act outside dry-run/guide/bound background.
- SEC-4: Withdrawing consent mid-run stops the run.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | The schema's modes equal the brain's `MODES` and the default mode is `dry-run`. | FR-1 |
| AC-2 | A full-screen dry-run session plans and posts nothing (Swift and Rust clients). | FR-1 |
| AC-3 | A scripted model never acts outside dry-run (per session, per task and per line); it may Guide. | FR-3 |
| AC-4 | Demo always gets a dry run (Guide if chosen); Drive without consent becomes Background. | FR-3, FR-6 |
| AC-5 | Background refusals are fed back and capped; Spotlight is refused in Background; `done` after a Background `open` is not checked against the front app. | FR-4 |
| AC-6 | Background select-all/replace rules hold; secure values are never read. | FR-5 |
| AC-7 | `set_mode drive` fails without consent, works after `drive_consent: true`, and withdrawing consent stops and refuses Drive again. | FR-2, FR-6, FR-9 |
| AC-8 | Another client cannot allow Drive unless `drive_allowed` is in the brain's config; asking for Drive at `session.create` is refused. | FR-6 |
| AC-9 | Private Drive refuses system shortcuts, Spotlight and screenshot chords; ordinary shortcuts run; keys go only to the shared app. | FR-7 |
| AC-10 | Capture plan matches the pid not the name, keeps only target windows, stops on exit or pid reuse, and refuses points covered by another app. | FR-8 |
| AC-11 | Rust private background session acts on the target without the pointer; private capture stops for good on pid reuse. | FR-8 |
| AC-12 | MCP `freedive_set_mode` to drive is an error; the app-less bridge refuses background and drive. | FR-9 |
| AC-13 | The wire mode cannot upgrade the configured input. | FR-1, FR-9 |
| AC-14 | The popover Drive segment is disabled with the tooltip unless `driveConsent`; a mode change closes and reopens the session. | FR-9, FR-10 |
| AC-15 | A Drive session without Input Monitoring is refused with "Drive requires Input Monitoring". | FR-6 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_protocol_spec.py | `test_media_header_and_modes_match_the_brain` | Python |
| AC-2 | app/Tests/FreediveClientTests/ClientTests.swift; clients/core/tests/session_fake.rs | `dryRunPlansButPostsNothing`; `full_screen_dry_run_plans_and_posts_nothing` | Swift, Rust |
| AC-3 | tests/test_firstrun.py; tests/test_guide.py | `test_scripted_model_never_acts_outside_dry_run`, `test_per_task_scripted_provider_refused_outside_dry_run`, `test_scripted_sink_refuses_each_line_outside_dry_run`; `test_scripted_planner_may_guide` | Python |
| AC-4 | app/Tests/FreediveCoreTests/BrainLaunchTests.swift; app/Tests/FreediveCoreTests/GuideParserTests.swift | `demoModelAlwaysGetsADryRun`; `scriptedProviderMayGuide` | Swift |
| AC-5 | tests/test_background_recovery.py; tests/test_issue86_background_done.py | `test_no_target_app_in_background_is_feedback_and_the_planner_recovers`, `test_refusals_in_a_row_are_capped`; `test_background_refuses_spotlight_and_skips_the_rest_of_the_turn`, `test_background_done_after_open_is_not_checked_against_the_front_app` | Python |
| AC-6 | app/Tests/FreediveClientTests/BackgroundSelectAllTests.swift | `onlyAnExactSelectAllWithoutHeldInputMatches`, `changedProcessFocusValueOrRangeRefusesTheWrite`, `replacingIdenticalTextNeverAppends`, `secureValueIsNeverRead` | Swift |
| AC-7 | tests/test_server.py | `test_consent_confirmation_and_revocation` | Python |
| AC-8 | tests/test_owner_token.py | `test_another_client_cannot_turn_confirmations_off_or_allow_drive`, `test_another_client_asking_for_drive_at_session_create_is_refused`, `test_drive_allowed_in_the_brains_config_lets_other_clients_ask_for_drive` | Python |
| AC-9 | tests/test_private_drive_shortcuts.py; app/Tests/FreediveClientTests/ClientTests.swift | `test_private_drive_refuses_system_shortcuts_and_screenshots`, `test_spotlight_is_refused_in_private_drive`, `test_ordinary_shortcuts_still_run`; `privateDriveSendsShortcutsToTheSharedAppOnly`, `privateDriveStopsTypingWhenFocusMovesBetweenChunks` | Python, Swift |
| AC-10 | app/Tests/FreediveCoreTests/CapturePlanTests.swift | `capturableMatchesThePidNotTheName`, `maskKeepsOnlyTheTargetWindowsOnThisDisplay`, `captureStopsWhenTheBoundProcessExitsOrItsPidIsReused`, `offWindowRefusesPointsCoveredByAnotherApp`, `uncapturableTargetAppCapturesNothing` | Swift |
| AC-11 | clients/core/tests/session_fake.rs | `private_background_session_acts_on_the_target_without_the_pointer`, `private_capture_stops_for_good_when_the_pid_is_reused` | Rust |
| AC-12 | tests/test_server.py; tests/test_mcp_tool_errors.py | `test_sdk_tools`, `test_fallback_starts_capture_and_simulates`; (file, parametrized over `freedive_set_mode`) | Python |
| AC-13 | app/Tests/FreediveClientTests/ClientTests.swift | `wireModeCannotUpgradeInput` | Swift |
| AC-14 | none found | - | manual |
| AC-15 | none found | - | manual |

## 12. Implementation status

- Status: In progress. Shipped. AC-1 to AC-13 are mapped to automated tests and verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: MOD-01, MOD-02, MOD-03, MOD-05, MOD-06, MAC-04 (MOD-04 Guide is specified in spec 009).
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-14 | View-level behaviour of `ModeSegments` (`FreediveApp/Components.swift`); docs list only the `effectiveMode` logic test (`BrainLaunchTests`). | A Swift view/state test, or a manual check in the running app. |
| AC-15 | `ClientSession.start` disconnect with "Drive requires Input Monitoring" has no test (macos-app-features §10 "none found"). | A `ClientSession` test with Input Monitoring reported as denied, or a manual check on a Mac without the grant. |

Known gaps (not ACs): Drive mode is unreachable in the Windows and Linux clients (`parse_args` refuses `--mode drive`; feature-inventory open question 3). History "Replay in Dry-run" permanently switches the global mode (macos-app-features inconsistency 6). Input Monitoring is not listed among permission rows (inconsistency 7).
