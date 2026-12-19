# 016: macOS settings, menu bar and popover

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | macOS 14+ (Freedive.app) |
| Inventory IDs | MAC-01, MAC-02, MAC-03, MAC-06, MAC-14, MAC-15, MAC-16, MAC-17, MAC-18, MAC-19, MAC-20, MAC-21, MAC-34, MAC-45 |
| Related specs | 001-voice-push-to-talk-and-speech-to-text, 006-safety-gate-and-confirmations, 008-input-modes, 010-providers-and-model-selection, 011-chatgpt-codex-sign-in, 014-background-tasks-and-history, 015-macos-onboarding, 018-updates, 019-diagnostics-doctor-readiness-self-test, 020-privacy-disclosure-and-redaction |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The everyday Mac surfaces of Freedive: launch modes, the menu-bar status item, the command box (popover, or a floating panel), the Settings window (7 panes) and Keychain key storage. Paths are under `app/Sources/`. Per-control detail: `docs/features/macos-app-features.md` §1, §2, §6.

| Surface | File |
|---|---|
| App entry, status item, menus, hotkeys | `FreediveApp/main.swift` |
| Popover / command box | `FreediveApp/PopoverView.swift`, `FreediveCore/CommandBox.swift` |
| Settings window | `FreediveApp/SettingsView.swift`, `FreediveApp/ShortcutRecorder.swift`, `FreediveApp/AppNotesModel.swift`, `FreediveApp/SpeechModel.swift` |
| Keychain | `FreediveClient/KeychainWrite.swift`, `FreediveClient/KeychainDraft.swift` |
| Screenshot shots | `FreediveApp/Shots.swift` |
| Diagnostic report | `FreediveCore/DiagnosticReport.swift`, `FreediveApp/AppState+Report.swift` |

## 2. Business requirements

