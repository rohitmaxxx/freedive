# macOS app: feature and interaction inventory

Freedive is a rebrand of Freefall (MIT), and the code is the same. This page lists every interaction in the Mac app. Use it as a checklist to confirm that a redesign keeps all of them.

**Conventions**
- File paths are under `app/Sources/` unless they start with `app/`.
- "Key" means the `UserDefaults.standard` key, written by `AppState` (`FreediveApp/AppState.swift`) unless another file is named.
- "Tests" names the test files that exercise the logic behind an item. Most SwiftUI views have no direct test. "none found" means a grep of `app/Tests` found nothing.
- `AppState` is often shortened to `state`.

---

## 0. Persistent storage summary

### UserDefaults keys

| Key | Type / default | Set by |
|---|---|---|
| `mode` | `InputMode` raw (`dry-run`/`background`/`drive`/`guide`), default `background` | Mode segments (popover, Settings, onboarding practice), History "Replay in Dry-run" |
| `brainURL` | String, default `ws://127.0.0.1:8765/v1/session` | Settings > Brain |
| `provider`, `model` | String; first run = `ModelChoice.firstWorking` | Settings > Brain, onboarding agent page, popover model offer |
| `providerPickedForMe` | Bool | Set when the app picked the provider; cleared by any user choice |
| `providerBeforeChatGPT`, `modelBeforeChatGPT` | String | `setUseChatGPTPlan(true)` (`FreediveApp/ChatGPTPlanOption.swift`) |
| `driveConsent` | Bool, default false | Settings > Safety "Allow Drive mode" |
| `confirmRisky` | Bool, default true | Settings > Safety "Ask before…" |
| `countdown` | Int 1…10, default 3 | Settings > Safety "Countdown" |
| `showBuddy` | Bool, default true | Settings > General |
| `followCursor` | Bool, default true | Settings > General |
| `speed` | Double 0/0.5/1, default 0.5 | Settings > General "Speed" (see §8, never read) |
| `seeFreedive` | Bool, default false | Settings > Privacy "Let the model see Freedive" |
| `drawingOn` | Bool, default true | Settings > General "Let Freedive draw on my screen" |
| `drawingsVisible` | Bool, default true | Settings > General "Let the model see its drawings" |
| `cursorSpeed` | `slow/normal/fast`, default `normal` | Settings > General "Pointer speed" |
| `onboarded` | Bool | Onboarding Done |
| `onboardingStep` | `OnboardingStep.key` | Each onboarding page (first run only) |
| `captureMode` | `screen`/`app` | Settings > Privacy, onboarding share page, disclosure window |
| `privateApp` | String | "App to share" pickers |
| `disclosureRecipients` | [String] | "I understand" (onboarding / disclosure window); migrates legacy `disclosureAccepted` |
| `autoStartBrain` | Bool, default true | Settings > Brain |
| `updateDailyCheck` | Bool, default false | Settings > Startup |
| `updateLastCheck` | Date | `UpdateController` (`FreediveApp/UpdateController.swift`) |
| `voiceLocal` | Bool | Settings > Voice "Voice stays on this Mac" |
| `voiceLanguage` | ISO 639-1, "" = detect | Settings > Voice "Language" |
| `speechModel` | `LocalSpeechModel.id` or "" (cloud) | Settings > Voice, onboarding voice page |
| `liveProvider` | String, default `gemini-live:gemini-live-1` (`LiveProviders.forApp`) | No UI (§8) |
| `voiceOn` | Bool, default false | Settings > Voice "Speak replies", onboarding "Also speak replies" |
| `voiceEngine` | `system`/`openai`, default `system` | Settings > Voice, onboarding |
| `voiceName` | String | Settings > Voice |
| `voiceRate` | Double, default 0.5 | Settings > Voice |
| `pointerTolerance` | `sensitive/standard/assistive` | Settings > Safety |
| `companion` | JSON `CompanionSettings` (`talk`, `stop`, `open`, `microphoneUID`, `memoryEnabled`) (`FreediveCore/Companion.swift`) | Settings > Shortcuts / Voice / Privacy, onboarding practice page |
| `talkMovedOffControlSpace` | Bool | `CompanionSettings.load` on a Mac where ⌃Space switches the input source |

### Keychain

Service `ai.freedive.app`. Account names: `OPENROUTER_API_KEY`, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `DEEPSEEK_API_KEY` (`FreediveClient/KeychainWrite.swift`, `FreediveCore/BrainLaunch.swift`).

### Files

| Path | Contents |
|---|---|
| `~/Library/Application Support/Freedive/history.json` | Task history |
| `~/Library/Application Support/Freedive/readiness.json` | Permission status for the terminal `doctor` |
| `~/Library/Application Support/Freedive/brain.json` | Brain location, written by the installer |
| `~/Library/Application Support/Freedive/update-state.json`, `Updates/`, `Freedive-previous.app` | Updater state, downloads, the previous version for rollback |
| `~/Library/Application Support/Freedive/manual-accessibility.json` | Accessibility flags to restore after a crash |
| `~/.freedive/memory.json` | Memory |
| `~/Library/Logs/Freedive/brain.log` (plus `.1`, `.2`, `.3`) | Brain logs |

---

## 1. Menu-bar item and global entry points

All of these are in `FreediveApp/main.swift` unless noted.

