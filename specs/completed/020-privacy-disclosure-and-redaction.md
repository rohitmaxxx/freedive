# 020: Privacy disclosure, redaction and local-only logs

| Field | Value |
|---|---|
| Status | Completed |
| Platforms | All (brain); macOS app disclosure; Windows and Linux client consent |
| Inventory IDs | PRI-01, PRI-03, PRI-04, PRI-05, PRI-06, PRI-07, PRI-08, CLI-16 |
| Related specs | 012-brain-server-protocol-and-owner-token, 003-screen-capture-and-frame-gating, 015-macos-onboarding, 016-macos-settings-and-popover, 019-diagnostics-doctor-readiness-self-test (PRI-02), 021-windows-client, 022-linux-client |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

Freedive sends screen frames, accessibility text and voice to the model providers the user picked, and nothing else leaves the computer. Before the first frame, every client names each company that will receive data and asks for consent; the brain reports its hosted recipients in `session.created` so the client can ask again when a new company appears. Logs are local only, owner-only, and scrubbed of credentials. Per-app notes reach the model only while that app is in use. Element tables come only from clients bound to one app and never include password fields.

## 2. Business requirements

- BR-1: Users know, before anything is sent, which companies receive their screen and voice.
- BR-2: No telemetry: Freedive itself collects nothing.
- BR-3: Credentials never appear in logs, errors or reports users paste into public issues.
- BR-4: Users can give the model standing instructions for one app without leaking them to other apps.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | No telemetry. Timing logs are local JSONL under `runs_dir` (default `runs`): folder 0700, files 0600; frames are not stored; prompts, typed text and model output are. `serve` writes them only with `--runs-dir` (`log_sessions`). | `src/freedive/telemetry.py` | PRI-01 |
| FR-2 | `redact(text)` replaces every configured key value (all `DEFAULT_KEY_ENVS` names, names added with `remember_env`, env vars ending `_API_KEY`, `_KEY`, `_TOKEN`, `_SECRET` of length 8+), proxy passwords (raw and percent-decoded), URL `user:pass@`, `Authorization` values of any scheme, `key=`/`token=`/`sig=` query values, `x-api-key`/`api_key` fields, and shapes `sk-…`, `xox?-…`, `vck_…`, `AIza…` and JWTs with `[redacted]`; scans at most 64 KiB. `error_text` also cuts URLs to scheme and host, one line, 300 chars. | `src/freedive/redact.py` | PRI-03 |
| FR-3 | The brain reports hosted recipients in `session.created` (`provider`, `decider`, `stt`, `voice_local`). The Mac app compares them with accepted consent and, for a company not accepted, closes the session and shows the disclosure. Windows/Linux clients ask before the first frame, once per recipient set, saved in `~/.freedive/client-consent.json`; `--yes` accepts; no answer sends nothing. | `src/freedive/server/session.py`, `app/Sources/FreediveApp/AppState.swift` (`wire`), `clients/core/src/consent.rs`, `clients/core/src/disclosure.rs` | PRI-04 |
| FR-4 | Per-app notes: up to 10 apps, 5 notes each, 200 chars per note, stored in `<data_dir>/app-notes.json` (owner-only). Sent to the planner only while that app is the target or frontmost, never to a similarly named app, never written to the run log, always after the safety rules. `app_notes = false` (config) or `app_notes: false` in `session.create` turns them off; a working-folder config cannot turn them back on. | `src/freedive/app_notes.py` | PRI-05 |
| FR-5 | `freedive notes [--json] [list|add APP TEXT|remove APP|clear]`; `--json` prints one ASCII object `{ok, error, app, apps, enabled}` (exit 0 if ok, 1 otherwise, 2 on a config error, still JSON); `add` warns when macOS shows the app under another (localized) name; `remove` of an unknown app exits 1. | `src/freedive/cli.py` (`cmd_notes`, `_notes_json`) | CLI-16 |
| FR-6 | Data folder `~/.freedive` (`data_dir`, `FREEDIVE_DATA_DIR`) and storage paths are owner-only; blank storage paths are refused with the setting named. | `src/freedive/config.py` (`data_dir`), `src/freedive/datadir.py` | PRI-06 |
| FR-7 | `ax.elements` tables are accepted only from a client bound to one target app; password (secure) fields are never listed; denied element text never reaches the client. | `src/freedive/elements.py`, `app/Sources/FreediveClient/AX.swift` | PRI-07 |
| FR-8 | Mac data-flow disclosure: `Disclosure.firstRun(...)` names every company that gets data (planner, decider, STT, Live model while Live is on, memory when on), says when voice stays on this Mac, and the menu bar title/tooltip shows what is sent and to whom (for example "Screen → OpenAI"), or "Not sending anything" when disconnected. Consent is stored per recipient set (`disclosureRecipients`); switching to an accepted company does not ask again. | `app/Sources/FreediveCore/Disclosure.swift` | PRI-08 |