- BR-1: Freedive is reachable from any app (menu bar, open shortcut, Dock reopen) without a Dock-resident window.
- BR-2: The user always sees whether Freedive is sending, and to whom.
- BR-3: Every setting that changes what is sent, which model runs, or how safe actions are is visible and changeable in one Settings window.
- BR-4: API keys are stored only in the macOS Keychain and handed only to the brain the app starts.
- BR-5: Users can produce a support report that contains no key, request text or screen content.
- BR-6: Maintainers can render windows to images for review without touching user settings.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Launch modes: normal; `--shot popover\|popover-demo\|onboarding[-step]\|settings\|history [--theme light\|dark] [--frame-file PATH]`; `--self-test DIR`; `--render-onboarding DIR`. | `main.swift` | MAC-01, MAC-45 |
| FR-2 | Status item (template Drop outline): left-click toggles the command box; an orange activity dot while the mic is open or the label is Thinking, Working or Waiting (`MenuBarActivity`). Title while connected is `state.menuBarTitle` (e.g. "Screen → OpenAI"); tooltip `sendingText` + "Hold ⌃Space to talk", or "Not sending anything" when disconnected. | `main.swift` (`StatusIcon`) | MAC-02 |
| FR-3 | Right-click menu: update item (title follows the update phase), "Go back to Freedive X…" (only when a rollback exists), "Settings…" (⌘,), "Quit Freedive" (⌘Q). Hidden main menu provides Check for Updates, Quit and the Edit menu so paste works in fields. | `main.swift` (`statusMenu()`, `installMenu`) | MAC-02 |
| FR-4 | Reopen (Dock, Finder, Spotlight) opens onboarding if not done, else the command box. | `applicationShouldHandleReopen` | MAC-06 |
| FR-5 | Command box presentation: popover under the icon, or a floating panel centred under the menu bar when the icon is hidden behind the notch or the popover cannot fit; opens on the display with the pointer. Open shortcut default ⇧⌘Space (removable; refused if equal to talk/stop or held by macOS, `openShortcutNote`). | `FreediveCore/CommandBox.swift` | MAC-06 |
| FR-6 | Popover (width 360) header: Drop mark, "Freedive", status ("Not connected", "Connecting", "Not reachable", "Ready", or the buddy word), gear → Settings. Brain problem line with spinner or **Retry**. "Sending" line while connected (e.g. "Sharing your screen with OpenAI"). | `PopoverView.swift` | MAC-03 |
| FR-7 | Model offer card when the model cannot do real work (Demo or missing key): "Use my ChatGPT plan", "Use <Provider>" or "Pick a real model"; "Other models" opens Settings. Turning the ChatGPT plan off never returns to Demo. | `ModelChoice.offer`, `acceptModelOffer()` | MAC-03 |
| FR-8 | Mic button toggles push-to-talk (labels "Talk" / "Stop listening"). Ask field "Ask Freedive to do something": Return calls `state.ask(draft)`; a missing permission is a notice and the draft is kept; if not connected the request is queued and `connect()` runs. | `PopoverView.swift`, `AppState.ask` | MAC-03 |
| FR-9 | Answer card ("Answer" / "What happened"): **Dismiss**, **Copy** ("Copied" / "Could not copy"), **Insert** (one gated `type` line in the current mode via `answer.insert`; notes "Inserting", "Inserted", "Dry run: planned, nothing typed", "Insert did not run", "Not connected to the brain.") or, for a problem, **Copy a report**. | `PopoverView.swift` | MAC-03 |
| FR-10 | "Now" card (task, elapsed time, **Stop**, step list with glyphs and per-step time) and Recent (last 3 non-active tasks; empty "Nothing yet. Ask for something above."; **See all** → History). Footer **History**, **Settings**, **Quit**. On small screens only answer/Now/Recent scroll within `CommandBox.maxHeight`. | `PopoverView.swift` | MAC-03 |
| FR-11 | Settings window 700 x 520 with sidebar panes General, Voice, Models, Safety, Shortcuts, Privacy, About. General also embeds the Safety and Brain sections. | `SettingsView.swift` | MAC-14 |
| FR-12 | General: input mode; Speed slider (key `speed`, saved but not read); "Show the buddy" (`showBuddy`); "Follow my cursor when idle" (`followCursor`); "Let Freedive draw on my screen" (`drawingOn`; new drawings refused with `draw_paused`); "Let the model see its drawings" (`drawingsVisible`, adds capability `draw.visible`, reconnects); Pointer speed (`cursorSpeed`); "Open Freedive at login" (SMAppService); "Check for updates once a day" (`updateDailyCheck`, default off); "Start the brain automatically" (`autoStartBrain`); **Run onboarding again**. | `SettingsView.swift`, `FreediveClient/Companion.swift` | MAC-15 |
| FR-13 | Voice: microphone picker ("System default", devices, "Not connected (system default)"; `companion.microphoneUID`); read-only format "24 kHz mono, 40 ms chunks"; "Voice stays on this Mac" (`voiceLocal`; ends Live, restarts brain); Language (`voiceLanguage`, restarts brain, sets on-device fallback locale); "Understand speech with" (`speechModel`); Models on this Mac (Download/progress/Cancel/Remove); "Speak replies" (`voiceOn`), engine (`voiceEngine`, resets `voiceName`), voice picker (`voiceName`), rate (`voiceRate`), **Play a test reply**. Voice controls disabled while "Speak replies" is off. | `SettingsView.swift`, `SpeechModel.swift` | MAC-16 |
| FR-14 | Models: brain status dot, Brain URL (`brainURL`; invalid → "Enter a valid ws:// or wss:// address in Settings > Brain."), `brainNote`, **Retry**; provider picker (incl. ChatGPT plan and Demo) + model field; model picks note; `ChatGPTPlanRow`; API keys: picker of account names, "Saved in Keychain" + **Replace**, or SecureField "Paste the key" + **Save** (no network check); saving on Demo switches to that key's provider and restarts the brain. | `SettingsView.swift`, `FreediveCore/KeyCheck.swift` | MAC-17 |
| FR-15 | Safety: "Ask before sending, deleting, paying or entering a password" (`confirmRisky`, sent as `confirmations` in `session.create`, reconnects); Countdown 1–10 s (`countdown`, applied to the open session; the pill waits the shorter of brain and setting); "Allow Drive mode" (`driveConsent`; off while in Drive switches to Background); read-only "Stop: Esc twice, always on"; Pointer tolerance Sensitive / Standard / Assistive (`pointerTolerance`, reconnects). | `SettingsView.swift`, `FreediveCore/Safety.swift` | MAC-18 |
| FR-16 | Shortcuts (`ShortcutRecorder`: keycap, Change/Cancel, Remove where removable; Esc cancels recording; blocking conflict refused in red, soft conflict kept with amber warning): Push to talk (not removable; default ⌃Space, moved once to ⌃⇧Space where ⌃Space switches input source, with `talkMovedNote`); Open the command box; read-only "Esc Esc"; "Also stop with" (removable); read-only "Return" / "Esc"; `shortcutNote`; **Restore ⌃Space**. | `ShortcutRecorder.swift`, `FreediveCore/Shortcuts.swift` | MAC-19 |
| FR-17 | Privacy: Share "Whole screen" / "Private mode: one app" (`captureMode`, reconnects), App to share (`privateApp`); indicator sentence; "Let the model see Freedive" (`seeFreedive`, next session); Memory "Remember my recent tasks and preferences" (`companion.memoryEnabled`, sends `memory.set`), list or "Nothing remembered yet.", **Clear memory**; Notes for one app via `python -m freedive.cli notes --json` (App picker, Note field "One line, up to 200 characters", **Add note**, **Remove** with confirm "Remove all notes for X?"); Permissions rows with **Open** / **Allow**. | `SettingsView.swift`, `AppNotesModel.swift`, `FreediveCore/Memory.swift` | MAC-20 |
| FR-18 | About: Drop mark, "Freedive", "Version 0.3.0. Open source, model-agnostic."; **Copy a report** ("Copied" / "Could not copy") writes facts and allow-listed brain log lines (keys redacted, quoted text blanked) and lists what it contains (`DiagnosticReport.contents`). | `DiagnosticReport.swift`, `AppState+Report.swift` | MAC-21 |
| FR-19 | Keychain: generic passwords under service `ai.freedive.app` (override `FREEDIVE_KEYCHAIN_SERVICE`, tests only), account = env var name, `kSecAttrAccessibleWhenUnlocked`; written, never read back into the UI; `KeychainDraft` clears the typed value once saved and keeps it on failure; whitespace never saved. Keys reach only the brain the app starts, via its child environment. | `KeychainWrite.swift`, `KeychainDraft.swift`, `FreediveCore/BrainLaunch.swift` | MAC-34 |
| FR-20 | Shots render one window with sample data, no brain, no microphone, no prompts, and never write the user's settings. | `Shots.swift` | MAC-45 |