| Interaction | What it does | Tests |
|---|---|---|
| Status icon (template Drop outline) | Left-click toggles the command box: the popover, or the floating panel when the popover cannot fit or the icon hides behind the notch (`CommandBox.presentation`). An orange dot appears while active (mic open, Thinking, Working, Waiting) (`StatusIcon`, `MenuBarActivity`). | `MenuBarActivityTests`, `CommandBoxTests`, `PopoverLayoutTests` |
| Status title while connected | Shows `state.menuBarTitle`, for example "Screen → OpenAI". The tooltip is `sendingText` plus "Hold ⌃Space to talk". When disconnected, the tooltip says "Not sending anything". | `DisclosureTests` (indicator wording) |
| Right-click / Control-click menu | Items: update item (title follows the update phase, see §9); "Go back to Freedive X…" (only when a rollback exists); separator; "Settings…" (⌘,); "Quit Freedive" (⌘Q). (`statusMenu()`) | `UpdateSettingsTests` (`updateMenuFollowsThePhase`) |
| Hidden main menu | App menu: "Check for Updates…", "Quit Freedive" (⌘Q). Edit menu: Undo ⌘Z, Redo ⇧⌘Z, Cut, Copy, Paste, Select All. This menu exists so paste works in fields of an accessory app (`installMenu`). | none found |
| Reopen the app (Dock, Finder, Spotlight) | Opens onboarding if not done, else the command box (`applicationShouldHandleReopen`). | none found |
| Talk shortcut (hold) | Default ⌃Space. Changed once to ⌃⇧Space on a Mac where ⌃Space switches the input source, with `talkMovedNote`. Press calls `startListening()`, release calls `stopListening()`. Also silences spoken replies. | `SystemShortcutsTests`, `CompanionTests`, `InputReadinessAppTests`, `ListeningAudioWatchTests` |
| Open-command-box shortcut | Default ⇧⌘Space; can be removed. Refused if it equals talk or stop or macOS holds it (`openShortcutNote`). | `CommandBoxTests` |
| Extra stop shortcut | Optional, none by default. Calls `state.stop()`. | `CompanionTests` |
| Esc twice (within 1 s) | Stops everything. Always on and cannot be changed. Comes from the listen-only input tap (`FreediveClient/InputTap.swift`, `FreediveCore/Safety.swift` `KillSwitch`). | `SafetyTests` |
| Esc once | Stops speaking and clears drawings (`ClientSession.escapePressed`). Cancels a confirmation pill (`.cancelAction`). | `DrawClientTests`, `GuideTests`, `ConfirmPillTests` |
| Shortcut already taken | `shortcutNote` reads "… is already used by another app. Pick another shortcut." | none found |

---

## 2. Command box (popover / floating panel)

File: `FreediveApp/PopoverView.swift`. Width 360. On small screens it scrolls inside `CommandBox.maxHeight`; only the answer, Now and Recent scroll, so the ask field, mode controls and footer stay visible.

| Element | Behaviour | State / keys | Tests |
|---|---|---|---|
| Header: Drop mark, "Freedive", status dot and word | Status: "Not connected", "Connecting", "Not reachable", "Ready", or a buddy word (Listening, Thinking, Working, Waiting for you, Paused…). | `state.status`, `state.label` | `MenuBarActivityTests` |
| Header gear button | Opens Settings. | none | none found |
| Brain problem line | Shown when `brainNote` is set and not connected. Shows a spinner while connecting, or a warning icon plus **Retry** (`state.connect()`) when unreachable. Text is selectable. | `brainNote` | `ForeignBrainTests`, `CompanionRecoveryTests` |
| "Sending" line | Shown only while connected. A dot plus `sendingText`, for example "Sharing your screen with OpenAI". | none | `DisclosureTests` |
| Model offer card | Shown when the model cannot do real work (Demo, or a missing key). The button title is "Use my ChatGPT plan", "Use <Provider>" or "Pick a real model"; "Other models" opens Settings. Accepting may reconnect and ask for the disclosure again. Appearing triggers `checkChatGPTPlan()`. | `ModelChoice.offer`, `acceptModelOffer()` | `ModelChoiceTests`, `FirstModelAppTests` |
| Mic button | Toggles push-to-talk (`startListening` / `stopListening`). Accessibility label is "Talk" or "Stop listening". Tooltip names the talk shortcut. | `state.listening` | `ListeningAudioWatchTests`, `InputReadinessAppTests` |
| Ask field "Ask Freedive to do something" | Return calls `state.ask(draft)`. A missing permission is shown as a notice and the draft is kept. If not connected, the request is queued and `connect()` runs. | `state.draft` | `InputReadinessAppTests` |
| Talk hint | "Hold [keycap] to talk from any app" plus "Instant: 'scroll down'". The tooltip lists `Freedive.instantExamples`. | none | none found |
| Shortcut notice | Shows `talkMovedNote` (with an **OK** button that dismisses it) or `shortcutNote` (with **Change**, which opens Settings). | none | none found |
| Update notice | Shown when the daily check found a release. **Download…** calls `state.openUpdate()` and **Later** clears it. | `updateNote` | none found |
| Live toggle | Switch labelled "Live". The subtitle is "Talk while it watches and acts", or `liveDetail` when on ("provider · N fps"). Calls `setLive(_:)`. Live is refused while the voice stays local, asks for consent for the Live provider's company, and opens the mic continuously. | `state.live` (not persisted) | `LiveRefusedTests`, `LiveReconnectFailureTests`, `ListeningAudioWatchTests` |
| Mode segments | Dry-run, Background, Drive, Guide (`ModeSegments`, `FreediveApp/Components.swift`). Drive is greyed out with tooltip "Turn on Allow Drive mode in Settings first" unless `driveConsent`. Changing the mode closes the session and reconnects if Live is on. A note under the segments explains the mode; on Demo it says Demo always dry-runs. | key `mode` | `BrainLaunchTests` (`effectiveMode`) |
| Answer card | Title is "Answer" or "What happened" (problem). Buttons: **Dismiss**, **Copy** (`copyAnswer`, which notes "Copied" or "Could not copy"), and either **Insert** (types the answer into the focused field through the safety gate in the current mode; notes "Inserting", "Inserted", "Dry run: planned, nothing typed", "Insert did not run", "Not connected to the brain.") or, for a problem, **Copy a report** (`copyReport`). | `answer`, `answerNote`, `answerIsProblem` | `CompanionClientTests`, `DiagnosticReportAppTests` |
| "Now" card | Active task title, elapsed time and a **Stop** button (`state.stop()`, clears queued requests). A step list with glyphs (done, active, waiting, todo, failed); a waiting step shows "in N s". Each step shows its total time. | `state.current` | `TaskBookTests` |
| Recent | The last 3 non-active tasks (glyph, title, duration, age). Empty state: "Nothing yet. Ask for something above." **See all** opens History. | none | `TaskBookTests` |
| Footer | **History**, **Settings**, **Quit** (`NSApp.terminate`). | none | none found |

