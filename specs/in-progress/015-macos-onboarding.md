# 015: macOS onboarding

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | macOS 14+ (Freedive.app) |
| Inventory IDs | MAC-07, MAC-08, MAC-09, MAC-10, MAC-11, MAC-12, MAC-13 |
| Related specs | 001-voice-push-to-talk-and-speech-to-text, 010-providers-and-model-selection, 011-chatgpt-codex-sign-in, 016-macos-settings-and-popover, 020-privacy-disclosure-and-redaction |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

First-run window that takes a new user from "nothing set up" to a working, consented, permitted Freedive. Pages, in order (`OnboardingStep`: `agent`, `share`, `permissions`, `voice`, `practice`):

| Page | Pill | Gate? | File |
|---|---|---|---|
| Agent ("Pick your agent") | 1 Agent | No (Skip allowed) | `FreediveApp/OnboardingAgentStep.swift` |
| Share ("What is sent, and to whom") | 1 Agent | Yes: consent | `FreediveApp/ShareView.swift`, `FreediveApp/OnboardingView.swift` |
| Permissions | 2 Permissions | Yes (Continue works without grants) | `FreediveApp/OnboardingView.swift`, `FreediveClient/PermissionAdvance.swift`, `FreediveCore/ControlPermission.swift` |
| Voice ("Talk to it") | 3 Voice | No (Skip allowed) | `FreediveApp/OnboardingVoiceStep.swift` |
| Practice ("Try it safely") | optional | Finish needs consent | `FreediveApp/OnboardingView.swift`, `FreediveApp/OnboardingArt.swift` |

Order and gates live in `FreediveCore/Onboarding.swift` (`OnboardingFlow`). Paths are under `app/Sources/`.

## 2. Business requirements

