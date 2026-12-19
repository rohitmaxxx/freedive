# 003: Screen capture and frame gating

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | macOS (app and CLI), Windows (CLI); brain frame intake on all |
| Inventory IDs | CAP-01, CAP-02, CAP-03, CAP-04, CAP-05, CAP-06, MAC-27, MAC-28, CLI-06 |
| Related specs | 004-planner-line-protocol-and-command-vocabulary, 008-input-modes, 012-brain-server-protocol-and-owner-token, 020-privacy-disclosure-and-redaction, 021-windows-client, 022-linux-client |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The agent works from the newest screen frame. Two capture paths exist:

- **Brain-side capture** (`freedive run`, `bench`, and the MCP bridge with no app): a capture thread grabs one display at up to `fps`, downscales to a long edge of 1280 px, JPEG-encodes at quality 70 and keeps only changed frames plus a heartbeat, into a timestamped ring buffer.
- **Client-side capture** (Freedive.app): ScreenCaptureKit with a frame gate, crop to the target app in Private mode, display-move handling and password-field masking. Frames go to the brain as binary `screen_frame` media plus `media.frame.meta`.

Frames can be "held" by the client (for example while a password field is focused); the brain then pauses turns and actions.

## 2. Business requirements

- BR-1: The model must never plan on a stale screen, and must not be flooded with identical frames.
- BR-2: Password fields must never reach a model; when the client cannot tell, it holds the frame (fail closed).
- BR-3: Users can hide apps from capture and pick which display is captured.
- BR-4: Freedive's own windows are not shown to the model unless the user opts in.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Capture loop grabs at up to `fps` (config default 4.0), downscales to `max_edge` 1280 (never upscales), encodes JPEG quality 70 | `capture/capturer.py` (`Capturer`), `capture/gate.py` (`fit_size`, `encode_jpeg`) | CAP-01 |
| FR-2 | Change gate: keeps a frame when its thumbnail diff exceeds `threshold` 1.5 or `heartbeat_s` 2.0 s passed since the last kept frame | `capture/gate.py` (`ChangeGate.check`) | CAP-01 |
| FR-3 | Capture loss at startup, between turns or during a turn is reported and the run stops cleanly with held keys released | `cli.py`, `capture/capturer.py` | CAP-01 |
| FR-4 | Backends: ScreenCaptureKit (`sck`) with app exclusion by bundle id (`exclude_bundle_ids`, `--exclude-app`); `mss` fallback; `--capture-backend auto/sck/mss`; mss reads raw pixels without retaining the capture buffer; Windows never silently ignores exclusions | `capture/backends.py` | CAP-02 |
| FR-5 | Display enumeration and cursor position (Quartz on macOS, Win32 in physical pixels on Windows); `--display 0` = display under the cursor, N = Nth display | `capture/displays.py`, `capture/displays_win.py` | CAP-03 |
| FR-6 | Timestamped frame ring buffer with async wait: pushes wake waiters without a poll timer, across event loops; cancel and timeout detach waiters | `capture/ring.py` | CAP-04 |
| FR-7 | Client frames: binary kind 1 JPEG decoded to check it, over 16 MP refused, `seq` must exceed the ring's last; `media.frame.meta` with the same `seq` (`captured` ≤ frame `ts`); an identical heartbeat reuses only the JPEG validation and still checks the header and current privacy mask | `server/session.py` | CAP-05 |
| FR-8 | Frame holds: `client.state.frames_held` pauses turns and actions; no turn plans on a frame from before the hold; a run stops and names the cause when frames stay held; after a hold clears, a new frame is required before observing, judging or acting | `server/session.py`, `server/dispatch.py` | CAP-04, CAP-05 |
| FR-9 | Private-mode frame guard for tests and benchmarks (`lit_outside`): checks window rects, fails closed, trips after frames are held over 2 s, ends Live | `privacy.py` | CAP-06 |
| FR-10 | Mac ScreenCaptureKit capture: whole display or target app crop (masked windows plus padding); a silent stream gets a fresh snapshot as heartbeat; one snapshot request at a time; one actionable error per capture failure; window moves retarget the filter and no old-display frame is sent | `app/Sources/FreediveClient/Capture.swift`, `FreediveCore/CapturePlan.swift` | MAC-27 |
| FR-11 | Mac frame gate reports gradual changes against the last changed frame (no drift) | `FreediveClient/FrameGate.swift` | MAC-27 |
| FR-12 | Secure field masking: a focused password field with bounds is blacked out on every frame; missing bounds, failed reads, no Accessibility or unknown focus hold the frame; held frames are not sent and the session tells the brain; web pages are walked for password fields within a budget; Electron apps asked; `AXManualAccessibility` restored after a crash | `FreediveClient/SecureFieldMask.swift` | MAC-28 |
| FR-13 | Own-window exclusion: Freedive's windows are excluded unless `seeFreedive` is on; own windows are scanned on main in both capture modes | `FreediveClient/OwnWindows.swift` | MAC-28 |
| FR-14 | Shared CLI flags `--config`, `--key-env VENDOR=ENV`, `--display N`, `--exclude-app BUNDLE_ID` (repeatable, added to `exclude_bundle_ids`), `--capture-backend` for `run`, `doctor`, `bench` | `cli.py` (`common`, `_config_from_args`) | CLI-06 |