---

## 3. Input modes

Files: `FreediveCore/Protocol.swift` (`InputMode`), `FreediveApp/Components.swift` (titles and notes), `FreediveCore/BrainLaunch.swift` (`effectiveMode`), `FreediveClient/Executor.swift`, `FreediveClient/ClientSession.swift`.

| Mode | Behaviour | Takeover on user input |
|---|---|---|
| Dry-run | "Shows what it would do. Nothing is clicked." Events are planned and never posted. | Yes, using pointer tolerance |
| Background (default) | "Acts in your apps while you keep working. Your pointer stays put." AX first, else `CGEventPostToPid`. | No (Esc twice still stops) |
| Drive | "Uses your real mouse and keyboard. Move to take over." Needs `driveConsent` and Input Monitoring; without consent it runs as Background. | Yes |
| Guide | "Explains, points and draws. You do the clicking; it never acts." | No |

The Demo provider always runs as Dry-run, or Guide if Guide is chosen.

Tests: `BrainLaunchTests`, `ClientTests` (`wireModeCannotUpgradeInput`, dry-run, drive), `GuideTests`, `GuideParserTests`, `PlanningTakeoverTests`, `PointerToleranceTests`, `InstantClientTests`, `FlightDispatchTests`.

---

## 4. Onboarding window

Files:
- `FreediveApp/OnboardingView.swift`: shell, share, permissions and practice pages.
- `FreediveApp/OnboardingAgentStep.swift`: agent page.
- `FreediveApp/OnboardingVoiceStep.swift`: voice page.
- `FreediveApp/OnboardingArt.swift`: hero art.
- `FreediveCore/Onboarding.swift` (`OnboardingFlow`): order and gates.

The window is 720 x 700. Tests: `OnboardingFlowTests`, `OnboardingAccessibilityTests` (WCAG contrast, VoiceOver labels and hints, Skip never offered on the gates, disclosure text shown word for word, signed-in accounts listed before manual setup).

### Shell

| Element | Behaviour |
|---|---|
| Top bar | Title "Freedive" plus three step pills: 1 Agent, 2 Permissions, 3 Voice. The current pill is filled and finished ones show a check. The VoiceOver label reads "Step N of 3: …". |
| Hero band | Sky gradient with art. Not shown on the agent and voice pages. Share page: `ShareArt` (recipients, private app). Permissions page: `PermissionsArt`. Practice page: `PracticeStage`. |
| **Back** | Previous page. Esc does the same (`.cancelAction`). Hidden on the agent page. |
| **Skip** | Only on the agent page (goes to the disclosure) and on Voice (goes to Practice). Never on a gate. |
| Primary button | "Continue". On the share page it reads "I understand" and calls `acceptDisclosure()`. On practice it reads "Done" and finishes. Return triggers it (`.defaultAction`). Disabled on the share page in Private mode with no app picked, and on Practice until `canFinish`. |
| Footer note | Permissions page: "N of 3 allowed". Practice page without consent: "Agree to what is sent first". |
| Resume | Each page is saved to `onboardingStep` on the first run. A relaunch (for example after macOS asks to quit for Screen Recording) resumes there through the same gates (`OnboardingFlow.resume`). |
| Finish | Sets `onboarded = true`, clears `onboardingStep`, closes the window and connects. |
| Transitions | Slide plus fade, or opacity only under Reduce Motion. |

### Step 1a: Agent page ("Pick your agent")

