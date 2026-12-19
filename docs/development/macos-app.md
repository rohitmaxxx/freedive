# macOS app: build, run, test, sign

Freedive is a rebrand of Freefall (MIT). The build and test flow below is the same as Freefall's, with the names changed. For the code structure see `docs/architecture/frontend-architecture.md`.

## Requirements

- macOS 14 or later (`app/Package.swift` `platforms: [.macOS(.v14)]`; `scripts/install.sh` refuses older systems).
- Swift 6. The Command Line Tools are enough (`xcode-select --install`), and Xcode is optional. `scripts/install.sh` fails if `swift --version` reports a version below 6.
- For the brain: Python 3.11 or later, or `uv`. On-device speech needs Python 3.12 or 3.13 (`scripts/install.sh`).

## Build and run

| Command (repo root) | What it does | Source |
|---|---|---|
| `make app` | `FREEDIVE_SIGNING=stable scripts/install.sh`. Creates or updates `.venv` (pinned deps, plus the `local-stt` extra on Python 3.12/3.13), writes `~/Library/Application Support/Freedive/brain.json` (`{"python": …, "root": …}`, paths only), then runs `app/scripts/bundle.sh` as a release build with stable signing. | `Makefile`, `scripts/install.sh` |
| `make app-debug` | The same, with `--debug`, which sets `FREEDIVE_CONFIG=debug` for a faster debug build. | `Makefile`, `scripts/install.sh` |
| `make app-adhoc` | The same as `make app`, with ad-hoc signing. Each rebuild drops macOS permissions. | `Makefile` |
| `make app-stable` | Alias of `make app`. | `Makefile` |
| `make brain-only` | `scripts/install.sh --brain`: the Python brain only, no Swift build. | `Makefile` |
| `make open` | `open app/build/Freedive.app`. | `Makefile` |
| `make forget-signing` | Deletes `~/Library/Keychains/freedive-signing.keychain-db` and `~/Library/Application Support/Freedive/signing-keychain.pass`. | `Makefile` |
| `make dmg` / `make dmg-check` | `scripts/build_dmg.sh` builds `dist/Freedive.dmg` with the brain bundled inside. `FREEDIVE_SIGN_ID` and the `FREEDIVE_NOTARY_*` variables control signing and notarization. | `scripts/build_dmg.sh` |
| `make doctor` | Python `freedive doctor`. It reads `readiness.json`, which the app writes. | `Makefile` |

`app/scripts/bundle.sh` (run from `app/`) does the following:

1. Runs `swift build -c $FREEDIVE_CONFIG` (default `release`) for `FreediveApp`, `FixtureApp` and `freedive-client`.
2. Assembles `app/build/Freedive.app`:
   - executable `Freedive`
   - `Resources/Freedive-Info.plist`
   - `AppIcon.icns`
   - `../src/freedive/model_picks.json`
   - `PkgInfo`
3. Assembles `app/build/FixtureApp.app`.
4. Copies `app/build/freedive-client`.
5. Signs everything with the hardened runtime (`--options runtime`) and the matching entitlements, then runs `codesign --verify --strict` and `plutil -lint`.

A bare build for development:

```sh
cd app
swift build                       # all targets, debug
.build/debug/FreediveApp          # runs, but outside a bundle (see TCC notes)
```

Running the bare binary has two effects:

- "Open at login" reports "Available once Freedive runs as an app from its bundle" (`FreediveClient/Companion.swift` `LaunchAtLogin.note`).
- macOS attributes permissions to the bare binary or to the terminal that launched it.

Use `make app` (or `app/scripts/bundle.sh`) and open `app/build/Freedive.app` for real runs.

## Test

```sh
make test-swift                   # = app/scripts/test.sh
app/scripts/test.sh --filter ParserTests
make test-macos                   # same script
make test-protocol                # includes app/scripts/test.sh --filter ProtocolSpecTests
make ci-swift                     # ci-swift-lint + swift build --package-path app + app/scripts/test.sh
```