## 4. Non-functional requirements

| Item | Requirement |
|---|---|
| Frame size | Long edge ≤ 1280 px (brain capture); brain refuses client frames over 16 MP; message ≤ 8 MiB |
| Heartbeat | 2 s brain-side; Mac quiet stream snapshot heartbeat |
| Hold | A hold lasting about 2 s pauses the agent; hold reasons fit the brain's limit |
| Robustness | A hung Accessibility probe never stalls capture; a stopped app never stalls capture |
| Tests | Synthetic frames and fake backends only; no real screen capture in the suite |

## 5. User journeys

1. CLI: `freedive run --text "..." --display 2 --exclude-app com.apple.Safari` → frames from display 2 with Safari hidden.
2. Mac Private mode: Settings > Privacy "Private mode: one app" → only that app's windows, cropped, others masked.
3. Password field: user focuses a password field → frames held → brain label pauses → user leaves the field → new frame → work resumes.
4. Display move: user drags the shared app to another display → filter retargets, no frame from the old display.

## 6. UI requirements

- Settings > Privacy "Let the model see Freedive" (key `seeFreedive`, applied next session).
- Notices when frames are held ("say why once").
- Capture failure: one actionable error per failure, retry allowed.

## 7. API requirements

- Binary media kind 1 `screen_frame` (13-byte header `>BdI`), `media.frame.meta {seq, width, height, display, scale, changed_rect, region, windows, captured}`.
- `client.state {frames_held, frames_held_since}`.
- `session.create {displays[], capture: screen|app, target_app}`.
- CLI flags in FR-14 (`--capture-backend` is a flag only, not a config field); config `fps`, `display`, `exclude_bundle_ids`; env `FREEDIVE_FPS`, `FREEDIVE_DISPLAY`, `FREEDIVE_EXCLUDE_BUNDLE_IDS`.

## 8. Data requirements

- Frames live only in memory (ring buffer); session JSONL never stores frames.
- UserDefaults: `captureMode`, `privateApp`, `seeFreedive`.
- `~/Library/Application Support/Freedive/manual-accessibility.json`: Accessibility flags to restore after a crash.

## 9. Security requirements

- SEC-1: Focused password field masked or frame held; unknown state holds (fail closed).
- SEC-2: Secure fields never listed in element tables (see 020).
- SEC-3: Working-directory config may only add capture exclusions, never remove them.
- SEC-4: Private mode binds to one pid plus start time; capture stops when the process exits or the pid is reused.
- SEC-5: `lit_outside` is a heuristic for tests and benchmarks, not enforcement.