## 4. Non-functional requirements

- Command box never covers the notch or menu bar; tested on 1920 x 1080, notched laptops and stacked displays.
- Settings changes that alter the session (`confirmRisky`, `pointerTolerance`, `captureMode`, `drawingsVisible`) reconnect; voice/model changes restart the app-owned brain.
- Swift suites never touch real `ai.freedive.app` Keychain items (`app/scripts/test.sh` sets `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests`).

## 5. User journeys

1. Ask by typing: click the Drop → type in "Ask Freedive to do something" → Return → Now card shows steps → answer card → Copy or Insert.
2. Missing key: popover shows "<P> needs a key. Paste it in Settings > Models." and the offer card → Other models → Models pane → paste key → Save → brain restarts.
3. Tighten safety: Settings > Safety → raise Countdown to 5 s → next confirmation pill counts down 5 s.
4. Notched laptop: icon hidden behind the notch → ⇧⌘Space → floating command box under the menu bar.
5. Support: Settings > About → Copy a report → paste into an issue (no keys, no request text).

## 6. UI requirements

Strings are listed in FR-2 to FR-18 and in `docs/features/macos-app-features.md` §1, §2, §6. Other states: "Starting the brain" (spinner), `movedNote`, `BrainLaunch.foreignListenerNote`, `externalBrainNote`, "The brain did not answer in time, so nothing was sent to it.", "Another program is answering on the brain's port…".

## 7. API requirements