- BR-1: A new user can see Freedive work before giving a key, consent or any permission.
- BR-2: Nothing leaves the Mac before the user has read and accepted what is sent and to which companies.
- BR-3: The user can choose a signed-in agent CLI, a provider key, a local model or the Demo model without editing files.
- BR-4: macOS permissions are requested one at a time with a direct path to System Settings.
- BR-5: Onboarding survives the relaunch macOS forces after a Screen Recording grant.
- BR-6: Onboarding is accessible (VoiceOver, WCAG AA contrast, Reduce Motion).

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Window 720 x 700, title "Freedive", three step pills (1 Agent, 2 Permissions, 3 Voice); current pill filled, finished pills show a check; VoiceOver reads "Step N of 3: …". | `OnboardingView.swift` | MAC-07 |
| FR-2 | Back goes to the previous page (Esc = `.cancelAction`); hidden on the agent page. Skip only on Agent (to the disclosure) and Voice (to Practice); never on a gate. | `OnboardingFlow` | MAC-07 |
| FR-3 | Each page is saved to UserDefaults `onboardingStep` on the first run; a relaunch resumes there through the same gates (`OnboardingFlow.resume`). | `Onboarding.swift` | MAC-07 |
| FR-4 | Finish sets `onboarded = true`, clears `onboardingStep`, closes the window and connects. "Run onboarding again" (Settings > General) opens at the agent page and keeps consent. | `OnboardingView.swift`, `SettingsView.swift` | MAC-07 |
| FR-5 | Nothing is sent to a brain before consent, from any page or path (`OnboardingFlow.maySend`). Changing the agent after consent blocks sending until consent is given again. | `Onboarding.swift` | MAC-07, MAC-10 |
| FR-6 | Agent page lists agent CLIs signed in on this Mac (Codex, Claude, Antigravity) found by `codex login status`, `claude auth status`, `agy login --status`, with **Check again**; signed-in accounts are listed before manual setup. Only a category is kept from CLI output. | `OnboardingAgentStep.swift`, `FreediveCore/AgentAccounts.swift` | MAC-08 |
| FR-7 | Claude Code sign-in leads to an API key, not to its plan. Codex installed but not ChatGPT-signed-in shows **Sign in with ChatGPT** (spec 011). | `AgentAccounts.swift`, `ChatGPTPlanOption.swift` | MAC-08 |
| FR-8 | "Configure manually" offers OpenAI, Anthropic, Gemini, OpenRouter, DeepSeek, Ollama (Local). Every key provider has a key row: SecureField "Paste your <P> key", **Check and save** (`KeyCheck` sends one free request, key in a header, over an ephemeral session, then saves to Keychain), **Save without checking** when unreachable/refused, "Key saved in Keychain" / "Key saved, not verified" plus **Replace**, error "Could not save to Keychain. Try again.". | `OnboardingAgentStep.swift`, `FreediveCore/KeyCheck.swift` | MAC-08 |
| FR-9 | A base URL the brain would refuse never receives the key; cleartext `http://` base URL allowed only with `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1`. | `KeyCheck.brainAllows` | MAC-08 |
| FR-10 | Ollama (Local) shows the exact pull command (`BrainLaunch.localPullHint`) instead of a key row. | `BrainLaunch.swift` | MAC-08 |
| FR-11 | Model field (monospace, Return applies to a running brain); model picks note; data line "Data goes to …" / "Data stays on this Mac"; "Just looking? Use the Demo model" selects Demo, with a line saying Demo never acts. Picking a model during "Run onboarding again" restarts or reconnects the running brain; on the first run it connects nothing. | `OnboardingAgentStep.swift`, `AppState+FirstModel.swift` | MAC-08 |
| FR-12 | First look: "See it work first: try 'scroll down'" runs an instant dry run with the Demo brain: no key, no consent, blank frames, no capture. Offered only when the app can start its own local brain and no session is open. Result "Done in N ms: …" or a reason; ends with no session; Stop or a mode change ends it ("Stopped: the mode changed."). | `OnboardingAgentStep.swift` (`firstLookState`, `firstLookMS`) | MAC-09 |
| FR-13 | Share page shows `Disclosure.firstRun(...)` word for word (selectable), the on-device speech line, and a new-company line when a company was added since last consent. Segments "Whole screen" / "Private mode: one app" (key `captureMode`); "App to share" picker in Private mode (key `privateApp`). | `ShareView.swift`, `FreediveCore/Disclosure.swift` | MAC-10 |
| FR-14 | Primary button reads **I understand** and calls `acceptDisclosure()` (stores `disclosureRecipients`); disabled in Private mode with no app picked. | `ShareView.swift` | MAC-10 |
| FR-15 | Permissions page rows in order: Accessibility (named "System & App Protection Override" on macOS 27.3+), Screen Recording, Microphone. Allowed rows fold with an "Allowed" tag; the first missing row is current ("Next" tag, primary button **Open Settings**, or **Allow** for an unasked mic) and calls `PermissionsModel.open(pane)`. Polls every 1 s and on activation; footer "N of 3 allowed"; title "All allowed"; skipped if all are already allowed. | `OnboardingView.swift`, `ControlPermission.swift` | MAC-11 |
| FR-16 | Auto-advance after a grant happens once the delay finishes and only if the permission is still granted; a pending advance never skips another page. | `PermissionAdvance.swift` | MAC-11 |
| FR-17 | Quit & Reopen path: after macOS asks to relaunch for Screen Recording, the flow resumes on the saved page (FR-3). | `OnboardingFlow.resume` | MAC-11 |
| FR-18 | Voice page: keycaps for the talk shortcut ("Hold ⌃ control + space to talk, in any app."); list of four on-device models (Parakeet v3 Recommended 670 MB, Canary 180M Flash, Whisper Small, Whisper Turbo) with **Download**, "Downloading N%" + **Cancel**, **Try again**, **Use**, "In use", and a **Cloud** row; notes for missing Python 3.12/3.13 or runtime. | `OnboardingVoiceStep.swift`, `FreediveCore/SpeechInstall.swift` | MAC-12 |
| FR-19 | "Also speak replies" switch (key `voiceOn`) with "On this Mac" / "OpenAI" (key `voiceEngine`, resets `voiceName`) and **Play a test reply**; spoken replies stay off for upgrading users and keep an explicit choice. A picked speech model keeps Live off and says so. | `OnboardingVoiceStep.swift` | MAC-12 |
| FR-20 | Practice page: **Show me** / **Run again** plays a scripted animation on the drawn practice directory (`GuidePhase`: asked, clicking the field, typing "Jev", pressing Search, done), each step announced to VoiceOver. | `OnboardingView.swift`, `OnboardingArt.swift` | MAC-13 |
| FR-21 | Practice: "Or try a dry run on your own screen" (`runDemo()`) or "Or try 'scroll down' on your screen" (`runInstantDemo()`), both need consent; result line e.g. "Planned N steps. Nothing was clicked." Mode segments "Background: acts for you" / "Guide: points, you click". Safety rows ("Press Esc twice to stop everything, any time."). "Open Freedive at login" (SMAppService), "Remember my recent tasks" (`companion.memoryEnabled`), open-shortcut line. **Done** disabled until `canFinish`; footer "Agree to what is sent first" without consent. | `OnboardingView.swift` | MAC-13 |
| FR-22 | Transitions slide plus fade; opacity only under Reduce Motion. | `OnboardingView.swift` | MAC-07 |

