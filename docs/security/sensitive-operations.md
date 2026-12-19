# Sensitive operations

Code paths that need extra care when changed. For each: what it does, where it lives, which rules apply, and which tests guard it. A change here should add or update a test in the listed files, and gate changes must keep the Python gate and its Rust port in parity.

General rules for changes:
- The Python gate (`src/freedive/safety/gate.py`) is the reference and the enforcer. After changing it, regenerate the parity fixture (`make parity-fixtures`) so `clients/brain/gate/tests/parity.rs` keeps matching (`clients/brain/gate/src/lib.rs`).
- Never make the gate more permissive silently: `tests/test_gate_never_laxer.py` exists for that.
- Fail closed: unknown focus, unusable scores, unreadable password-field state, engine errors and missing answers must ask or refuse, never allow.

---

## 1. Input injection (mouse, keyboard, element actions)

| | |
|---|---|
| What | Posting clicks, drags, scrolls, key presses, holds and typed text; element actions (`press #N`, `type #N`, `focus #N`) |
| Modules | Brain: `src/freedive/server/dispatch.py` (`WireSink`, `SessionBrain._dispatch`, `refuses_long_type`), `src/freedive/server/session.py` (mode checks), `src/freedive/commands.py` (grammar, `MUTATING`, `MAX_TYPE_CHARS`). CLI backend: `src/freedive/act/{executor,quartz,windows,ax,keys,mapping}.py`. macOS: `app/Sources/FreediveClient/{EventPoster,Executor,InjectedInput,AX}.swift`, `app/Sources/FreediveCore/{Commands,EventPlan,Mapping}.swift`. Windows: `clients/windows/src/win/input.rs`, `clients/windows/src/background.rs`. Linux: `clients/linux/src/input.rs`, `clients/linux/src/atspi.rs`. Shared: `clients/core/src/{session,safety,runner}.rs` |
| Rules | Only after a non-`deny` gate verdict; mode must allow it (`validate_mode`, `check_mode`); Guide refuses every acting line in the client (`Command.isGuideSafe`); scripted planners limited by `scripted_ok`; posted events carry the agent tag so takeover ignores them; Drive types only into the target app in Private mode |
| Tests | `tests/test_act.py`, `tests/test_windows_input.py`, `tests/test_windows_drive_type_pacing.py`, `tests/test_private_drive_shortcuts.py`, `tests/test_session_chords.py`, `tests/test_guide.py`, `tests/test_live_act_limit.py`, `app/Tests/FreediveClientTests/GuideTests.swift`, `app/Tests/FreediveClientTests/GuideEndToEndTests.swift`, `app/Tests/FreediveCoreTests/GuideParserTests.swift`, `app/Tests/FreediveClientTests/KeysEndToEndTests.swift`, `clients/core/tests/session_fake.rs`, `clients/windows/tests/e2e_windows.rs`, `clients/linux/tests/xvfb_e2e.rs` |

## 2. Shell / terminal commands typed by the agent

The agent has no shell API; the risk is text typed into a terminal (or anything that runs it, such as Win+R).

