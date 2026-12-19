# 017: Companion overlay

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | macOS 14+ (Freedive.app) |
| Inventory IDs | MAC-24 |
| Related specs | 006-safety-gate-and-confirmations (confirmation pill, MAC-25), 009-guide-drawing-and-pointing (draw overlay, MAC-26), 012-brain-server-protocol-and-owner-token, 016-macos-settings-and-popover |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The on-screen companion ("the Drop", or buddy) is a small always-on-top overlay that shows what Freedive is doing: its state, where it is about to act, short notices and spoken text. It follows the pointer when idle and flies along an arc to each action target. Files (under `app/Sources/`): `FreediveClient/UI/Overlay.swift`, `FreediveClient/UI/BuddyModel.swift`, `FreediveClient/UI/Flight.swift`, `FreediveClient/UI/Theme.swift` (`BuddyState`, `Theme.Buddy`), `FreediveCore/CompanionNotice.swift`, `FreediveApp/AppState.swift` (`recover`).

The confirmation pill (MAC-25) and the draw layer (MAC-26) share the overlay window and are specified in 006 and 009.

## 2. Business requirements

- BR-1: The user can always see, at a glance and without opening a window, whether Freedive is idle, listening, thinking, acting or waiting for them.
- BR-2: The user sees where an action will land before it lands.
- BR-3: Problems are explained in one short line, with the full text one click away.
- BR-4: The user can stop the current task from the overlay.
- BR-5: Lost brain connections recover on their own and say so.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | States: `BuddyState` = `idle`, `listening`, `thinking`, `working`, `waiting`, `paused`, `error`, `done`. Brain labels map: "Listening" → listening, "Thinking" → thinking, "Working" → working, "Paused" → paused, "Waiting for you" → waiting, anything else → idle. The Drop's gradient matches the state. | `Theme.swift` (`BuddyState.init(label:)`) | MAC-24 |
| FR-2 | Resting label: with the microphone closed a resting label shows Idle, not Listening; while push-to-talk is held or Live is on it shows Listening; the app's closed microphone wins over Live still on; a headless client without a microphone never shows Listening. | `BuddyModel.swift` | MAC-24 |
| FR-3 | Flight: on `computer.safety.started` the Drop flies along an arc to the target and posts nothing; a click or element action runs while the companion is still flying; a preview lands with no click ripple; a preview that will not run (withdrawn) goes back; every stop path drops the queued action. | `Flight.swift`, `Overlay.swift` | MAC-24 |
| FR-4 | Idle follow: the Drop follows the pointer when idle (`followCursor`, default on); hidden when `showBuddy` is off; flight speed from `cursorSpeed` (`Theme.Buddy.speed`). | `Overlay.swift`, `Theme.swift` | MAC-24 |
| FR-5 | Label pill: state dot, label text, **Stop** button (accessibility label "Stop task") → `userStop`. | `Overlay.swift` | MAC-24 |
| FR-6 | Speech bubble: shows `say` text and Live transcripts; types on, then fades. | `Overlay.swift` | MAC-24 |
| FR-7 | Notices: at most 40 characters on the pill (`CompanionNotice.limit`), never cutting a word; the full text goes to the popover answer card as a problem. Error codes (`timeout`, `stuck`, `max_turns`, `unverified`, `instant`, `insert`, `agent_acting`, `acting_lock`, `audio*`, `capture_start`) and model problems get a plain line plus a next step ("Re-enter the key in Settings > Models.", "Wait a minute or pick another model.", "Try again, or pick a faster model.", "Check your connection or proxy, then try again."). | `CompanionNotice.swift` | MAC-24 |
| FR-8 | Connection recovery: on a dropped connection the pill shows "Lost the brain. Reconnecting" (full text "try n of 5"; delays 0.5/1/2/4/8 s), then "Back online", or "Can't reach the brain" after the last try. A session closed on purpose or refused before it opened does not recover or loop. | `AppState.recover`, `CompanionNotice.reconnecting/reconnected/gaveUp` | MAC-24 |
| FR-9 | Live refused notice (`CompanionNotice.liveRefused`) fits the label for every cause (speech model, whisper server, both, brain). | `CompanionNotice.swift` | MAC-24 |
| FR-10 | Mic level rings around the Drop are driven by `setMicLevel` while listening. | `Overlay.swift` | MAC-24 |
| FR-11 | The overlay drops keys and clicks Freedive posted itself (event tag), so its own input never acts on the overlay. | `Overlay.swift` | MAC-24 |
| FR-12 | The overlay is excluded from capture unless "Let the model see Freedive" (`seeFreedive`) is on (`overlay.setVisibleToCapture`). | `Overlay.swift`, `FreediveClient/OwnWindows.swift` | MAC-24 |