### Why `app/scripts/test.sh` exists

The tests use swift-testing (`import Testing`; about 700 `@Test` functions).

- **With full Xcode**, plain `swift test` works.
- **With only the Command Line Tools**, SwiftPM cannot find `Testing.framework` for the test runner it synthesizes. Plain `swift test` builds but runs **zero tests**. Newer CLT (Swift 6.3) also keep `lib_TestingInterop.dylib` in a separate lib folder.

The script handles this case. When `/Library/Developer/CommandLineTools/Library/Developer/Frameworks/Testing.framework` exists and `xcrun --show-sdk-platform-path` fails (meaning there is no Xcode), it runs:

```
swift test -Xswiftc -F -Xswiftc $CLT_FW -Xlinker -rpath -Xlinker $CLT_FW -Xlinker -rpath -Xlinker $CLT_LIB "$@"
```

Otherwise it runs plain `swift test "$@"`.

The script also exports `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests` (unless already set). This way a test that forgets to isolate the Keychain never touches the real `ai.freedive.app` items.

`app/Package.swift` handles the same problem at build time:

- It runs `xcode-select -p`.
- If that path is the CLT and `Testing.framework` is present, it adds `-F <CLT frameworks>` and `-disable-cross-import-overlays` to the test targets' Swift flags, and an rpath to their linker flags.
- Under Xcode this is a no-op.