| Element | Behaviour | State / keys | Tests |
|---|---|---|---|
| First look: "See it work first: try 'scroll down'" (later "Try 'scroll down' again") | Runs a dry run with the Demo brain, no key, no consent and blank frames. Only shown when the app can start its own local brain and no session is open. Result line: "Done in N ms: …" or a reason. | `firstLookState`, `firstLookMS` | `FirstLookTests` |
| "Signed in on this Mac" plus **Check again** | Runs `codex login status`, `claude auth status` and `agy login --status` (`checkAgentAccounts`). While checking, shows "Looking for agents signed in on this Mac". | `agentAccounts` | `AgentAccountsTests` |
| Account rows (Codex, Claude, Antigravity) | Each row shows an icon, the name, the card line and "Data goes to …". The button title comes from `AgentCLI.buttonTitle`, or "Selected" when chosen. Some CLIs route to the manual setup and open it. | `provider` | `AgentAccountsTests`, `OnboardingAccessibilityTests` |
| Codex installed but not ChatGPT-signed-in | Shows an explanation plus the **Sign in with ChatGPT** controls (§6.3). | none | `ChatGPTSignInTests` |
| "Configure manually" (disclosure chevron) | Opens a provider pill row: OpenAI, Anthropic, Gemini, OpenRouter, DeepSeek, Ollama (Local). | none | `OnboardingManualProvidersTests` |
| Key row | A SecureField "Paste your <P> key" and **Check and save**. `KeyCheck` sends one free request to the provider, or to its custom base URL, over an ephemeral session, then saves to the Keychain. Verdict line. **Save without checking** appears when the provider is unreachable or refused. Once saved: "Key saved in Keychain" (or "Key saved, not verified") plus **Replace**. Error: "Could not save to Keychain. Try again." Hint: "Get one at …". Env `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1` allows an http base URL. | Keychain | `KeyCheckTests`, `KeychainDraftTests`, `KeysEndToEndTests` (gated) |
| Ollama (Local) | Shows a pull hint instead of a key row (`BrainLaunch.localPullHint`). | none | `LocalModelDefaultTests` |
| Model field | Monospaced text field. Return applies it to a running brain. | `model` | `OnboardingModelChangeTests` |
| Model picks note | Benchmark picks for the provider (`ModelPicksNote`, `FreediveApp/AppState+FirstModel.swift`). | none | `FirstWorkingModelTests` |
| Data line | "Data goes to …" or "Data stays on this Mac". | none | `DisclosureTests` |
| ChatGPT plan status line | Shown when the plan is unusable, with the reason. | none | `ChatGPTPlanTests` |
| "Just looking? Use the Demo model" | Selects Demo. Then shows a "Demo model" tag plus a line saying Demo never acts. | `provider` | `OnboardingModelChangeTests` |
| Picking a model during "Run onboarding again" | Restarts or reconnects the running brain at once. | none | `OnboardingModelChangeTests` |

### Step 1b: Share page ("What is sent, and to whom") – gate

| Element | Behaviour | Tests |
|---|---|---|
| Disclosure text | `Disclosure.firstRun(...)` word for word. Selectable. | `DisclosureTests`, `OnboardingAccessibilityTests` |
| On-device speech line | `Disclosure.onDeviceSpeech`. | `OnDeviceSpeechDisclosureTests` |
| New-company line | Shown when the disclosure returns because a new company was added since last consent. | `DisclosureTests` |
| Share segments | "Whole screen" or "Private mode: one app" (key `captureMode`). | `CapturePlanTests` |
| App to share picker | Shown in Private mode. Lists running apps with a Dock icon (key `privateApp`). | none found |
| **I understand** | Accepts consent for the current recipients and moves on. | `FirstLookTests`, `InputReadinessAppTests` |

### Step 2: Permissions page – gate (Continue works without grants)

Three rows, in this order:

1. Accessibility. Named "System & App Protection Override" on macOS 27.3 and later (`FreediveCore/ControlPermission.swift`).
2. Screen Recording.
3. Microphone.

- Allowed rows fold to one line with an "Allowed" tag.
- The first missing row is "current": it has the primary button and the "Next" tag.
- The button reads **Open Settings**, or **Allow** for the mic when not yet asked. It calls `PermissionsModel.open(pane)` (`FreediveApp/AppState.swift`), which first triggers the system prompt so the app is listed, then opens System Settings.
- The page polls every 1 s and refreshes when the app becomes active.
- Mic denied or restricted shows a note.
- When the page is reached with everything already allowed, it is skipped.
- The title changes to "All allowed" when all three are granted.
- Tests: `OnboardingFlowTests` (`PermissionFocus`), `ControlPermissionTests`, `PermissionAdvanceTests`.

### Step 3: Voice page ("Talk to it")

| Element | Behaviour | Tests |
|---|---|---|
| "Hold ⌃ control + space to talk, in any app." | Keycaps for the current talk shortcut. | none found |
| Speech-to-text list | Four local models: Parakeet v3 (Recommended, 670 MB), Canary 180M Flash, Whisper Small, Whisper Turbo (`LocalSpeechModel.all`). Each row offers **Download**, a progress bar with "Downloading N%" and **Cancel**, **Try again** on failure, **Use**, or an "In use" tag. A **Cloud** row offers **Use** or "In use". Notes cover a missing Python 3.12/3.13 and a missing runtime. | `SpeechModelsTests`, `SpeechInstallTests` |
| "Also speak replies" switch | Key `voiceOn`. When on, shows reply voice segments "On this Mac" / "OpenAI" (key `voiceEngine`, resets `voiceName`), a **Play a test reply** button, and a note about where the text goes. | `SpokenReplyTests`, `OnboardingModelChangeTests` |

### Practice page ("Try it safely", optional)