| | |
|---|---|
| Modules | `src/freedive/safety/gate.py`: `DENY_TEXT`, `_REMOTE_SCRIPT`, `normalize_for_deny`, `ansi_c_strings`, `_bash_reading`, `join_continuations`; Windows: `WINDOWS_DENY_TEXT`, `WINDOWS_DENY_COMMAND`, `WINDOWS_DENY_LAUNCH`, `windows_deny`, `normalize_windows_for_deny`, `windows_deny_texts`, `_windows_caret_reading`, `WINDOWS_ASK_TEXT` (Defender); agent self-launch: `_FREEDIVE_AGENT`, `_CHECKS_OFF`, `starts_freedive_agent`; typed-line tracking: `TypedLine`, `line_check`, `track_line`. Rust port: `clients/brain/gate/src/{deny,agent,pypatterns}.rs` |
| Verdicts | `deny "dangerous shell text"`; `deny "starts another Freedive agent with its checks off"`; `confirm "starts another Freedive agent"`; `confirm "changes Microsoft Defender's protection"`; `confirm "types text spelled in escape codes"`; `confirm "multiline text presses Return"`; `confirm "the typed line is over 4000 characters, too long to check"`; suffix `" (the whole typed line)"` when caught on Return |
| Care points | Patterns use possessive quantifiers to bound backtracking; keep timings (comments cite ~10–12 ms worst case at the 2,000-char cap). Invisible marks, carets, `%VAR%` splitting, string concatenation (`&('i'+'ex')`), encoded PowerShell, dash look-alikes and line-break characters (`LINE_BREAKS`) are all part of the threat. Prose must not be denied (`prose_start`). The Rust engine denies on backtrack-limit errors. |
| Tests | `tests/test_gate_bypasses.py`, `tests/test_gate_round3.py`, `tests/test_gate_round4.py`, `tests/test_gate_round5.py`, `tests/test_gate_typed_line.py`, `tests/test_gate_self_launch.py`, `tests/test_gate_backtracking.py`, `tests/test_gate_never_laxer.py`, `tests/test_windows_policy.py`, `tests/test_gate_parity_fixture.py`, `clients/brain/gate/tests/parity.rs`, `clients/brain/gate/tests/backtracking.rs` (fixtures in `clients/brain/gate/tests/fixtures/`) |

## 3. File deletes, quitting and closing

| | |
|---|---|
| Modules | `src/freedive/safety/gate.py`: `CONFIRM_COMBOS` (Cmd+Delete, Cmd+Shift+Delete, Cmd+Option+Delete), `WINDOWS_CONFIRM_COMBOS` (Shift+ForwardDelete), `CLOSE_COMBOS` (Cmd+Q, Cmd+W), `WINDOWS_CLOSE_COMBOS` (Alt+F4, Ctrl+F4, Ctrl+W, Ctrl+Q), `WINDOWS_SYSTEM_COMBOS` (Win+R, Win+L), `_combo`, `closes`, `keys_down`, `held_keys`; `WireGate.reported_held` in `src/freedive/server/dispatch.py`; shell deletes in §2; named targets via `floor` |
| Verdicts | `confirm "deletes: …"`, `confirm "quits or closes: …"` (asks even with confirmations off), `confirm "opens Run or locks the PC: …"`, floor `confirm "target is button \"Delete selected\""` |
| Care points | Held keys combine with later presses and typed characters (`hold cmd` + `type "q"`). A client report the gate cannot read counts as every modifier held. |
| Tests | `tests/test_gate_quit_close.py`, `tests/test_gate_focus_holds.py`, `tests/test_session_chords.py`, `tests/test_gate_floor.py`, `tests/test_gate_rust_dialog.py` |

## 4. Sending messages, purchases, payments, entering credentials

| | |
|---|---|
| Modules | `src/freedive/safety/gate.py`: `SEND_COMBOS` (Cmd+Return, Cmd+Shift+D), `WINDOWS_SEND_COMBOS` (Ctrl+Return, Alt+S), `FOCUS_KEYS`, `presses_return`, `return_may_send`, `CHAT_LIKE`, `EDITOR_APPS`, `floor`, `risk`, `fast_allow`, `SENSITIVE_FIELD`, `fast_name_ok`; risky words and `BACKS_OUT` in `src/freedive/decide/local.py`; risk question in `src/freedive/decide/base.py` |
| Verdicts | `confirm "sends: …"`, `confirm "risk X >= 0.6"`, `confirm "no usable risk score: …"`, `confirm "the focused element is unknown"`, `confirm "the focused element is …, where Return may send"`, `confirm "target is …"`; fast path never applies to secure, credential-like, payment-like or dialog fields |
| Care points | Return in a chat composer sends; only single-line search/address fields and plain Return in a known editor app skip the Return floor. The decider timeout falls back to the offline keyword check, which uses the task text when the target is unknown. |
| Tests | `tests/test_gate_floor.py`, `tests/test_gate_fast_path.py`, `tests/test_gate_preview.py`, `tests/test_safety_decider_fallback.py`, `tests/test_stop_before_send.py`, `tests/test_safety_tasks_capture.py` |