## 4. Non-functional requirements

- `redact` stays fast on long text without spaces and scans only the first 64 KiB.
- Notes file writes are safe under parallel writers (file lock on Windows, plain errors when the lock is held too long).
- Tests are offline; no network.

## 5. User journeys

1. First run on a Mac: the share page lists OpenAI (planner and decider) and says voice stays on this Mac; the user clicks **I understand**; the menu bar shows "Screen → OpenAI".
2. The user switches to DeepSeek: the disclosure returns with a new-company line before anything is sent.
3. Windows client first run: the terminal prints the recipients and asks; Enter accepts; a later brain that adds a company asks again.
4. The user adds a note "Always reply in Spanish" for Mail; it reaches the model only while Mail is in front.

## 6. UI requirements

- Mac disclosure text: `Disclosure.firstRun` word for word; standalone window "What Freedive sends", heading "Before Freedive starts", **I understand**, **Use Private mode instead** / **Share the whole screen** (layout in spec 015/016).
- Menu bar title `state.menuBarTitle` ("Screen → <Company>"), tooltip `sendingText` plus "Hold ⌃Space to talk", or "Not sending anything".
- Settings > Privacy notes UI (spec 016) drives `freedive notes --json`.

## 7. API requirements

- Wire: `session.created` recipient fields; `session.create.app_notes`; `ax.elements` (requires `target_app`).
- CLI: `freedive notes ...` (FR-5).
- Config/env: `app_notes`, `runs_dir`, `log_sessions`, `data_dir` (`FREEDIVE_APP_NOTES`, `FREEDIVE_RUNS_DIR`, `FREEDIVE_DATA_DIR`).

## 8. Data requirements

| Data | Location | Protection |
|---|---|---|
| Run logs | `runs/*.jsonl` | 0700 folder / 0600 files; no frames |
| App notes | `~/.freedive/app-notes.json` | Owner-only; broken file means no notes and is never overwritten; newer formats are not overwritten |
| Client consent | `~/.freedive/client-consent.json` | Per recipient set; corrupt file asks again |
| Mac consent | UserDefaults `disclosureRecipients` (migrates `disclosureAccepted`) | |

## 9. Security requirements