**`@ViewState`, not `@State`.** With the macOS 27 SDK and only the CLT, `@State` resolves to a macro whose plugin ships with Xcode only (#386). Views use `@ViewState`, a typealias in `FreediveApp/ViewState.swift` and `FreediveClient/UI/ViewState.swift`. `make ci-swift-lint` fails on any bare `@State`.

### Opt-in tests (skipped by default)

| Test | Enable with | Needs |
|---|---|---|
| `BrainProcessTests` (live part) | automatic | `.venv/bin/python` (run `make venv` or `make app`) |
| Keychain round-trip (in `BrainProcessTests.swift`) | `FREEDIVE_KEYCHAIN_TESTS=1` | none |
| `KeysEndToEndTests` | `FREEDIVE_E2E_KEYS=1` | `OPENROUTER_API_KEY` set, `.venv` |
| `GuideEndToEndTests` | `FREEDIVE_E2E_GUIDE=1` | `.venv`, `app/build/FixtureApp.app`, Accessibility granted to the test runner |
| `TransientTargetsEndToEndTests` | `FREEDIVE_E2E_TRANSIENT=1` | `app/build/FixtureApp.app`, Accessibility |
| `SecureFieldMaskLiveTests` | `FREEDIVE_LIVE_AX=1` | Accessibility |
| `SpokenReplyTests` | `FREEDIVE_REPLY_WAV=<path>` (optional) | none; the variable only writes the rendered audio to a WAV |

## Screenshots and visual checks

### `FreediveApp --shot NAME`

Renders one window with sample data, prints `window <id> x,y,w,h` and exits after 4 s (`FreediveApp/Shots.swift`). It uses the throwaway UserDefaults suite `ai.freedive.app.shots` and history off, so the user's settings are never written (`ShotsSettingsTests`).

```sh
app/.build/debug/FreediveApp --shot settings --theme dark --frame-file /tmp/win
screencapture -x -o -l "$(cat /tmp/win)" settings-dark.png
```

Names:

- `popover`
- `popover-demo`
- `onboarding`, `onboarding-agent`, `onboarding-model`
- `onboarding-share`
- `onboarding-permissions`
- `onboarding-voice`
- `onboarding-practice`, `onboarding-modes`, `onboarding-try`
- `settings`
- `history`
- `disclosure`

Any other name opens the popover content in a plain window.

### `app/scripts/ui-shots.sh [overlay|windows|all]`

Writes PNGs to `.scratch/ui/` (repo root). It expects debug builds in `app/.build/debug/`.

- **overlay:** runs `freedive-client overlay-demo` with its own backdrop (no input injected). It produces a buddy-state sheet in light and dark, plus listening, thinking, working, waiting (light and dark), paused, error and done. Captures are cropped with `screencapture -R`.
- **windows:** for each theme, runs `--shot` with: `popover popover-demo onboarding onboarding-model onboarding-share onboarding-permissions onboarding-voice onboarding-modes onboarding-try disclosure settings history`. Captures use `screencapture -l` with the window id.
- The terminal running it needs Screen Recording for `screencapture`. This is standard macOS behaviour, not stated in the script.

### Other render tools

- `FreediveApp --render-onboarding DIR`: every onboarding screen as PNG through `ImageRenderer`, in light and dark. No window server capture and no permissions needed (`FreediveApp/OnboardingRender.swift`).
- `app/scripts/draw-shots.sh`: builds `FixtureApp` and `freedive-client`, runs `FixtureApp --render` (light and dark), then `freedive-client draw-shots`. Output goes to `.scratch/draw-shots/`, offscreen only.
- `app/scripts/compare_ui.py MOCK_DIR SHOTS_DIR OUT_DIR`: pairs design-mock crops with `ui-shots.sh` output side by side. Needs Pillow.
- `swift app/scripts/make_icon.swift [out.icns]`: regenerates `app/Resources/AppIcon.icns`.

### Self-test

`Freedive.app/Contents/MacOS/Freedive --self-test DIR` runs onboarding up to a Demo dry run against the app's own brain on a free loopback port (`FreediveApp/SelfTest.swift`):

- Settings go to the suite `ai.freedive.app.selftest`.
- There are no Keychain reads, no screen capture, no input tap and no voice.
- It writes `DIR/result.json`, `DIR/brain.log` and three onboarding PNGs.
- Exit 0 means the disclosure gate held and the dry run finished. Timeout is 90 s.

## End-to-end scripts

All of them use the fake scripted provider: no model key and no network beyond loopback. They inject input only into FixtureApp, never into the user's apps.

| Script | What it proves | Needs | Logs |
|---|---|---|---|
| `app/scripts/e2e_background.sh` | Starts a real brain on port 8765 (`freedive.cli serve --provider fake:scripted --decider local`) and runs `freedive-client connect --mode background --target-app FixtureApp --capture app`. `frame_guard.py` checks that frames show only FixtureApp. Then `brain_ctl.py act` clicks, types "Jev", presses Search, and reads the result back over AX. The frontmost app must not change. | `PYTHON=` (brain deps), debug `freedive-client`, `app/build/FixtureApp.app` | `.scratch/e2e/` (`E2E_LOG`) |
| `app/scripts/e2e_guide.sh` | Guide mode on port 8799 (`E2E_PORT`). The brain answers "where do I search" with a point, the overlay lands on the search field, no acting line reaches the client, and FixtureApp is untouched. | `.venv` (or `PYTHON`), debug `freedive-client`, `app/build/FixtureApp.app` | `.scratch/e2e-guide/` |
| `app/scripts/e2e_update.sh` | Builds two ad-hoc stub apps (0.2.0 and 0.3.0) and serves a fake GitHub on loopback (`tests/fake_github.py`) with a signed manifest. Through `freedive-client update` it checks that tampered releases are refused, upgrades after two confirmations, and rolls back after two brain failures. It never touches `/Applications` or the real profile. | `.venv` (`make venv`) | `.scratch/e2e-update/` |

Helpers:

- `app/scripts/brain_ctl.py` talks to the brain's owner-only control socket at `~/.freedive/control-<port>.sock`. Commands: `act`, `tasks`, `run_task`.
- `app/scripts/frame_guard.py` checks the brain's latest frame.
- `app/scripts/bench_pointer.py` is a pointer latency and accuracy bench. Its docstring refers to `app/scripts/bench_pointer.sh`, which is not in the repo.

FixtureApp environment variables (`Sources/FixtureApp/main.swift`):

- `FIXTURE_SCENARIO=popover|menu`
- `FIXTURE_ACTIVATE=1`
- `FIXTURE_LOG=1`
- `--render PATH [--dark]`

## Signing

`app/scripts/bundle.sh` chooses the identity:

| Mode | How | Effect |
|---|---|---|
| ad-hoc (default for `bundle.sh`; `make app-adhoc`) | `codesign --sign -` | The signature changes on every build, so macOS drops Screen Recording, Accessibility, Input Monitoring and Microphone grants on each rebuild. |
| stable (`FREEDIVE_SIGNING=stable`; `make app`; the old name was `FREEDIVE_LOCAL_SIGN=1`) | Uses the local identity if `freedive-signing.keychain-db` already exists. Otherwise uses your single "Apple Development" identity if you have exactly one. Otherwise creates a self-signed identity with `app/scripts/local-identity.sh`. Uses `--timestamp=none`. | Grants survive rebuilds. Builds run on this Mac only. |
| Developer ID (`FREEDIVE_SIGN_ID="Developer ID Application: Name (TEAMID)"`) | Hardened runtime plus a secure timestamp, ready to notarize. Notarization is a separate manual step (`xcrun notarytool`) or part of `scripts/build_dmg.sh`. | Distributable. The updater then accepts only updates signed with the same team ID (`FreediveCore/UpdateInstall.swift`). |

`app/scripts/local-identity.sh` does the following:

1. Creates the RSA-2048 self-signed code-signing certificate "Freedive Local Signing" (10 years) with `openssl`.
2. Imports it into its own keychain, `~/Library/Keychains/freedive-signing.keychain-db`. It never goes into the login keychain.
3. Stores the random keychain password in `~/Library/Application Support/Freedive/signing-keychain.pass` (mode 600).
4. Sets the key partition list so `codesign` can use the key without prompts.
5. Prints the SHA-1.

During the build, `bundle.sh` temporarily adds that keychain to the user's search list and restores the list on exit. Remove the identity with `make forget-signing`.

## Permissions (TCC) gotchas

- **The grant belongs to the signature.** With ad-hoc signing every rebuild is a new app to TCC. The System Settings switch can still show "on" for the old build while the new one is denied (`app/scripts/local-identity.sh` header). Use `make app`, which signs with a stable identity.
- **Permissions on the terminal, not the app.** If you run `.build/debug/FreediveApp` or `freedive-client` from a terminal, macOS checks the terminal's grants. `InputReadiness` messages say "turn on Freedive (not your terminal)", and the app writes `readiness.json` so `make doctor` can report what `Freedive.app` itself lacks (`FreediveCore/InputReadiness.swift`). `freedive-client doctor` reports the grants of the binary you run (`Sources/freedive-client/Connect.swift` `Doctor`).
- **Listing requires asking.** macOS lists an app under a privacy pane only after the app has requested it. `PermissionsModel.open` triggers the request (`CGRequestScreenCaptureAccess`, the `AXIsProcessTrustedWithOptions` prompt, `AVCaptureDevice.requestAccess`) before it opens the pane (`FreediveApp/AppState.swift`).
- **Screen Recording may require a relaunch.** Onboarding saves its page (`onboardingStep`) and resumes there after relaunch. The preflight can say "no" while capture works; a received frame counts as evidence (`InputReadiness.framesSeen`).
- **Stale grant.** If the switch is on but the check fails, Settings > Privacy shows `InputReadiness.staleGrantNote`: toggle it off and on, or remove the entry with "-" and add this copy with "+".
- **Input Monitoring.** The listen-only takeover tap needs it. Drive refuses to start without it ("Drive requires Input Monitoring", `FreediveClient/ClientSession.swift`). Other modes log "input tap unavailable" and lose takeover detection. Onboarding does not ask for it.
- **macOS 27.3 and later.** The control permission is named "System & App Protection Override" in System Settings (`FreediveCore/ControlPermission.swift`).
- **Electron apps and browsers.** While capture runs, the app sets `AXManualAccessibility` on them and restores it on quit, or at the next launch after a crash, from `~/Library/Application Support/Freedive/manual-accessibility.json`.
- **Resetting grants.** No repo script does this. The standard macOS tool is `tccutil reset <Service> ai.freedive.app`, for example `ScreenCapture`, `Accessibility`, `Microphone` or `ListenEvent`.

## Where things go

| What | Where | Source |
|---|---|---|
| Brain stdout/stderr | `~/Library/Logs/Freedive/brain.log`, rotated to `brain.1.log` … `brain.3.log`, mode 0600 | `FreediveClient/BrainProcess.swift`, `FreediveCore/BrainLogs.swift` |
| App log lines | `NSLog("Freedive: …")` to the unified log (view in Console.app or with `log stream`) | `FreediveApp/AppState.swift` (`s.events.log`) |
| Readiness status | `~/Library/Application Support/Freedive/readiness.json` | `FreediveCore/InputReadiness.swift` |
| Brain location | `~/Library/Application Support/Freedive/brain.json` | `scripts/install.sh`, `BrainProcess.installURL` |
| History | `~/Library/Application Support/Freedive/history.json` | `FreediveApp/AppState.swift` (`HistoryStore`) |
| Memory | `~/.freedive/memory.json` (folder 0700, file 0600) | `FreediveCore/Memory.swift` |
| Updater profile | `~/Library/Application Support/Freedive/` (`update-state.json`, `Updates/`, `Freedive-previous.app`). Override with `FREEDIVE_UPDATE_PROFILE=/abs/path`. | `FreediveApp/UpdateController.swift`, `FreediveCore/UpdateInstall.swift` |
| Brain config the app reads | `~/.config/freedive/config.toml` (base URLs, decider) | `AppState.brainConfigText` |
| Build output | `app/build/` (bundle), `app/.build/` (SwiftPM) | `app/scripts/bundle.sh` |
| Scratch output | `.scratch/ui`, `.scratch/draw-shots`, `.scratch/e2e*` | scripts above |

## Useful environment variables (app side)

| Variable | Effect | Source |
|---|---|---|
| `FREEDIVE_SIGNING=stable|adhoc`, `FREEDIVE_SIGN_ID`, `FREEDIVE_CONFIG=debug|release` | Build and signing | `app/scripts/bundle.sh` |
| `FREEDIVE_KEYCHAIN_SERVICE` | Keychain service for keys (tests) | `FreediveClient/KeychainWrite.swift` |
| `FREEDIVE_UPDATE_PROFILE` | Updater folder (dev and tests) | `FreediveApp/UpdateController.swift` |
| `FREEDIVE_SOLID=1` | Solid surfaces instead of material | `FreediveClient/UI/Theme.swift` |
| `FREEDIVE_CODEX_BIN` | Explicit path to `codex` | `FreediveApp/ChatGPTPlanOption.swift` |
| `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1` | Let the onboarding key check use an http base URL | `FreediveApp/OnboardingAgentStep.swift` |
| `FREEDIVE_OWNER_TOKEN`, `FREEDIVE_APP_KEYS`, `FREEDIVE_EXIT_WITH_APP` | Set by the app for the brain it starts. Do not set these yourself. | `FreediveCore/BrainLaunch.swift` |

## Unverified / open questions

- `make venv`, `make ci`, `scripts/build_dmg.sh` and `scripts/check_dmg.sh` were read only as far as the parts that touch `app/`.
- I did not confirm whether `ui-shots.sh` needs Screen Recording for the terminal. `screencapture` normally requires it.
- The exact `log stream` predicate for app logs was not checked against a running build. The executable name is `Freedive` (`CFBundleExecutable`).
- I did not confirm that `tccutil` service names reset this app's grants as expected. They are standard macOS names; no repo script uses them.