## 5. Confirmations and turning them off

| | |
|---|---|
| Modules | `src/freedive/safety/gate.py` (`ordered_verdict`, `finalize`, `terminal_confirm`), `src/freedive/safety/terminal.py` (`discard_typeahead`, `ask_line`), `src/freedive/server/dispatch.py` (`WireGate.ask`, 60 s), `src/freedive/server/session.py` (owner-only `confirmations: false`), `app/Sources/FreediveApp/SettingsView.swift` ("Ask before sending, deleting, paying or entering a password", countdown), `clients/core/src/safety.rs` (`ConfirmPolicy::Deny`), `app/Sources/freedive-client/Connect.swift` (`--confirm yes`, `--confirmations off`), `src/freedive/cli.py` (`--no-confirm`, `--yes-live`, `allow_abbrev=False`) |
| Care points | No answer, timeout, exception or failed typeahead flush = no. Non-owner clients may only make settings stricter. |
| Tests | `tests/test_confirm_typeahead.py`, `tests/test_owner_token.py`, `tests/test_cli_exact_flags.py`, `tests/test_cli_stops_on_refusal.py` |

## 6. User takeover and kill switch

| | |
|---|---|
| Modules | `src/freedive/safety/killswitch.py`, `src/freedive/act/interrupt.py`, `src/freedive/act/interrupt_win.py`, `src/freedive/cli.py` (refuses `--live` when the tap fails), `app/Sources/FreediveCore/Safety.swift` (`KillSwitch`, `InputArbiter`, `PointerTolerance`), `app/Sources/FreediveClient/InputTap.swift`, `clients/core/src/safety.rs`, `clients/windows/src/hooks.rs`, `clients/windows/src/win/monitor.rs`, `clients/linux/src/monitor.rs`; brain side `computer.input.nack` handling in `src/freedive/server/session.py` |
| Rules | Esc twice within 1 s → stop everything and release held keys; other user input while busy → interrupt; taps and hooks are listen-only and never swallow events; agent events are tagged and ignored |
| Tests | `tests/test_act.py`, `tests/test_windows_hook.py`, `tests/test_stop_before_send.py`, `app/Tests/FreediveCoreTests/SafetyTests.swift`, `app/Tests/FreediveClientTests/PlanningTakeoverTests.swift`, `clients/core/tests/session_fake.rs` |

## 7. Acting lock

| | |
|---|---|
| Modules | `src/freedive/safety/acting.py` (`~/.freedive/acting.lock`, `flock` / `msvcrt.locking`, fixed path not affected by `--data-dir`) |
| Tests | `tests/test_acting_lock.py` |

## 8. Mode changes and Drive consent

| | |
|---|---|
| Modules | `src/freedive/server/session.py` (`MODES`, `validate_mode`, `drive_consent`, `scripted_ok`, `client.state` consent withdrawal, MCP `set_mode`), `src/freedive/mcp/__init__.py`, `app/Sources/FreediveApp/{SettingsView,Components}.swift`, `clients/core/src/safety.rs` (`check_mode`), `src/freedive/config.py` (`drive_allowed`) |
| Tests | `tests/test_owner_token.py`, `tests/test_guide.py`, `tests/test_firstrun.py`, `tests/test_background_recovery.py`, `tests/test_fake_script_file.py` |

## 9. API key storage and hand-off