| Interface | Use |
|---|---|
| `session.create` fields `mode`, `confirmations`, `capture`, `target_app`, `capabilities` (`draw`, `draw.visible`), `drive_consent` | Built from Settings |
| `client.state.drive_consent` | Withdrawn when "Allow Drive mode" goes off |
| `input.text.append`, `answer.insert`, `memory.set` | Popover ask, Insert, Memory |
| `python -m freedive.cli notes --json [list\|add\|remove\|clear]` | Notes for one app (`{ok, error, app, apps, enabled}`) |
| `python -m freedive.cli speech-model install\|status\|remove` | Models on this Mac |
| App flags `--shot`, `--theme`, `--frame-file`, `--self-test`, `--render-onboarding` | FR-1 |
| `FREEDIVE_KEYCHAIN_SERVICE` | Test-only Keychain service override |

## 8. Data requirements

UserDefaults keys (all in `AppState` unless noted): `mode`, `brainURL` (default `ws://127.0.0.1:8765/v1/session`), `provider`, `model`, `providerPickedForMe`, `providerBeforeChatGPT`, `modelBeforeChatGPT`, `driveConsent` (false), `confirmRisky` (true), `countdown` (1…10, 3), `showBuddy` (true), `followCursor` (true), `speed` (0.5), `seeFreedive` (false), `drawingOn` (true), `drawingsVisible` (true), `cursorSpeed` (`normal`), `captureMode`, `privateApp`, `autoStartBrain` (true), `updateDailyCheck` (false), `voiceLocal`, `voiceLanguage`, `speechModel`, `voiceOn` (false), `voiceEngine` (`system`), `voiceName`, `voiceRate` (0.5), `pointerTolerance`, `companion` (JSON `CompanionSettings`: `talk`, `stop`, `open`, `microphoneUID`, `memoryEnabled`), `talkMovedOffControlSpace`.

Keychain: service `ai.freedive.app`, accounts `OPENROUTER_API_KEY`, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `DEEPSEEK_API_KEY`. Files: `~/.freedive/memory.json`, `~/.freedive/app-notes.json` (through the brain).

## 9. Security requirements