| Element | Behaviour | Tests |
|---|---|---|
| **Show me** / **Run again** | Runs a scripted animation on the drawn practice directory (`GuidePhase`): asked, clicking the field, typing "Jev", pressing Search, done. Each step is announced to VoiceOver. Speaks a line if `voiceOn`. | none found |
| "Or try a dry run on your own screen" (with a key) / "Or try 'scroll down' on your screen" (without) | `runDemo()` or `runInstantDemo()`. Needs consent (`flow.maySend`). Result line, for example "Planned N steps. Nothing was clicked." | none found (SelfTest exercises `runDemo`) |
| Mode segments | "Background: acts for you" / "Guide: points, you click" (key `mode`). | none found |
| Safety rows | "Press Esc twice to stop everything, any time." Plus either the confirmations line or "Asking first is off". | none found |
| "Open Freedive at login" switch | `LaunchAtLogin` (SMAppService). Shows a note when approval is needed or registration fails. | `CompanionClientTests` |
| "Remember my recent tasks" switch | `companion.memoryEnabled`. | `CompanionTests` |
| Open-shortcut line | "[⇧⌘Space] opens Freedive from any app…", or a fallback sentence, plus `openShortcutNote` if set. | `CommandBoxTests` |

---

## 5. Disclosure window (standalone)

Files: `FreediveApp/ShareView.swift` (`DisclosureView`, `ShareConsent`). The window is 480 x 250, titled "What Freedive sends", heading "Before Freedive starts".

It opens through `state.showDisclosure()` whenever a connect, push-to-talk, Live or brain report needs consent that is not yet given, unless onboarding is visible.

Contents:
- The disclosure text.
- A new-company line.
- An "App to share" picker in Private mode.
- **I understand** (disabled in Private mode with no app picked).
- A link button **Use Private mode instead** / **Share the whole screen** that toggles `captureMode`.

Accepting resumes whatever waited: Live, queued text, or the demo.

Tests: `DisclosureTests`, `BrainReportedRecipientsTests`, `LiveRefusedTests`, `FirstLookTests`.

---

## 6. Settings window

File: `FreediveApp/SettingsView.swift`. The window is 700 x 520 with a sidebar. Panes: General, Voice, Models, Safety, Shortcuts, Privacy, About. Switches use `CanopySwitch`.

**Note:** the General pane also contains the full Safety section and the full Brain section. The same controls appear again on the Safety pane and the Models pane.

### 6.1 General

| Section | Control | Effect / key | Tests |
|---|---|---|---|
| Behaviour | Input mode (`ModeSegments`) | key `mode` | see §3 |
| Behaviour | Speed slider: Careful, middle, Fast (step 0.5) | key `speed`. Caption: "Careful waits for the screen to settle after every step." **Not read anywhere** (§8). | none |
| Behaviour | "Show the buddy" | key `showBuddy` → `overlay.model.visible` | none found |
| Behaviour | "Follow my cursor when idle" | key `followCursor` → `overlay.model.followPointer` | none found |
| Drawing on screen | "Let Freedive draw on my screen" | key `drawingOn` → `DrawingStore.setPaused(!on)`. New drawings are refused with `draw_paused`. | `DrawClientTests` |
| Drawing on screen | "Let the model see its drawings" | key `drawingsVisible`. Adds capability `draw.visible` (full screen only). Reconnects. | `DrawClientTests` |
| Drawing on screen | Pointer speed: Slow / Normal / Fast | key `cursorSpeed` → `Theme.Buddy.speed` (companion flight speed) | none found |
| Startup | "Open Freedive at login" | `LaunchAtLogin.set` (SMAppService; not stored in defaults). Shows a note when approval is needed or registration fails. | `CompanionClientTests` |
| Startup | "Check for updates once a day" | key `updateDailyCheck` (default off) | `UpdateSettingsTests` |
| Safety | (same as 6.4) | none | none |
| Brain | (same as 6.3 Brain) | none | none |
| Setup | **Run onboarding again** | Closes Settings and opens onboarding from the agent page. Consent stays. | none found |

### 6.2 Voice

| Section | Control | Effect / key | Tests |
|---|---|---|---|
| Voice | Microphone picker: "System default", the device list, and "Not connected (system default)" for a missing saved device | `companion.microphoneUID` | `CompanionTests`, `CompanionClientTests` |
| Voice | Format (read-only): "24 kHz mono, 40 ms chunks" | none | `MicTapFormatTests` |
| Speech to text | "Voice stays on this Mac" (local Whisper server at `http://127.0.0.1:8178/v1`) | key `voiceLocal`. Turning it on ends Live and restarts the brain (`setVoiceLocal`). Shows an extra note when a local speech model is also picked. | `LiveRefusedTests`, `DisclosureTests` |
| Speech to text | Language picker (`BrainLaunch.Voice.languages`) | key `voiceLanguage`. Restarts the brain. Also sets the on-device fallback locale. | `OnDeviceSpeechTests`, `BrainProcessTests` |
| Speech recognition | "Understand speech with": Cloud, or a ready model "(on this Mac)" | key `speechModel`. A model ends Live and restarts the brain. | `SpeechModelsTests` |
| Models on this Mac | Per model: **Download**, progress, **Cancel**, **Remove** (clears `speechModel` if that model is in use), "In use", errors. Notes for a missing runtime or Python. (`SpeechRecognitionSection`, `FreediveApp/SpeechModel.swift`) | none | `SpeechModelsTests`, `SpeechInstallTests` |
| Spoken replies | "Speak replies" | key `voiceOn` | `OnboardingModelChangeTests` |
| Spoken replies | Voice engine: "On this Mac" / "OpenAI (cloud)" | key `voiceEngine`. Changing it resets `voiceName`. | `GuideTests` |
| Spoken replies | Voice picker: Default, then system voices or cloud voices | key `voiceName` | none found |
| Spoken replies | Rate slider (Slow to Fast) | key `voiceRate` | none found |
| Spoken replies | **Play a test reply** | `playTestReply()`. Speaks "Hi, I'm Freedive…". The cloud voice is used only if an OpenAI key is saved. | none found |
| Spoken replies | Note: on-device / OpenAI / needs an OpenAI key | none | none |