| | |
|---|---|
| Modules | `app/Sources/FreediveClient/KeychainWrite.swift`, `app/Sources/FreediveClient/KeychainDraft.swift`, `app/Sources/FreediveCore/BrainLaunch.swift` (`brainKeyAccounts`, `childEnvironment`, `isInheritedAPIKeyEnv`), `app/Sources/FreediveCore/KeyCheck.swift`, `src/freedive/config.py` (`DEFAULT_KEY_ENVS`, `api_key`, `check_base_url`, `CWD_CONFIG_UNTRUSTED`), `src/freedive/redact.py`, `app/Sources/FreediveCore/DiagnosticReport.swift` |
| Care points | Never put a key in arguments, files, logs, the WebSocket or the UI. Any new key env var must be added to `DEFAULT_KEY_ENVS` (or match a redacted suffix) so `redact` scrubs it. |
| Tests | `tests/test_redact.py`, `tests/test_config_errors.py`, `tests/test_providers.py`, `tests/test_local_planner_keeps_jobs_local_1220.py`, `app/Tests/FreediveClientTests/KeychainDraftTests.swift`, `app/Tests/FreediveCoreTests/BrainLaunchTests.swift`, `app/Tests/FreediveAppTests/DiagnosticReportAppTests.swift` |

## 10. Brain launch and connection

| | |
|---|---|
| Modules | `app/Sources/FreediveClient/BrainProcess.swift`, `app/Sources/FreediveCore/BrainLaunch.swift` (`command`, `bundledFlags = ["-I", "-B", "-u"]`, `localEndpoint`, `sessionURL`, `newOwnerToken`, `ownerProof`), `app/Sources/FreediveApp/AppState.swift` (foreign listener refusal), `app/Sources/FreediveClient/BrainConnection.swift`, `clients/windows/src/brain.rs`, `clients/linux/packaging/AppRun`, `src/freedive/server/__init__.py`, `src/freedive/cli.py` (`cmd_serve`) |
| Care points | Auto-start only on loopback; token per launch, env only; `-I` isolated Python; `FREEDIVE_EXIT_WITH_APP=1`; the brain must pop the token before starting any child; `~/Library/Application Support/Freedive/brain.json` decides which Python runs for source installs |
| Tests | `tests/test_owner_token.py`, `tests/test_server.py`, `tests/test_windows_control.py`, `app/Tests/FreediveClientTests/BrainProcessTests.swift`, `app/Tests/FreediveClientTests/BrainProofTests.swift`, `app/Tests/FreediveAppTests/ForeignBrainTests.swift`, `app/Tests/FreediveCoreTests/BrainURLTests.swift`, `app/Tests/FreediveCoreTests/BrainLogsTests.swift`, `clients/windows/tests/brain_connection_hint.rs`, `clients/core/tests/brain_e2e.rs`, `clients/linux/tests/bare_launch.rs` |

## 11. Provider selection and egress

| | |
|---|---|
| Modules | `src/freedive/safety/egress.py` (`check`, `is_local`, `keep_local`, `keep_unnamed_local`), `src/freedive/server/session.py` (`live_start`, `call` `run_task`), `src/freedive/config.py`, `app/Sources/FreediveCore/Disclosure.swift`, `clients/core/src/{consent,disclosure}.rs` |
| Tests | `tests/test_egress_allowlist.py`, `tests/test_local_planner_keeps_jobs_local_1220.py`, `tests/test_voice_local.py`, `app/Tests/FreediveCoreTests/DisclosureTests.swift`, `app/Tests/FreediveAppTests/BrainReportedRecipientsTests.swift` |

## 12. Screen capture and password masking

| | |
|---|---|
| Modules | `app/Sources/FreediveClient/{SecureFieldMask,Capture,FrameGate,OwnWindows}.swift`, `clients/core/src/privacy.rs`, `clients/windows/src/win/capture.rs`, `clients/linux/src/{portal,x11,pw}.rs`; heuristic check for tests `src/freedive/privacy.py` |
| Care points | The focused password field must fail closed (hold the frame). Restore `AXManualAccessibility` on exit and after a crash (`SecureFieldMask.restoreAfterCrash`). |
| Tests | `app/Tests/FreediveClientTests/SecureFieldMaskTests.swift`, `app/Tests/FreediveClientTests/SecureFieldMaskLiveTests.swift`, `app/Tests/FreediveClientTests/SecureFieldWebFocusTests.swift`, `tests/test_privacy.py`, `tests/test_frames_held.py` |