## 4. Non-functional requirements

- Notice text at most 40 characters; the bubble shows up to 4 lines, the card up to 6.
- Retry back-off 0.5, 1, 2, 4, 8 s (5 tries), then stop.
- Animations respect `Theme.Buddy` timings (`flightDuration`, `arcLift`, `breathPeriod`).
- Offline Swift tests; no real screen needed.

## 5. User journeys

1. User says "click Archive": Drop turns Thinking → flies to Archive (preview) → ripple on click → Working → Done.
2. Brain crashes mid-task: pill "Lost the brain. Reconnecting" → brain restarts → "Back online".
3. Model key revoked: pill shows a short line; the answer card has the full reason plus "Re-enter the key in Settings > Models."
4. User clicks **Stop** on the label pill: queued action is dropped, nothing is posted.

## 6. UI requirements

- Strings: "Stop task" (accessibility), "Lost the brain. Reconnecting", "Back online", "Can't reach the brain", "No microphone audio", "Microphone stopped: no sound", "Microphone stopped: Live is off", "Microphone unavailable", "No brain to talk to: Live is off", "Another program answered as the brain", "Blocked for safety".
- Hidden when Settings > General "Show the buddy" is off.

## 7. API requirements

| Wire event | Overlay use |
|---|---|
| `computer.label.updated {label, detail}` | State (FR-1) |
| `computer.safety.started {cmd_id, target}` | Fly to the preview target (FR-3) |
| `computer.safety.finished {withdrawn:true}` | Go back (FR-3) |
| `computer.commands` | Ripple at the executed target |
| `say {text}`, `live.transcript` | Speech bubble (FR-6) |
| `error {code, message}` | Notice (FR-7) |

## 8. Data requirements

UserDefaults `showBuddy` (true), `followCursor` (true), `cursorSpeed` (`slow`/`normal`/`fast`, default `normal`), `seeFreedive` (false). No files.

## 9. Security requirements