## 10. Acceptance criteria

| ID | Criterion | Covers FR |
|---|---|---|
| AC-1 | Invalid frame counts (`fps`, `max_turns`) stop before a run; valid overrides apply by priority | FR-1 |
| AC-2 | Capture loss at startup, between turns and during a turn is reported and held keys are released | FR-3 |
| AC-3 | The change gate keeps a changed frame and a heartbeat after 2 s and drops identical frames in between | FR-2 |
| AC-4 | mss reads raw pixels without retaining the buffer; Windows capture backend selection and exclusions are not silently ignored | FR-4 |
| AC-5 | Windows displays and cursor are physical pixels and display numbers come from device names | FR-5 |
| AC-6 | Ring waits wake on push without a poll timer, across event loops; cancel and timeout detach | FR-6 |
| AC-7 | A heartbeat reuses only the JPEG validation, still checks the header and privacy mask; a dropped JPEG is not reused | FR-7 |
| AC-8 | Frame holds: no turn plans on a pre-hold frame; the run stops naming the hold; a clear waits for a new frame; approving a confirmation after a hold does not send the action | FR-8 |
| AC-9 | The `lit_outside` guard fails closed on other apps, trips after 2 s held, and ends Live | FR-9 |
| AC-10 | Mac capture: whole display or app crop; uncapturable target captures nothing; capture stops when the pid exits or is reused | FR-10 |
| AC-11 | Mac quiet stream gets a heartbeat snapshot through the same mask and holds; capture start reports one actionable error per failure | FR-10 |
| AC-12 | Display move retargets the filter and drops snapshots from before the move | FR-10 |
| AC-13 | Mac frame gate reports gradual changes against the last changed frame | FR-11 |
| AC-14 | Password fields are masked; every focused failure holds; no Accessibility holds every frame; the session tells the brain frames are held | FR-12 |
| AC-15 | Web focus: a caret inside a password field counts as the field; a failed or timed-out search never lets frames through | FR-12 |
| AC-16 | Own windows are scanned in both capture modes and still hold when focus is unknown | FR-13 |
| AC-17 | Working-directory config only adds capture exclusions; `exclude_bundle_ids` must be a list | FR-14 |
| AC-18 | ScreenCaptureKit capture with a real Screen Recording grant excludes a bundle id and Freedive's own windows on a real Mac | FR-4, FR-13 |
| AC-19 | Chromium/Electron password masking works on a real Mac (marked best effort in `SECURITY.md`) | FR-12 |
| AC-20 | Quartz display enumeration and cursor position on a real multi-display Mac | FR-5 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_frame_counts.py | `test_invalid_count_stops_before_run`, `test_positive_counts_can_override_lower_priority_values` | Python |
| AC-2 | tests/test_cli_capture_loss.py | `test_capture_loss` (parametrized: startup, between turns, during turn) | Python |
| AC-3 | none found for `ChangeGate` itself | none | unverified |
| AC-4 | tests/test_mss_capture.py; tests/test_windows_display.py; tests/test_windows_policy.py | `test_mss_reads_raw_pixels_without_retaining_the_capture_buffer`; `test_windows_capture_backend_selection`; `test_windows_capture_never_silently_ignores_exclusions` | Python |
| AC-5 | tests/test_windows_display.py | `test_windows_displays_and_cursor_are_physical_pixels`, `test_display_number_from_device_name` | Python |
| AC-6 | tests/test_frame_notifications.py | `test_default_wait_wakes_on_push_without_a_poll_timer`, `test_push_wakes_waiters_on_separate_event_loops`, `test_cancel_and_timeout_detach_waiters` | Python |
| AC-7 | tests/test_frame_receive.py | `test_heartbeat_reuses_only_the_jpeg`, `test_heartbeat_still_checks_header_and_current_privacy_mask`, `test_dropped_jpeg_is_not_reused` | Python |
| AC-8 | tests/test_frames_held.py; tests/test_frame_hold_recovery.py | `test_no_turn_plans_on_a_frame_from_before_the_hold`, `test_the_run_stops_and_names_the_cause_when_frames_stay_held`; `test_a_clear_waits_for_a_new_frame_before_observing_judging_or_acting`, `test_approving_a_confirmation_after_a_hold_does_not_send_the_action` | Python |
| AC-9 | tests/test_privacy.py | `test_other_apps_in_frame_fail`, `test_frames_held_over_two_seconds_trip_the_guard`, `test_tripped_guard_ends_live_and_refuses_a_new_one` | Python |
| AC-10 | app/Tests/FreediveCoreTests/CapturePlanTests.swift | `screenModeCapturesTheWholeDisplay`, `capturableTargetAppIsCapturedAlone`, `uncapturableTargetAppCapturesNothing`, `captureStopsWhenTheBoundProcessExitsOrItsPidIsReused` | Swift |
| AC-11 | app/Tests/FreediveClientTests/QuietStreamTests.swift; app/Tests/FreediveClientTests/CaptureStartTests.swift | `aSilentStreamGetsAFreshPictureAsAHeartbeat`, `theSnapshotGoesThroughTheSameMaskAndHolds`; `reportsOneActionableErrorPerFailureAndAllowsRetry` | Swift |
| AC-12 | app/Tests/FreediveClientTests/DisplayMoveTests.swift | `movingTheWindowRetargetsTheFilterAndNoOldDisplayFrameIsSent`, `aSnapshotAskedForBeforeTheMoveIsDropped` | Swift |
| AC-13 | app/Tests/FreediveClientTests/FrameGateDriftTests.swift | `reportsGradualChangesAgainstTheLastChangedFrame` | Swift |
| AC-14 | app/Tests/FreediveClientTests/SecureFieldMaskTests.swift | `aPasswordFieldWithBoundsIsMasked`, `eachFocusedFailureHoldsTheFrame`, `withoutAccessibilityEveryFrameIsHeld`, `theSessionTellsTheBrainFramesAreHeld` | Swift |
| AC-15 | app/Tests/FreediveClientTests/SecureFieldWebFocusTests.swift | `aCaretInsideAPasswordFieldCountsAsTheField`, `aSearchThatFailsOrTimesOutNeverLetsFramesThrough` | Swift |
| AC-16 | app/Tests/FreediveClientTests/SecureFieldMaskTests.swift | `ownWindowsAreScannedOnMainInBothCaptureModes`, `ownWindowsStillHoldWhenFocusIsUnknown` | Swift |
| AC-17 | tests/test_providers.py; tests/test_config_validation.py | `test_working_folder_config_only_adds_capture_exclusions`; `test_string_for_a_list_field_is_rejected` | Python |
| AC-18 | none (needs real Screen Recording grant) | none | manual |
| AC-19 | app/Tests/FreediveClientTests/SecureFieldMaskLiveTests.swift covers only `aStoppedAppNeverStallsCapture`; real browser check absent | none | manual |
| AC-20 | none (Quartz path not unit tested) | none | manual |

## 12. Implementation status

- Status: In progress. Shipped. AC-1, AC-2 and AC-4 to AC-17 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: CAP-01, CAP-02, CAP-03, CAP-04, CAP-05, CAP-06, MAC-27, MAC-28, CLI-06.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-3 | No test found for `ChangeGate.check` (threshold and 2 s heartbeat) | A unit test in a new `tests/test_capture_gate.py` |
| AC-18 | Needs a real Mac with Screen Recording; the suite never captures the real screen | Manual run of `freedive run --exclude-app <id>` and the app with `seeFreedive` off |
| AC-19 | Chromium masking is documented as best effort and not validated on a real Mac | Manual check with a browser login page |
| AC-20 | Needs real displays; Quartz enumeration has no unit test | Manual `freedive doctor` display listing on a multi-display Mac (see 019, DOC-03) |

- Known gaps (not ACs): Python-only capture (`freedive run`) has no password masking (threat model T6).