- SEC-1: Key values never reach logs or errors; any new key env var must be in `DEFAULT_KEY_ENVS` or match a redacted suffix.
- SEC-2: No frame is sent before consent on any client.
- SEC-3: Notes cannot pass for prompt structure and never change safety rules.
- SEC-4: Secure fields are never listed in element tables.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Run logs are owner-only; replay works from the local JSONL. | FR-1 |
| AC-2 | `redact` scrubs configured values, known shapes, JWTs, URL credentials, proxy passwords and every `Authorization` scheme, and scans only the first 64 KiB. | FR-2 |
| AC-3 | Provider errors scrub their own message and keep error codes; `OLLAMA_API_KEY` is scrubbed. | FR-2 |
| AC-4 | `session.created` reports the speech-to-text recipient; an app brain without an OpenAI key reports no OpenAI job. | FR-3 |
| AC-5 | The Mac app closes the session and asks when the brain reports a company not accepted, and connects without asking for the default setup or a local-only brain. | FR-3 |
| AC-6 | Rust clients accept once per recipient set, ask again for a new company, send nothing on no answer, keep `--yes`, and replace a corrupt consent file. | FR-3 |
| AC-7 | Rust disclosure names companies from the brain's specs, names an older brain as unknown, and leaves local jobs unnamed. | FR-3 |
| AC-8 | Notes are saved per app and never reach a similarly named app; caps apply; the file is owner-only. | FR-4 |
| AC-9 | The model sees an app's notes only while it is in front, never in the run log; config or the client can turn them off; a working-folder config cannot turn them back on. | FR-4 |
| AC-10 | The `notes` CLI adds, lists, removes and clears; `--json` is ASCII and plain on a broken config; it hints when macOS shows the app under another name. | FR-5 |
| AC-11 | Blank storage paths are refused with the setting named; the data folder is created private. | FR-6 |
| AC-12 | Element tables are accepted only from a target-app client; denied element text never reaches the client; secure fields are never listed. | FR-7 |
| AC-13 | The first-run disclosure names the provider, the Live model only while Live is on, memory only when on; voice that stays on the Mac is not listed as sent; the indicator says what and to whom. | FR-8 |
| AC-14 | Switching to a new company asks again; switching back to an accepted company does not; old consent flags migrate. | FR-8 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_safety_tasks_capture.py; tests/test_replay.py | `test_run_logs_are_owner_only`; `test_replay_selects_latest_app_session_by_modification_time` | Python |
| AC-2 | tests/test_redact.py | `test_configured_value_without_a_known_shape_is_scrubbed`, `test_redact_shapes_and_custom_key_env`, `test_jwt_is_scrubbed`, `test_url_credentials_are_scrubbed_whatever_the_password_holds`, `test_proxy_passwords_in_use_are_scrubbed_anywhere`, `test_unknown_authorization_scheme_never_leaves_its_token`, `test_redact_scans_only_the_first_64_kb` | Python |
| AC-3 | tests/test_redact.py | `test_provider_error_scrubs_its_own_message`, `test_error_codes_survive`, `test_ollama_api_key_is_scrubbed_from_provider_errors` | Python |
| AC-4 | tests/test_hosted_services_disclosed_1250.py | `test_session_created_reports_speech_to_text`, `test_the_apps_brain_without_an_openai_key_reports_no_openai_job` | Python |
| AC-5 | app/Tests/FreediveAppTests/BrainReportedRecipientsTests.swift | `aBrainUsingOpenAIClosesAndAsks`, `aBrainThatStaysHereConnects`, `theDefaultSetupConnectsWithoutAskingAgain` | Swift |
| AC-6 | clients/core/src/consent.rs (unit) | `enter_accepts_once_per_recipient_set_and_a_new_company_asks_again`, `no_answer_or_a_no_sends_nothing_and_remembers_nothing`, `yes_on_the_command_line_accepts_without_asking_and_is_kept`, `a_corrupt_consent_file_asks_again_and_is_replaced` | Rust |
| AC-7 | clients/core/src/disclosure.rs (unit) | `specs_name_their_company_like_the_app`, `an_older_brain_that_does_not_say_is_named_as_unknown`, `offline_jobs_and_local_voice_are_not_named` | Rust |
| AC-8 | tests/test_app_notes.py | `test_notes_are_saved_per_app_and_found_by_name`, `test_notes_never_reach_a_different_app_with_a_similar_name`, `test_caps_on_apps_lines_and_length`, `test_the_notes_file_is_owner_only` | Python |
| AC-9 | tests/test_app_notes.py | `test_the_model_sees_an_apps_notes_only_while_that_app_is_in_front`, `test_notes_reach_the_model_but_never_the_run_log`, `test_notes_off_in_the_config_sends_none`, `test_a_client_can_turn_notes_off_for_its_session`, `test_a_working_folder_config_cannot_turn_notes_back_on` | Python |
| AC-10 | tests/test_app_notes.py | `test_cli_adds_lists_removes_and_clears_notes`, `test_cli_json_is_ascii_and_works_under_a_latin1_locale`, `test_cli_json_says_plainly_when_the_config_is_broken`, `test_cli_hints_when_macos_shows_the_app_under_another_name` | Python |
| AC-11 | tests/test_storage_paths.py; tests/test_data_dir.py | `test_blank_storage_directory_names_the_setting`; `test_task_store_creates_a_private_data_dir` | Python |
| AC-12 | tests/test_elements.py; app/Tests/FreediveClientTests/AXSearchTests.swift | `test_tables_only_from_a_target_app_client`, `test_denied_element_text_never_reaches_the_client`; `secureFieldsAreNeverListed` | Python, Swift |
| AC-13 | app/Tests/FreediveCoreTests/DisclosureTests.swift | `firstRunTextNamesTheProvider`, `firstRunNamesTheLiveModelOnlyWhileLiveIsOn`, `firstRunMentionsMemoryOnlyWhenOn`, `voiceThatStaysOnTheMacIsNotListedAsSent`, `indicatorSaysWhatAndToWhom` | Swift |
| AC-14 | app/Tests/FreediveCoreTests/DisclosureTests.swift | `switchingToDeepSeekAsksAgainAndNamesIt`, `switchingBackToAnAcceptedCompanyDoesNotAsk`, `consentLoadsTheSetOrMigratesTheOldFlag` | Swift |

## 12. Implementation status

- Status: Completed. Shipped. Every AC above is mapped to an automated test; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: PRI-01, PRI-03, PRI-04, PRI-05, PRI-06, PRI-07, PRI-08, CLI-16.
- Date: 2026-12-19.
- Known gaps (not ACs):
  - Whether `brain.log` can hold request text unredacted was not traced (docs/security/secrets-management.md, open questions). The diagnostic report blanks quoted text when copying (spec 016).
  - Password-field masking in frames (MAC-28) and Chromium best-effort masking are tracked in spec 003.
  - The remote-brain consent branch in the Rust clients cannot run (spec 030).