- SEC-1: A preview never posts input; only the executed `computer.commands` line acts.
- SEC-2: Any stop path drops the queued action before it is posted.
- SEC-3: Input tagged as Freedive's own is ignored by the overlay.
- SEC-4: Error text shown is the brain's redacted message; the overlay never shows a key.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Brain labels map to the eight buddy states. | FR-1 |
| AC-2 | Resting label rules: closed mic shows Idle; held push-to-talk keeps Listening; Live shows Listening; the app's closed mic wins over Live; planning still ends with the mic closed. | FR-2 |
| AC-3 | A headless client without a microphone never shows Listening. | FR-2 |
| AC-4 | Flight arcs up and lands on the target. | FR-3 |
| AC-5 | Gate start flies to the target and posts nothing; a preview lands without a ripple; a withdrawn preview goes back; the executed line still flies and ripples. | FR-3 |
| AC-6 | A click or element action runs while the companion is still flying. | FR-3 |
| AC-7 | Every stop path (incl. Stop before the action reports, and Stop while queued) drops the queued action and posts nothing. | FR-3, FR-5 |
| AC-8 | The speech bubble types on, then fades. | FR-6 |
| AC-9 | Every error says what happened in 40 characters, short lines never cut a word, a short error is shown as is, and a long model error gets a plain line while the card keeps the reason and the next step. | FR-7 |
| AC-10 | A long error fits the companion and the card has it all. | FR-7 |
| AC-11 | Connection notices fit and explain; retries back off then stop; a lost connection retries by itself then says it gave up; coming back says so; a session closed on purpose or refused before opening does not recover. | FR-8 |
| AC-12 | The Live refused notice fits the label for every cause. | FR-9 |
| AC-13 | The overlay drops keys and clicks Freedive posted. | FR-11 |
| AC-14 | Own windows are excluded from capture unless included. | FR-12 |
| AC-15 | The Drop follows the pointer when idle and hides when `showBuddy` is off. | FR-4 |
| AC-16 | Mic level rings track the microphone level while listening. | FR-10 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | app/Tests/FreediveClientTests/ClientTests.swift | `labelsMapToBuddyStates` | Swift |
| AC-2 | app/Tests/FreediveClientTests/RestingLabelTests.swift | `restingLabelWithTheMicrophoneClosedShowsIdleNotListening`, `restingLabelWhilePushToTalkIsHeldKeepsListening`, `restingLabelInLiveModeShowsListening`, `theAppsClosedMicrophoneWinsOverLiveStillOn`, `restingLabelStillEndsPlanningWithTheMicrophoneClosed` | Swift |
| AC-3 | app/Tests/FreediveClientTests/HeadlessLiveTests.swift | `aClientWithoutAMicrophoneNeverShowsListening`, `noMicrophoneWinsOverTheAppsAnswer` | Swift |
| AC-4 | app/Tests/FreediveClientTests/ClientTests.swift | `flightArcsUpAndLandsOnTarget` | Swift |
| AC-5 | app/Tests/FreediveClientTests/FlightDispatchTests.swift | `gateStartFliesToTheTargetAndPostsNothing`, `aPreviewLandsWithNoClickRipple`, `aPreviewThatWillNotRunGoesBack`, `theLineItselfStillFliesAndRipples` | Swift |
| AC-6 | app/Tests/FreediveClientTests/FlightDispatchTests.swift | `clickRunsWhileTheCompanionIsStillFlying`, `elementActionRunsWhileTheCompanionIsStillFlying` | Swift |
| AC-7 | app/Tests/FreediveClientTests/FlightDispatchTests.swift | `everyStopPathDropsTheQueuedAction`, `stopBeforeTheActionReportsCancelsIt`, `stopWhileTheActionIsQueuedPostsNothing` | Swift |
| AC-8 | app/Tests/FreediveClientTests/ClientTests.swift | `bubbleTypesOnThenFades` | Swift |
| AC-9 | app/Tests/FreediveCoreTests/CompanionNoticeTests.swift | `everyErrorSaysWhatHappenedInFortyCharacters`, `shortLinesFitTheOverlayAndNeverCutAWord`, `aShortErrorIsShownAsItIs`, `aLongModelErrorGetsAPlainLineAndTheCardKeepsTheReason`, `aModelFailureSaysWhatToDoNext` | Swift |
| AC-10 | app/Tests/FreediveAppTests/CompanionRecoveryTests.swift | `aLongErrorFitsTheCompanionAndTheCardHasItAll` | Swift |
| AC-11 | app/Tests/FreediveCoreTests/CompanionNoticeTests.swift; app/Tests/FreediveAppTests/CompanionRecoveryTests.swift | `theConnectionNoticesFitAndExplain`, `retriesBackOffThenStop`; `aLostConnectionRetriesByItselfThenSaysItGaveUp`, `comingBackSaysSo`, `aSessionClosedOnPurposeDoesNotRecover`, `aSessionRefusedBeforeItOpenedDoesNotLoop` | Swift |
| AC-12 | app/Tests/FreediveCoreTests/CompanionNoticeTests.swift | `liveRefusedFitsTheLabelForEveryCause` | Swift |
| AC-13 | app/Tests/FreediveClientTests/ConfirmPillTests.swift | `theOverlayDropsKeysAndClicksFreedivePosted` | Swift |
| AC-14 | app/Tests/FreediveClientTests/DrawClientTests.swift | `hidingDrawingsFromTheModelReachesTheCaptureFilter` | Swift |
| AC-15 | none found | - | manual |
| AC-16 | none found | - | manual |

## 12. Implementation status

- Status: In progress. Shipped in Freedive.app. AC-1 to AC-14 are mapped to automated tests and verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: MAC-24.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-15 | No test for `followCursor` / `showBuddy` wiring to `overlay.model.followPointer` / `visible` (macos-app-features §6.1: none found). | A Swift test toggling the settings and asserting the overlay model. |
| AC-16 | No test for `setMicLevel` rings (macos-app-features §8: none found). | A Swift test feeding levels to `BuddyModel` and asserting ring amplitude. |