The voice controls are disabled while "Speak replies" is off.

### 6.3 Models

| Section | Control | Effect / key | Tests |
|---|---|---|---|
| Brain | Status dot plus Brain URL field (monospace) plus **Retry** when unreachable | key `brainURL`. An invalid URL gives "Enter a valid ws:// or wss:// address in Settings > Brain." | `BrainURLTests` |
| Brain | `brainNote` line | Explains why the brain is not there, or that it moved port | `ForeignBrainTests`, `BrainProcessTests` |
| Brain | "Start the brain automatically" | key `autoStartBrain` | `ForeignBrainTests`, `FirstLookTests` |
| Brain | Provider picker (all of `BrainLaunch.providers`, including ChatGPT plan and Demo) plus a model text field (Return applies) | keys `provider`, `model`. Changing provider pre-selects a model and restarts the brain. | `OnboardingModelChangeTests`, `ModelChoiceTests` |
| Brain | `ModelPicksNote` | none | `FirstWorkingModelTests` |
| Brain | `ChatGPTPlanRow`: toggle "Use my ChatGPT plan" (disabled unless usable or already on), explainer, status line plus **Check again**, sign-in controls (§6.3.1) | Turning it on saves the previous provider. Turning it off restores it (never back to Demo). | `ChatGPTPlanTests`, `ChatGPTSignInTests` |
| API keys | Key picker (account names) | none | none |
| API keys | When saved: "Saved in Keychain" plus **Replace**. Otherwise a SecureField "Paste the key" plus **Save** (no network check here). Error "Could not save to Keychain. Try again." Saving on Demo switches to that key's provider and restarts the brain (`keySaved`). | Keychain | `KeychainDraftTests`, `ModelChoiceTests` |
| API keys | Explanatory text about how keys are handled | none | none |

**6.3.1 ChatGPT sign-in controls** (`ChatGPTSignInControls`, `FreediveApp/ChatGPTPlanOption.swift`):
- Idle and Codex installed but not ChatGPT-signed-in: **Sign in with ChatGPT** runs `codex login`.
- Waiting: spinner plus "Finish signing in on the page Codex opened in your browser." plus **Cancel**, and **No page opened? Open the sign-in page** once a URL is parsed.
- Failed: the reason plus **Try again**.
- Codex not installed: "The Codex CLI is not installed…".
- On success the ChatGPT plan is selected, or the brain restarts if the plan was already selected.

### 6.4 Safety

| Control | Effect / key | Tests |
|---|---|---|
| "Ask before sending, deleting, paying or entering a password" | key `confirmRisky`. Sent as `confirmations` in `session.create`. Reconnects. | `DisclosureTests` (`sessionCreateCarriesCaptureAndConfirmations`) |
| Countdown stepper 1–10 s | key `countdown`. Applied to the open session immediately. | `ConfirmPillTests`, `ClientTests` |
| "Allow Drive mode" | key `driveConsent`. Turning it off while in Drive switches to Background. | `BrainLaunchTests`, `CompanionClientTests` |
| "Stop: Esc twice, always on" (read-only) | none | `SafetyTests` |
| Pointer tolerance: Sensitive / Standard / Assistive | key `pointerTolerance`. Reconnects. Used in Drive and Dry-run. | `PointerToleranceTests`, `InstantClientTests` |

### 6.5 Shortcuts

All recorders are `ShortcutRecorder` (`FreediveApp/ShortcutRecorder.swift`): a keycap, **Change** / **Cancel**, and **Remove** where removable. While recording, Esc cancels. A blocking conflict is refused in red; a soft conflict is kept with an amber warning (`ShortcutRules.conflict`).

| Row | Behaviour | Tests |
|---|---|---|
| Push to talk (hold) | Not removable (`companion.talk`). | `CompanionTests`, `SystemShortcutsTests` |
| Open the command box | Removable (`companion.open`). Shows `openShortcutNote` in red. | `CommandBoxTests` |
| Stop everything | Read-only keycap "Esc Esc". | `SafetyTests` |
| Also stop with | Removable (`companion.stop`). | `CompanionTests` |
| Confirm / cancel | Read-only keycaps "Return" and "Esc" (§8: the pill has no Return shortcut). | `ConfirmPillTests` |
| `shortcutNote` | Red text when the talk or stop shortcut is taken. | none found |
| **Restore ⌃Space** | Shown when talk is not the default. | none found |

### 6.6 Privacy