- SEC-1: Keys are entered only in SecureFields, stored only in the Keychain, never displayed, logged or put in arguments, files or the WebSocket.
- SEC-2: Only the selected provider's key, the Live model's key and `OPENAI_API_KEY` go to the app-owned brain (child environment only).
- SEC-3: The Drive segment is disabled until "Allow Drive mode" is on; turning it off in Drive drops to Background.
- SEC-4: The diagnostic report holds no key, request text or screen content.
- SEC-5: App-notes names or notes starting with a dash are never passed as CLI options.
- SEC-6: Memory is capped, skips secrets, keeps only user-started tasks and refuses a folder others can write.
- SEC-7: Shots and self-test never write the user's settings.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Launch flags dispatch to normal, `--shot`, `--self-test` and `--render-onboarding` modes. | FR-1 |
| AC-2 | Menu-bar activity: an open mic shows Listening before the brain updates the label; tasks keep their status with the mic closed; a connected resting label with a closed mic shows the idle template. | FR-2 |
| AC-3 | The update menu item title follows the update phase. | FR-3 |
| AC-4 | The command box floats when the icon is hidden or under the notch, sits centred under the menu bar, stays clear of the notch on notched laptops and on 1920 x 1080, and opens on the display with the pointer. | FR-5 |
| AC-5 | The open shortcut defaults to ⇧⌘Space, keeps an explicit none, is free on a Mac with five keyboard layouts, and clashes are said plainly; every Freedive shortcut needs its own keys. | FR-5, FR-16 |
| AC-6 | The command box grows to fit, then scrolls within the screen, and shrinks. | FR-10 |
| AC-7 | The model offer: none for a working model; ChatGPT plan offered only with a ChatGPT sign-in; Demo with a saved key offers that provider; missing key without Codex points at Settings; saving a key leaves Demo; turning the ChatGPT plan off never returns to Demo. | FR-7, FR-14 |
| AC-8 | A typed request without Screen Recording or Accessibility is not sent and says what to turn on; typing works with the mic off. | FR-8 |
| AC-9 | Copy keeps the exact answer; Insert goes to the brain then runs in the dry-run executor; Private-mode Insert in Drive is refused off the shared app. | FR-9 |
| AC-10 | Now/Recent data: task history keeps only the newest finished runs without dropping pending ones; stale records are ignored for steps and clocks. | FR-10 |
| AC-11 | The Settings window shows exactly seven panes in the order General, Voice, Models, Safety, Shortcuts, Privacy, About. | FR-11 |
| AC-12 | Daily update check is off by default; launch at login is off until turned on and explains approval and errors; paused drawing refuses new drawings and tells the brain; hiding drawings from the model reaches the capture filter. | FR-12 |
| AC-13 | Microphone choice falls back to the default; the mic tap uses the hardware format; Live is refused with a reason when voice stays local or a speech model is picked; voice settings become brain serve arguments; the on-device locale is the voice language else the Mac's. | FR-13 |
| AC-14 | Brain URL accepts local and secure remote WebSockets and rejects invalid ones; an app-started brain is required when auto-start is on (a foreign listener gets no session). | FR-14 |
| AC-15 | Key check sends one free request per provider with the key in a header and never to a refused base URL. | FR-14 |
| AC-16 | `confirmRisky` is carried as `confirmations` (and capture) in `session.create`; the confirmation wait uses the shorter of brain and setting. | FR-15 |
| AC-17 | Pointer tolerance: Standard is the default; Sensitive stops on two events; Assistive ignores drift below 48 points; Background keeps Standard; clicks, keys and Esc still stop in every tolerance. | FR-15 |
| AC-18 | Talk shortcut: one keyboard keeps ⌃Space; several keyboards move the default once and say so; a saved other shortcut is left alone; system shortcuts and Escape/plain keys are refused; talk and stop must differ. | FR-16 |
| AC-19 | Notes for one app run the brain's notes command with the chosen name, read its answer, list running apps by localized name, name who gets the notes, and never pass a dash-leading value as an option. | FR-17 |
| AC-20 | Memory: write/read/clear with owner-only permissions, capped, skips secrets, keeps only user tasks, refuses a group/other-writable folder, and goes to the brain as one `memory.set` event. | FR-17 |
| AC-21 | Copy a report carries the last error but no request, key or screen text. | FR-18 |
| AC-22 | Keychain draft: a failed key replacement keeps the draft for retry; whitespace is never sent to the Keychain. | FR-19 |
| AC-23 | The app-owned brain gets the selected provider's key, not every key, via the child environment with inherited keys stripped. | FR-19 |
| AC-24 | Demo then a real provider works end to end through the Keychain. | FR-19 |
| AC-25 | Shots never write the user's settings. | FR-20 |
| AC-26 | Voice picker, rate slider, **Play a test reply**, "Let the model see Freedive", **Restore ⌃Space**, popover talk hint, update notice and footer buttons behave as described. | FR-6, FR-10, FR-13, FR-16, FR-17 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | none found (dispatcher in `main.swift`) | - | manual |
| AC-2 | app/Tests/FreediveAppTests/MenuBarActivityTests.swift | `openMicShowsListeningEvenBeforeBrainUpdatesLabel`, `tasksKeepTheirStatusWithTheMicClosed`, `connectedRestingLabelWithClosedMicShowsIdleTemplate`, `pausedTaskKeepsItsLabelAndReflectsWhetherTheMicIsOpen` | Swift |
| AC-3 | app/Tests/FreediveAppTests/UpdateSettingsTests.swift | `updateMenuFollowsThePhase` | Swift |
| AC-4 | app/Tests/FreediveCoreTests/CommandBoxTests.swift | `commandBoxFloatsWhenTheIconIsHiddenOrUnderTheNotch`, `floatingBoxSitsCentredUnderTheMenuBar`, `onANotchedLaptopTheBoxStaysClearOfTheNotchAndMenuBar`, `onA1920x1080DisplayTheBoxStaysUnderTheMenuBar`, `withASecondDisplayAboveTheMainOneTheBoxOpensOnTheOneWithThePointer`, `notchIsTheStripBetweenTheTwoTopAreas` | Swift |
| AC-5 | app/Tests/FreediveCoreTests/CommandBoxTests.swift | `openShortcutDefaultsToShiftCommandSpaceAndKeepsAnExplicitNone`, `defaultOpenShortcutIsFreeOnAMacWithFiveKeyboardLayouts`, `openShortcutClashesAreSaidPlainly`, `everyFreediveShortcutNeedsItsOwnKeys` | Swift |
| AC-6 | app/Tests/FreediveAppTests/PopoverLayoutTests.swift | `commandBoxGrowsToFitThenScrollsWithinTheScreenAndShrinks` | Swift |
| AC-7 | app/Tests/FreediveCoreTests/ModelChoiceTests.swift | `aWorkingModelGetsNoOffer`, `chatGPTPlanIsOfferedOnlyWithAChatGPTSignIn`, `demoWithASavedKeyOffersThatProvider`, `missingKeyWithoutCodexPointsAtSettings`, `savingAKeyLeavesTheDemoModel`, `turningTheChatGPTPlanOffNeverGoesBackToDemo` | Swift |
| AC-8 | app/Tests/FreediveAppTests/InputReadinessAppTests.swift | `typedRequestWithoutScreenRecordingIsNotSentAndSaysWhatToTurnOn`, `typedRequestWithoutAccessibilityIsNotSent`, `typingStillWorksWithTheMicrophoneOff` | Swift |
| AC-9 | app/Tests/FreediveClientTests/CompanionClientTests.swift | `copyKeepsTheExactAnswer`, `insertGoesToTheBrainThenRunsInTheDryRunExecutor`, `privateModeInsertInDriveIsRefusedOffTheSharedApp`, `privateModeInsertRule` | Swift |
| AC-10 | app/Tests/FreediveAppTests/TaskBookTests.swift | `taskHistoryRetainsOnlyNewestFinishedRunsWithoutDroppingPendingRuns`, `stepsAndClocksIgnoreStaleRecordsFromHistory` | Swift |
| AC-11 | none found (SwiftUI view; inventory MAC-14) | - | manual |
| AC-12 | app/Tests/FreediveAppTests/UpdateSettingsTests.swift; app/Tests/FreediveClientTests/CompanionClientTests.swift; app/Tests/FreediveClientTests/DrawClientTests.swift | `dailyUpdateCheckIsOffByDefaultAndTickDoesNothing`; `launchAtLoginIsOffUntilTurnedOn`, `launchAtLoginExplainsApprovalAndErrors`; `pausedDrawingRefusesAndTellsTheBrain`, `hidingDrawingsFromTheModelReachesTheCaptureFilter` | Swift |
| AC-13 | app/Tests/FreediveCoreTests/CompanionTests.swift; app/Tests/FreediveClientTests/MicTapFormatTests.swift; app/Tests/FreediveAppTests/LiveRefusedTests.swift; app/Tests/FreediveCoreTests/BrainLaunchTests.swift; app/Tests/FreediveClientTests/OnDeviceSpeechTests.swift | `microphoneChoiceFallsBackToTheDefault`; `theTapUsesTheInputHardwareFormat`; `theSwitchIsNamedWhenItIsOn`, `aSpeechModelIsNamedInsteadOfTheSwitch`; `voiceSettingsBecomeServeArguments`; `theLocaleIsTheVoiceLanguageElseTheMacs` | Swift |
| AC-14 | app/Tests/FreediveCoreTests/BrainURLTests.swift; app/Tests/FreediveAppTests/ForeignBrainTests.swift | `brainURLAcceptsLocalAndSecureRemoteWebSockets`, `brainURLRejectsInvalidWebSockets`; `aListenerTheAppDidNotStartGetsNoSession` | Swift |
| AC-15 | app/Tests/FreediveCoreTests/KeyCheckTests.swift | `everyKeyProviderHasAFreeCheckWithTheKeyInAHeader`, `aBaseURLTheBrainWouldRefuseNeverGetsTheKey` | Swift |
| AC-16 | app/Tests/FreediveCoreTests/DisclosureTests.swift; app/Tests/FreediveClientTests/ClientTests.swift | `sessionCreateCarriesCaptureAndConfirmations`; `confirmWaitUsesTheShorterOfBrainAndSettings` | Swift |
| AC-17 | app/Tests/FreediveCoreTests/PointerToleranceTests.swift | `standardIsTheDefaultAndEqualsTheOldRule`, `sensitiveStopsOnTwoEvents`, `assistiveIgnoresDriftBelow48Points`, `backgroundKeepsStandard`, `onlyMotionChangesClicksKeysAndEscStillStop` | Swift |
| AC-18 | app/Tests/FreediveCoreTests/SystemShortcutsTests.swift; app/Tests/FreediveCoreTests/CompanionTests.swift | `oneKeyboardKeepsControlSpace`, `severalKeyboardsMoveTheDefaultTalkShortcut`, `aSavedControlSpaceMovesOnceAndSaysSo`, `aSavedOtherShortcutIsLeftAlone`; `systemShortcutsAreRefused`, `escapeAndPlainKeysAreRefused`, `talkAndStopMustDiffer` | Swift |
| AC-19 | app/Tests/FreediveCoreTests/AppNotesTests.swift | `runsTheBrainsNotesCommandWithTheChosenName`, `readsTheBrainsAnswer`, `offersTheRunningAppsByTheirLocalizedNames`, `notesNameWhoGetsThemLikeTheDisclosure`, `aNameOrNoteThatStartsWithADashIsNeverAnOption` | Swift |
| AC-20 | app/Tests/FreediveCoreTests/CompanionTests.swift; app/Tests/FreediveClientTests/CompanionClientTests.swift | `memoryWriteReadClearAndPermissions`, `memoryIsCappedAndSkipsSecrets`, `memoryKeepsOnlyTasksTheUserStarted`, `memoryRefusesAFolderOthersCanWrite`; `memoryGoesToTheBrainAsOneEvent` | Swift |
| AC-21 | app/Tests/FreediveAppTests/DiagnosticReportAppTests.swift | `copyAReportCarriesTheLastErrorButNoRequestKeyOrScreenText` | Swift |
| AC-22 | app/Tests/FreediveClientTests/KeychainDraftTests.swift | `failedKeyReplacementKeepsTheDraftForRetry`, `whitespaceIsNotSentToKeychain` | Swift |
| AC-23 | app/Tests/FreediveCoreTests/BrainLaunchTests.swift | `brainGetsTheSelectedProvidersKeyNotEveryKey`, `childEnvironmentCarriesKeychainKeysAndStripsInheritedOnes` | Swift |
| AC-24 | app/Tests/FreediveClientTests/KeysEndToEndTests.swift | `demoThenRealProviderThroughTheKeychain` (gated; skipped unless its environment is set) | Swift (gated) |
| AC-25 | app/Tests/FreediveAppTests/ShotsSettingsTests.swift | `shotsNeverWriteTheUsersSettings` | Swift |
| AC-26 | none found (inventory: these controls have no test) | - | manual |