## 4. Non-functional requirements

- Accessibility: every screen has VoiceOver labels and hints; text meets WCAG AA contrast in light and dark.
- Agent CLI status checks time out individually and stop the whole process group; a hanging CLI does not hold up the others.
- `KeyCheck` uses an ephemeral URL session; one request per check.
- Swift tests run offline with `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests` (`app/scripts/test.sh`).
- `--render-onboarding DIR` renders every page to PNG (light and dark) without a visible screen.

## 5. User journeys

1. Curious user: Agent page, "See it work first" (Demo dry run, nothing sent) → "Just looking? Use the Demo model" → I understand → Permissions → Voice (Skip) → Practice → Done.
2. Codex user: Agent page shows Codex signed in → choose → share page names OpenAI → I understand → grant Accessibility, Screen Recording (macOS asks to relaunch) → app relaunches on Permissions → Microphone → Voice: download Parakeet v3 → Done.
3. Key user: Configure manually → Anthropic → paste key → Check and save → "Key saved in Keychain" → continue as above.
4. Returning user: Settings > General > Run onboarding again → change model → running brain restarts at once; consent kept unless a new company appears.

## 6. UI requirements

Exact strings (from `docs/features/macos-app-features.md` §4 and code): "Pick your agent", "See it work first: try 'scroll down'", "Try 'scroll down' again", "Signed in on this Mac", "Check again", "Looking for agents signed in on this Mac", "Configure manually", "Paste your <P> key", "Check and save", "Save without checking", "Key saved in Keychain", "Key saved, not verified", "Replace", "Could not save to Keychain. Try again.", "Just looking? Use the Demo model", "What is sent, and to whom", "Whole screen", "Private mode: one app", "I understand", "Open Settings", "Allow", "Allowed", "Next", "N of 3 allowed", "All allowed", "Talk to it", "Also speak replies", "Play a test reply", "Try it safely", "Show me", "Run again", "Done", "Agree to what is sent first".

Buttons: primary = Return (`.defaultAction`); Back = Esc.

## 7. API requirements

| Interface | Use |
|---|---|
| `codex login status`, `claude auth status`, `agy login --status` | Agent detection (trimmed env, no keys, trusted absolute paths only) |
| Provider free endpoints via `KeyCheck` | Key verification |
| `python -m freedive.cli speech-model install/status/remove <spec>` | Voice page model list (line protocol: `progress 0.NN`, `ready`, `error <why>`, `<spec> ready\|missing`) |
| `session.create` (`capture`, `confirmations`, `mode`) | Sent only after consent |
| `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL` | Allows http base URL in KeyCheck |
| App launch flag `--render-onboarding DIR` | Offscreen render of every page |

## 8. Data requirements