| Section | Control | Effect / key | Tests |
|---|---|---|---|
| What leaves your Mac | Share: "Whole screen" / "Private mode: one app" | key `captureMode`. Reconnects. | `CapturePlanTests`, `MaskTests`, `DisplayMoveTests` |
| What leaves your Mac | App to share | key `privateApp` (`SettingsView.appChoices` keeps a saved app listed) | none found |
| What leaves your Mac | Indicator sentence, explanation, memory line, app-notes line | none | `DisclosureTests` |
| What the model sees | "Let the model see Freedive" | key `seeFreedive` → `capture.includeOwnWindows` and `overlay.setVisibleToCapture`. Applied on the next session. | none found |
| Memory | "Remember my recent tasks and preferences" | `companion.memoryEnabled`. Sends `memory.set`. | `CompanionTests`, `CompanionClientTests` |
| Memory | Lists remembered preferences and tasks, or "Nothing remembered yet." | `MemoryStore.load` | `CompanionTests` |
| Memory | **Clear memory** (disabled when empty) | `state.clearMemory()` | `CompanionTests` |
| Notes for one app | Explanation, recipient line, "Notes are off in the brain's config" note, per-app lists with **Remove** (confirmation dialog "Remove all notes for X?" with **Remove all notes** / **Cancel**), an App picker, a Note field ("One line, up to 200 characters"), **Add note**, error text | Through `python -m freedive.cli notes --json` (`FreediveApp/AppNotesModel.swift`) | `AppNotesTests` |
| Permissions | Screen Recording, Accessibility/Control, Microphone rows with a check plus **Open** (or **Allow** for the mic). Shows a control-permission note and a stale-grant note. Refreshes on activation. | `PermissionsModel`, `MicrophonePermission` | `InputReadinessAppTests`, `ControlPermissionTests` |

### 6.7 About

| Control | Effect | Tests |
|---|---|---|
| Drop mark, "Freedive", "Version 0.3.0. Open source, model-agnostic." | `Freedive.version` | none |
| **Copy a report** plus "Copied" / "Could not copy", and the list of what the report contains (`DiagnosticReport.contents`) | Writes the facts and allow-listed brain log lines (keys redacted) to the pasteboard | `DiagnosticReportAppTests` |

---

## 7. History window

File: `FreediveApp/HistoryView.swift`. The window is 780 x 520.

| Element | Behaviour | Tests |
|---|---|---|
| Sidebar list grouped Today / Yesterday / Earlier | Each row: glyph (active / done / failed), title, start time, duration. | `HistoryViewTests` |
| Search ("Search tasks") | Case-insensitive title filter; surrounding whitespace is trimmed. Empty states: "No tasks yet" and "No tasks match your search". | `HistoryViewTests` |
| Detail header | Title. Meta line: day, time, mode, number of actions, duration, plus ", N s of it waiting for you". Task notes in a box. | none found |
| Clock legend and per-action bars | See, Send, Think, Act, App, Check, with "Waited for you" hatch. Each row: number, command line, words, ok/✗, stacked bar, total. Tooltip lists ms per clock. | `TaskBookTests` (data) |
| **Replay in Dry-run** | Sets `state.mode = .dryRun` (persisted) and sends the title with `replay: true`, so the task is never remembered. | `CompanionClientTests` (`historyReplayIsSentAsAReplayAndNeverRemembered`) |
| **Copy log** | Copies "line \t N.NN s" for each step to the general pasteboard. | none found |

---

## 8. On-screen companion (overlay)

Files are in `FreediveClient/UI/`.

| Interaction | Behaviour | Tests |
|---|---|---|
| Drop (buddy) | Follows the pointer when idle (`followCursor`). Flies along an arc to each action target. Its state gradient matches the `BuddyState`. Hidden when `showBuddy` is off. | `FlightDispatchTests`, `RestingLabelTests` |
| Label pill | State dot, label text, **Stop** button (accessibility label "Stop task") → `userStop`. | `RestingLabelTests` |
| Confirmation pill | Countdown ring, summary, "in N s", **Cancel** (Esc), **Now**. Hovering pauses the countdown. Approval is ignored for the first 0.5 s and from injected input. Timeout means "no". VoiceOver actions are "Cancel" and "Do it now". | `ConfirmPillTests` |
| Speech bubble | `say` text and Live transcripts. | `GuideTests` |
| Error / notice | Up to 40 characters on the pill (`CompanionNotice`). The full text goes to the popover answer card as a problem. Examples: "No microphone audio", "Microphone stopped: no sound", "Microphone stopped: Live is off", "Microphone unavailable", "No brain to talk to: Live is off", "Another program answered as the brain", "Blocked for safety", reconnecting and gave-up notices. | `CompanionNoticeTests`, `ListeningAudioWatchTests`, `CompanionRecoveryTests` |
| Ink and points (Guide) | Arrows, circles, highlights, `point` with a label. | `GuideTests`, `GuideEndToEndTests` (gated) |
| Drawings layer | Boxes, arrows, steps, notes, pen/marker ink, the answer card (with **Copy** and **✕**; a click dismisses it). Left-click dismisses a drawing. Right-click opens a menu: "Erase this drawing", "Erase drawings in this window". Esc clears all drawings. Drawings follow their window and are never drawn over password fields. | `DrawClientTests`, `DrawTests` |
| Mic level rings | Driven by `setMicLevel` while listening. | none found |

---

## 9. Updates UI

File: `FreediveApp/UpdateController.swift`. Tests: `UpdateSettingsTests`, `UpdateCheckTests`, `UpdateInstallTests`, `app/scripts/e2e_update.sh`.