## 12. Implementation status

- Status: In progress. Shipped in Freedive.app. AC-2 to AC-10 and AC-12 to AC-23, AC-25 are mapped to automated tests and verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: MAC-01, MAC-02, MAC-03, MAC-06, MAC-14, MAC-15, MAC-16, MAC-17, MAC-18, MAC-19, MAC-20, MAC-21, MAC-34, MAC-45.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-1 | Launch-mode dispatcher has no test (inventory MAC-01: none found). | A Swift test of an extracted argument parser, or `make dmg-check` (runs `--self-test`). |
| AC-11 | Settings window is a SwiftUI view with no direct test (inventory MAC-14). | A shot-based test (`--shot settings`) asserting the pane list. |
| AC-24 | `KeysEndToEndTests` is gated and skipped by default (needs a real Keychain and brain). | Run with its gate enabled on a Mac with a `.venv` brain. |
| AC-26 | No test for voice picker, rate, Play a test reply, `seeFreedive`, Restore ⌃Space, talk hint, update notice, footer. | Manual check, or shot tests per control. |

Known gaps (not ACs, from `docs/features/macos-app-features.md` "Inconsistencies"): Speed slider (`speed`) is saved but never read; Settings > Shortcuts shows "Return" for confirm but the pill has no Return shortcut; no UI to choose the Live provider (`liveProvider`); no UI to delete a saved key; Safety and Brain sections duplicated on General; Input Monitoring is not listed among permission rows.