| Store | Keys / items |
|---|---|
| UserDefaults | `onboarded`, `onboardingStep`, `provider`, `model`, `providerPickedForMe`, `captureMode`, `privateApp`, `disclosureRecipients` (migrates legacy `disclosureAccepted`), `speechModel`, `voiceOn`, `voiceEngine`, `voiceName`, `mode`, `companion` (`memoryEnabled`) |
| Keychain | service `ai.freedive.app`, account = env var name (`OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `OPENROUTER_API_KEY`, `DEEPSEEK_API_KEY`) |
| Files | `~/.freedive/memory.json` (when memory on); speech models via the brain's data folder |

## 9. Security requirements

- SEC-1: No frame, audio or text reaches a brain before consent; the first look uses blank frames and captures nothing.
- SEC-2: Consent is per recipient set; a new company re-opens the disclosure.
- SEC-3: Keys are typed only into SecureFields, saved only to Keychain, cleared from the draft once saved, never shown back.
- SEC-4: A key is never sent to a base URL the brain would refuse.
- SEC-5: Agent CLIs run from trusted absolute paths with no API keys in their environment; only a status category is kept.
- SEC-6: Skip is never offered on the disclosure or the permissions page.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | The flow has three steps then an optional Practice, and a walked flow passes every gate. | FR-1, FR-2 |
| AC-2 | Back reaches every earlier page; Skip never skips consent or the permission check. | FR-2 |
| AC-3 | A relaunch resumes where the first run left off. | FR-3, FR-17 |
| AC-4 | Finishing needs consent and the permissions page. | FR-4 |
| AC-5 | Nothing can be sent before consent from any path or step; Continue stops at the disclosure until consent. | FR-5 |
| AC-6 | Changing the agent after consent blocks sending until asked again. | FR-5 |
| AC-7 | Signed-in agent CLIs are detected (signed in / signed out / missing), only a category is kept, Claude leads to an API key, a hanging CLI times out alone, and the child gets no keys and a trusted path. | FR-6, FR-7 |
| AC-8 | Signed-in accounts are listed before manual setup. | FR-6 |
| AC-9 | Every key provider (incl. DeepSeek) can be configured manually and every manual choice is a known provider. | FR-8 |
| AC-10 | KeyCheck sends one free request with the key in a header, never for a provider without a key, and never to a refused base URL. | FR-8, FR-9 |
| AC-11 | A failed Keychain save keeps the draft for retry; whitespace is never saved. | FR-8 |
| AC-12 | Ollama shows the exact pull command. | FR-10 |
| AC-13 | Picking a model in onboarding applies it to the running brain; on the first run it connects nothing; the Demo line never promises that nothing leaves the Mac. | FR-11 |
| AC-14 | First look starts the Demo brain with no key before the disclosure, captures nothing, is offered only with an app-started local brain and no open session, reports time or the failure, leaves no session, and ends on Stop or mode change. | FR-12 |
| AC-15 | The disclosure shown is the disclosure text word for word, names the provider, and names Apple on-device speech as on this Mac. | FR-13 |
| AC-16 | Consent loads the stored recipient set or migrates the old flag; a new company asks again. | FR-13, FR-14 |
| AC-17 | Permissions fold allowed rows and open the first missing one; allowed permissions are not asked again. | FR-15 |
| AC-18 | macOS 27.3+ names the "System & App Protection Override" page; older macOS keeps Accessibility. | FR-15 |
| AC-19 | Auto-advance happens only once the delay finishes with the permission still granted, and never skips another page. | FR-16 |
| AC-20 | Voice page model install reports progress and returns a ready model; cancel leaves it missing; a hash mismatch is shown and nothing is selected. | FR-18 |
| AC-21 | Spoken replies stay off for upgrading users and keep an explicit choice; onboarding says a speech model keeps Live off. | FR-19 |
| AC-22 | Every onboarding screen has VoiceOver labels and hints and meets AA contrast in light and dark. | FR-1, FR-22 |
| AC-23 | Practice "Show me" plays the scripted Guide phases with VoiceOver announcements. | FR-20 |
| AC-24 | Practice "Or try a dry run on your own screen" runs only after consent and reports "Planned N steps. Nothing was clicked." | FR-21 |
| AC-25 | "Open Freedive at login" is off until turned on and explains approval and errors; memory switch maps to `companion.memoryEnabled`. | FR-21 |
| AC-26 | Real TCC prompts: Open Settings lists Freedive in the right System Settings pane and a real Screen Recording grant leads to Quit & Reopen and resume. | FR-15, FR-17 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift | `threeStepsThenAnOptionalPractice`, `walkedFlowPassesEveryGate` | Swift |
| AC-2 | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift; app/Tests/FreediveAppTests/OnboardingAccessibilityTests.swift | `backGoesToEveryEarlierPage`, `skipNeverSkipsConsentOrThePermissionCheck`; `skipIsNeverOfferedOnTheDisclosureOrPermissions` | Swift |
| AC-3 | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift | `aRelaunchResumesWhereTheFirstRunLeftOff` | Swift |
| AC-4 | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift | `finishingNeedsConsentAndThePermissionsPage` | Swift |
| AC-5 | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift | `nothingCanBeSentBeforeConsentFromAnyPathOrStep`, `continueStopsAtTheDisclosureUntilConsent` | Swift |
| AC-6 | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift | `changingTheAgentAfterConsentBlocksSendingUntilAskedAgain` | Swift |
| AC-7 | app/Tests/FreediveCoreTests/AgentAccountsTests.swift | `signedInSignedOutAndMissing`, `classifyKeepsOnlyACategory`, `claudeLeadsToAnAPIKeyNotItsPlan`, `aHangingCLITimesOutAndDoesNotHoldUpTheOthers`, `theChildGetsNoKeysAndATrustedPath`, `untrustedOrRelativeCandidatesAreNeverRun` | Swift |
| AC-8 | app/Tests/FreediveAppTests/OnboardingAccessibilityTests.swift | `theAgentPageOffersSignedInAccountsBeforeManualSetup` | Swift |
| AC-9 | app/Tests/FreediveAppTests/OnboardingManualProvidersTests.swift | `everyKeyProviderCanBeConfiguredManuallyInOnboarding`, `configureManuallyOffersDeepSeek`, `everyManualChoiceIsAKnownProvider` | Swift |
| AC-10 | app/Tests/FreediveCoreTests/KeyCheckTests.swift | `everyKeyProviderHasAFreeCheckWithTheKeyInAHeader`, `noRequestForAProviderWithoutKey`, `aBaseURLTheBrainWouldRefuseNeverGetsTheKey`, `theBrainsRuleForBaseURLs` | Swift |
| AC-11 | app/Tests/FreediveClientTests/KeychainDraftTests.swift | `failedKeyReplacementKeepsTheDraftForRetry`, `whitespaceIsNotSentToKeychain` | Swift |
| AC-12 | app/Tests/FreediveCoreTests/LocalModelDefaultTests.swift | `onboardingNamesTheExactPullCommand` | Swift |
| AC-13 | app/Tests/FreediveAppTests/OnboardingModelChangeTests.swift | `pickingAModelInOnboardingAppliesItToTheRunningBrain`, `onFirstRunAModelChangeConnectsNothing`, `demoLineDoesNotPromiseNothingLeavesTheMac` | Swift |
| AC-14 | app/Tests/FreediveAppTests/FirstLookTests.swift | `firstLookStartsTheDemoBrainWithNoKeyBeforeTheDisclosure`, `theFirstLookSessionCapturesNothing`, `firstLookIsOfferedOnlyWhenTheAppStartsItsOwnLocalBrainAndNothingIsOpen`, `aFinishedFirstLookSaysHowLongItTookAndLeavesNoSession`, `aFailedFirstLookSaysWhyAndEnds`, `stopAndAModeChangeEndTheFirstLook` | Swift |
| AC-15 | app/Tests/FreediveAppTests/OnboardingAccessibilityTests.swift; app/Tests/FreediveCoreTests/DisclosureTests.swift; app/Tests/FreediveCoreTests/OnDeviceSpeechDisclosureTests.swift | `theDisclosureShownIsTheDisclosureTextWordForWord`; `firstRunTextNamesTheProvider`; `theDisclosureNamesAppleSpeechAsOnThisMac` | Swift |
| AC-16 | app/Tests/FreediveCoreTests/DisclosureTests.swift | `consentLoadsTheSetOrMigratesTheOldFlag`, `switchingToDeepSeekAsksAgainAndNamesIt`, `switchingBackToAnAcceptedCompanyDoesNotAsk` | Swift |
| AC-17 | app/Tests/FreediveCoreTests/OnboardingFlowTests.swift | `permissionsFoldAllowedAndOpenTheFirstMissing`, `allowedPermissionsAreNotAskedAgain` | Swift |
| AC-18 | app/Tests/FreediveCoreTests/ControlPermissionTests.swift | `macOS27Point3AndLaterNameTheOverridePage`, `olderMacOSKeepsAccessibilityAndNoNote` | Swift |
| AC-19 | app/Tests/FreediveClientTests/PermissionAdvanceTests.swift | `stillGrantedPermissionAdvancesOnceTheDelayFinishes`, `revokedPermissionDoesNotAdvanceThePage`, `pendingPermissionAdvanceDoesNotSkipAnotherPage` | Swift |
| AC-20 | app/Tests/FreediveAppTests/SpeechModelsTests.swift | `installReportsProgressAndHandsBackTheReadyModel`, `cancelStopsTheToolAndTheModelIsMissing`, `aRejectedHashIsShownAndNothingIsSelected` | Swift |
| AC-21 | app/Tests/FreediveAppTests/OnboardingModelChangeTests.swift; app/Tests/FreediveAppTests/LiveRefusedTests.swift | `spokenRepliesStayOffForUpgradingUsersAndKeepAnExplicitChoice`, `liveVoiceIsOptInLikeSpokenReplies`; `onboardingSaysASpeechModelKeepsLiveOff` | Swift |
| AC-22 | app/Tests/FreediveAppTests/OnboardingAccessibilityTests.swift | `everyOnboardingScreenGivesVoiceOverLabelsAndHints`, `onboardingTextMeetsAAContrastInLightAndDark`, `heroTextAndControlsStandOut` | Swift |
| AC-23 | none found | - | manual |
| AC-24 | none found (exercised only by the app self-test, `FreediveApp/SelfTest.swift`, which is not in the suite) | - | manual |
| AC-25 | app/Tests/FreediveClientTests/CompanionClientTests.swift; app/Tests/FreediveCoreTests/CompanionTests.swift | `launchAtLoginIsOffUntilTurnedOn`, `launchAtLoginExplainsApprovalAndErrors`; `settingsRoundTrip` | Swift |
| AC-26 | none (TCC prompts cannot run in the suite) | - | manual |

## 12. Implementation status

- Status: In progress. Shipped in Freedive.app; AC-1 to AC-22 and AC-25 are mapped to automated tests and verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: MAC-07, MAC-08, MAC-09, MAC-10, MAC-11, MAC-12, MAC-13.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-23 | No test found for the practice animation (`GuidePhase`) or its VoiceOver announcements (inventory MAC-13: none found). | A Swift test driving `GuidePhase` through its steps and asserting announcements, or a manual VoiceOver check. |
| AC-24 | Practice dry run (`runDemo` / `runInstantDemo`) has no direct test; only the self-test exercises `runDemo`. | A Swift test of the practice page gating on `flow.maySend` and the result line; or `scripts/check_dmg.sh` self-test evidence. |
| AC-26 | Needs real macOS TCC prompts and a relaunch on a real Mac. | Manual run on a clean macOS 14+ account. |

Known gaps (not ACs): Input Monitoring is not listed on the permissions page although Drive requires it (`docs/features/macos-app-features.md`, inconsistency 7). The "App to share" picker has no test.