| Step | UI |
|---|---|
| Menu item titles | "Check for Updates…", "Checking for Updates…" (disabled), "Download Freedive X…", "Downloading Freedive X… N%" (disabled), "Restart to Install Freedive X…", "Installing…" (disabled). |
| User check, new version found | Alert "Freedive X is available (you have Y). Download?" with **Download** / **Later** / **Release notes**. |
| Daily check (opt-in) | Never shows an alert. Sets the popover update notice. |
| Download finished and staged | Alert "Ready. Restart and install?" with **Restart** / **Later**. Return presses Later. |
| A task is running | Restart is refused with the reason from `UpdateCheck.installGate`: active task, open mic, pending confirmation, queued text or input, or a held key. |
| App translocated | "macOS is running Freedive from a temporary copy. Move Freedive to Applications…" |
| Failure | Alert "Freedive could not update" with **OK** / **View releases**. |
| Rollback after the brain fails twice | Alert "Go back to Freedive X?" with **Go back to X** / **Keep Y** (default Keep). Also available from the status menu. |
| No brain installed | `BrainLaunch.notInstalledMessage`: "Freedive could not find its brain. In the Freedive folder, run: make app". |

---

## 10. Other states, errors and notices

| Situation | What the user sees | Source | Tests |
|---|---|---|---|
| Permission missing when asking or talking | Pill short line plus the full text in the answer card. The draft is kept. | `InputReadiness.blocking`, `AppState.ask`/`startListening` | `InputReadinessAppTests` |
| No key for provider | "<P> needs a key. Paste it in Settings > Models." (`missingKey`) and the model offer card | `AppState.missingKey`, `ModelChoice.offer` | `ModelChoiceTests` |
| Brain starting | "Starting the brain" with a spinner in the popover | `connect()` | none found |
| Port held by a non-brain program | `movedNote` | `BrainProcess.movedNote` | `BrainProcessTests` (gated on .venv) |
| A brain the app did not start holds the port | `BrainLaunch.foreignListenerNote` | `connect()` | `ForeignBrainTests` |
| Using an external brain | `externalBrainNote` | `BrainLaunch.externalBrainNote` | `BrainLaunchTests` |
| Brain did not answer `session.create` within 10 s | "The brain did not answer in time, so nothing was sent to it." | `ClientSession.noAnswer` | `BrainProofTests` |
| Brain failed the owner proof | "Another program is answering on the brain's port…" | `ClientSession.unverifiedBrain` | `BrainProofTests` |
| Connection dropped | Pill "Lost the brain. Reconnecting" (full text says "try n of 5"; delays 0.5/1/2/4/8 s), then "Back online", or "Can't reach the brain" after the last try | `AppState.recover`, `CompanionNotice.reconnecting/reconnected/gaveUp` | `CompanionRecoveryTests`, `CompanionNoticeTests` |
| Brain reports a company that was not accepted | Session closes and the disclosure is shown | `AppState.wire` | `BrainReportedRecipientsTests` |
| Live while voice is local | `CompanionNotice.liveRefused` | `setLive` | `LiveRefusedTests` |
| Drive without Input Monitoring | Session refused: "Drive requires Input Monitoring" | `ClientSession.start` | none found |
| Mode change during the first look | "Stopped: the mode changed." | `AppState.mode` didSet | `FirstLookTests` |

---

## 11. Not a user-facing UI, but a user-visible side effect

- `readiness.json` is written at launch and on each request (`AppState.recordStatus`).
- `codex` / `claude` / `agy` status commands run at launch (Codex only) and on the agent page. Only categories are kept.
- An Ollama model list is fetched over loopback on first launch (`pickFirstModel`).

---

## Inconsistencies and dead UI found while inventorying

1. **Speed slider is dead.** Settings > General "Speed" (Careful/Fast, key `speed`) is saved but never read by any session, executor or brain argument. A grep for `.speed` in `FreediveApp` and `FreediveClient/ClientSession.swift` shows only drawing speeds.
2. **"Confirm / cancel: Return / Esc"** (Settings > Shortcuts) does not match `ConfirmPill`. The pill deliberately has no Return shortcut (`FreediveClient/UI/BuddyViews.swift`, tested in `ConfirmPillTests`).
3. **No UI to choose the Live provider.** The `liveProvider` key exists, but there is no control for it.
4. **No UI to delete a saved API key.** Keys can only be replaced. `KeychainStore.delete` is used only in tests.
5. **Duplicate controls.** The Safety and Brain sections appear on both General and Safety/Models panes.
6. **History "Replay in Dry-run" permanently switches the global mode** (`state.mode = .dryRun` is persisted).
7. **Input Monitoring is not listed** among the permission rows in onboarding or Settings > Privacy, although Drive requires it and the takeover tap uses it.

## Unverified / open questions

- The exact button titles and lines for each `AgentCLI` (`buttonTitle`, `cardLine`, routes) and each `KeyCheck.Verdict.message` are in `FreediveCore/AgentAccounts.swift` and `FreediveCore/KeyCheck.swift`. They are not copied here.
- The exact wording of every `CompanionNotice.error(code:)` case (`FreediveCore/CompanionNotice.swift`) is not copied here.
- The contents of `Disclosure.firstRun`, the indicator strings and `DiagnosticReport.contents` are not copied here.
- "Tests" columns were built by grepping symbol names in `app/Tests`. A view-level behaviour may be covered indirectly by a test this grep missed.