## 13. Opening apps, folders and links

| | |
|---|---|
| Modules | `src/freedive/open_links.py` (http/https/mailto only; other schemes `open_scheme_refused`), `app/Sources/FreediveCore/OpenTarget.swift` (existing plain folders or `<name>.app` only; never a file, package or program) |
| Tests | `tests/test_open_links.py`, `tests/test_open_links_release_checks.py` |

## 14. Codex / agent CLIs

| | |
|---|---|
| Modules | `src/freedive/providers/chatgpt.py` (`trusted_executable`, locked-down app-server, single `freedive_commands` tool), `src/freedive/accounts.py` |
| Care points | Never read Codex credential files; keep the trimmed environment; keep MCP servers and tools disabled and verified |
| Tests | `tests/test_chatgpt_provider.py`, `tests/test_accounts.py`, `tests/test_accounts_timeout.py` (stub: `tests/codex_stub.py`) |

## 15. Update check, download and install

| | |
|---|---|
| Modules | `src/freedive/update.py` (`Feed.check_url`, `_open`, `fetch`, `load_keys`, `verify_signature`, `parse_manifest`, `pick_release`, `download`), `src/freedive/update_keys.json`, `app/Sources/FreediveCore/UpdateCheck.swift`, `app/Sources/FreediveCore/UpdateInstall.swift` (`developerIDRequirement`, staging, swap, rollback), `app/Sources/FreediveApp/UpdateController.swift`, `app/Sources/freedive-client/Update.swift` |
| Care points | Verify the signature before parsing anything in the manifest; no downgrades; GitHub hosts over HTTPS only (test feed loopback only); same-team Developer ID requirement; keep `FEED_REPO` pointing at the Freedive repo |
| Tests | `tests/test_update.py` (with `tests/fake_github.py`), `app/Tests/FreediveCoreTests/UpdateCheckTests.swift`, `app/Tests/FreediveCoreTests/UpdateInstallTests.swift`, `app/Tests/FreediveAppTests/UpdateSettingsTests.swift`, `app/scripts/e2e_update.sh` |

## 16. Installers and release

| | |
|---|---|
| Modules | `docs/install.sh` (HTTPS-only `curl --proto '=https,file' --proto-redir '=https'`, SHA256SUMS check before mount, never sudo, quarantine cleared on the verified app only), `scripts/install.sh` (source install, pinned deps, records `brain.json`), `.github/workflows/release.yml`, `scripts/ci/release_files.py`, `scripts/build_dmg.sh`, `scripts/check_dmg.sh`, `scripts/dmg_brain.py`, `clients/windows/packaging/build-msi.ps1`, `clients/linux/packaging/build-appimage.sh` |
| Tests | `tests/test_install_script.py`, `tests/test_release_files.py`, `tests/test_windows_msi_installer.py`, `tests/test_windows_msi_python.py`, `tests/test_ci_gate.py`; CI jobs `install`, `msi`, `linux-e2e` in `.github/workflows/ci.yml` |

## 17. Entitlements and permissions

| | |
|---|---|
| Modules | `app/Resources/Freedive.entitlements` (no sandbox; `device.audio-input`, `automation.apple-events`), `app/Resources/Brain.entitlements` (none; ad-hoc adds `disable-library-validation` via `scripts/dmg_brain.py`), `app/Resources/Freedive-Info.plist` (usage strings, `ai.freedive.app`), `app/scripts/bundle.sh` (signing identity) |
| Care points | Adding an entitlement widens what a compromised brain or app can do; the brain must stay without entitlements. Changing the bundle ID or signing identity resets users' TCC grants and Keychain item ownership. |
| Tests | Not covered by a dedicated test in the tree; `scripts/check_dmg.sh` runs in the release `dmg` job (content of its checks not verified here). |

## Unverified / open questions

- Exact coverage of `scripts/check_dmg.sh` (signature, entitlements, notarization) was not read.
- Tests named above were matched by file name and symbol grep; individual test cases were not run (no builds or tests were executed against the source tree).
