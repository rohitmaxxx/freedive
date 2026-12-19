# 018: Updates (check, download, verify, install, rollback)

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (check and download in the brain); install and rollback on macOS |
| Inventory IDs | UPD-01, UPD-02, UPD-03, UPD-04, CLI-15 |
| Related specs | 023-installers-and-packaging, 026-update-manifest-signing-tooling, 027-freedive-ed25519-update-key, 016-macos-settings-and-popover |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

Freedive updates itself only when the user asks ("Check for Updates…") or opted into a daily check. The brain module `src/freedive/update.py` checks the GitHub releases of `rohitmaxxx/freedive`, then downloads and verifies an installer against an Ed25519-signed manifest `freedive-update.json`. The Mac app runs it through `freedive update ... --json`, installs the verified DMG with code-signature checks, keeps the previous version and offers rollback when the new brain fails twice. The headless `freedive-client update` drives the same path for the end-to-end script.

## 2. Business requirements

- BR-1: Users get new releases without reinstalling by hand.
- BR-2: A hijacked GitHub release account alone cannot ship an update (the signing key is not on GitHub).
- BR-3: The update check leaks nothing about the user or machine.
- BR-4: An update never interrupts a running task, and a broken update can be undone.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | `check` sends one GET to `https://api.github.com/repos/rohitmaxxx/freedive/releases?per_page=20` with only `Accept` and `User-Agent: Freedive-update-check`: no cookies, auth, body or ids. Nothing runs until called. | `src/freedive/update.py` (`FEED_REPO`, `USER_AGENT`, `check`, `_open`) | UPD-01 |
| FR-2 | `pick_release` ignores drafts, prereleases, bad tags, same and older versions, and picks the newest. Status is `available`, `up_to_date`, `no_key`, `no_build` or `error`. With an empty or missing key list it answers `no_key` and makes no request. | `src/freedive/update.py` (`pick_release`, `check`, `load_keys`) | UPD-01 |
| FR-3 | Trust: the manifest (max 64 KiB) and `freedive-update.json.sig` (base64 Ed25519, max 4 KiB) must verify against a key in `update_keys.json` (`{"schema": 1, "keys": [{"id", "ed25519"}]}`; any listed key verifies) before parsing. Schema 1 has exact keys `schema, version, tag, published, notes_url, assets`; `tag == "v" + version`; version strictly newer (no downgrade); assets per platform `macos-arm64` (`team_id` `[A-Z0-9]{10}`), `windows-x64` (`publisher`), `linux-x86_64`; size at most 2 GiB. | `src/freedive/update.py` (`verify_signature`, `parse_manifest`) | UPD-02 |
| FR-4 | `download` streams the installer into a 0700 folder with a hard size cap, refuses short or oversize files and SHA-256 mismatches (deleting them), and writes only inside the folder. | `src/freedive/update.py` (`download`) | UPD-02 |
| FR-5 | Every request and redirect (max 5) is HTTPS to `github.com`, `api.github.com`, `objects.githubusercontent.com` or `release-assets.githubusercontent.com`, with a pinned CA bundle and 10 s timeouts. Test overrides `FREEDIVE_UPDATE_TEST_FEED` (loopback `http://127.0.0.1:PORT` only) and `FREEDIVE_UPDATE_TEST_KEYS`. | `src/freedive/update.py` (`Feed.check_url`, `default_feed`) | UPD-01, UPD-02 |
| FR-6 | CLI `freedive update check|download` with `--json`, `--current`, `--platform {macos-arm64,windows-x64,linux-x86_64}`, `--to DIR` (download, required), `--progress` (JSON `{"progress","total"}` lines on stderr). Exit 0 for any answer, 1 for `status: error` (JSON with `--json`). | `src/freedive/update.py` (`add_parser`, `cmd_update`) | CLI-15 |
| FR-7 | Mac UI: status menu and app menu item titles follow the phase: "Check for Updates…", "Checking for Updates…", "Download Freedive X…", "Downloading Freedive X… N%", "Restart to Install Freedive X…", "Installing…". User check alert "Freedive X is available (you have Y). Download?" (**Download** / **Later** / **Release notes**); "Ready. Restart and install?" (**Restart** / **Later**, Later is default); failure "Freedive could not update" (**OK** / **View releases**). The daily check (`updateDailyCheck`, default off) runs at most once a day, never downloads and never shows an alert; it sets the popover update notice. | `app/Sources/FreediveApp/UpdateController.swift`, `app/Sources/FreediveCore/UpdateCheck.swift` | UPD-03 |
| FR-8 | Install gate: restart is refused while a task is active, the mic is open, a confirmation is on screen, text or a batch is queued, or a key is held (`UpdateCheck.installGate`). | `app/Sources/FreediveCore/UpdateCheck.swift` | UPD-03 |
| FR-9 | Install: the DMG is mounted read-only; the candidate must have the same bundle ID and promised version; a running Developer ID build accepts only a candidate meeting the Apple-anchored Developer ID requirement for the same team, also named in the manifest; ad-hoc builds rely on manifest plus SHA-256; symlinked apps and staged copies tampered before install are refused. The old bundle is kept as `Freedive-previous.app`. | `app/Sources/FreediveCore/UpdateInstall.swift` | UPD-03 |
| FR-10 | Rollback: after the new build's brain fails twice in a row (`failuresBeforeRollback = 2`) the app offers "Go back to Freedive X?" (**Go back to X** / **Keep Y**, Keep is default), also from the status menu ("Go back to Freedive X…"). A healthy brain confirms the update and no rollback is offered. | `app/Sources/FreediveCore/UpdateInstall.swift`, `app/Sources/FreediveApp/UpdateController.swift` | UPD-03 |
| FR-11 | Headless `freedive-client update check|install|brain|rollback` (`--app`, `--profile`, `--python`, `--confirm download,restart`, `--result ok|fail`) prints one JSON object per step; exit 0 when the step did what was asked, else 1. `app/scripts/e2e_update.sh` runs it against a fake GitHub on 127.0.0.1 with a throwaway key. | `app/Sources/freedive-client/Update.swift`, `app/scripts/e2e_update.sh`, `tests/fake_github.py` | UPD-04 |

## 4. Non-functional requirements

| Item | Limit |
|---|---|
| API reply | 4 MiB |
| Manifest / signature | 64 KiB / 4 KiB |
| Installer | 2 GiB cap while streaming |
| Redirects | 5 |
| Timeouts | 10 s per connect and per read; the Swift runner has its own timeout |
| Daily check | at most once a day, opt-in |

## 5. User journeys

1. User picks "Check for Updates…": the alert offers Freedive X; **Download** shows progress in the menu; "Ready. Restart and install?" then **Restart** swaps the app.
2. Opt-in daily check finds a release: the popover shows "Freedive X is available (you have Y)." with **Download…** and **Later**.
3. New build's brain fails twice: "Go back to Freedive X?"; **Go back** restores `Freedive-previous.app`.
4. A task is running: restart is refused with the reason.

## 6. UI requirements

Strings as listed in FR-7 and FR-10, plus "macOS is running Freedive from a temporary copy. Move Freedive to Applications…" when the app is translocated, and `BrainLaunch.notInstalledMessage` when no brain exists.

## 7. API requirements

- `freedive update check [--json] [--current V] [--platform P]`
- `freedive update download --to DIR [--json] [--current V] [--platform P] [--progress]`
- JSON: `{status, current, platform, releases_url, …}`; `available` adds `version`, `tag`, `published`, `notes_url`, `asset {name, size, sha256, team_id, publisher}`; download adds `status: downloaded`, `path`.
- Env: `FREEDIVE_UPDATE_TEST_FEED`, `FREEDIVE_UPDATE_TEST_KEYS`, `FREEDIVE_UPDATE_PROFILE`.

## 8. Data requirements

| Data | Location |
|---|---|
| Public keys | `src/freedive/update_keys.json` (ships `"keys": []`) |
| Updater state, downloads, previous app | `~/Library/Application Support/Freedive/update-state.json`, `Updates/`, `Freedive-previous.app` |
| Download folder (CLI) | `--to DIR`, created 0700 |
| UserDefaults | `updateDailyCheck` (default false), `updateLastCheck` |

## 9. Security requirements

- SEC-1: Verify the signature before parsing anything in the manifest.
- SEC-2: No downgrades; tag must match the version.
- SEC-3: GitHub hosts over HTTPS only; test feed loopback only.
- SEC-4: Same-team Developer ID requirement on swap for Developer ID builds.
- SEC-5: The private signing key is never stored on GitHub; never reuse a key from another product.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | A newer release is found; drafts, prereleases, same and older versions are ignored; the newest valid tag wins. | FR-2 |
| AC-2 | Requests carry no cookies, auth or body; no request is made unless `check` is called. | FR-1 |
| AC-3 | An empty or missing key list means `no_key` and no request; the shipped key file is valid; a damaged key file is refused. | FR-2, FR-3 |
| AC-4 | Invalid signatures, tampered manifests and wrong keys are refused; any listed key verifies; a signed manifest cannot downgrade; the schema is strict. | FR-3 |
| AC-5 | A platform with no build answers `no_build`. | FR-2 |
| AC-6 | Download verifies and writes only into its folder; SHA-256 mismatch, oversize and short downloads are refused and deleted. | FR-4 |
| AC-7 | A redirect to a foreign host is refused, a redirect within GitHub hosts is followed, only GitHub HTTPS is allowed, the test feed works only on loopback, and timeouts are reported. | FR-5 |
| AC-8 | `update check/download --json` print one JSON object; an error is JSON with exit 1; the parser has `update`. | FR-6 |
| AC-9 | The Swift runner parses `available`, `downloaded` and other statuses, progress lines and plain parse failures, refuses an offer that is not newer, and times out. | FR-7 |
| AC-10 | The daily check is off by default, runs at most once a day, never downloads by itself. | FR-7 |
| AC-11 | The update menu title follows the phase. | FR-7 |
| AC-12 | The install gate waits for active tasks, an open mic, a confirmation on screen, a queued batch and a held key, and allows resting or paused sessions. | FR-8 |
| AC-13 | A different team ID, a self-signed team ID, a symlinked app and a staged copy tampered before install are refused and the app is unchanged; the Developer ID requirement is Apple-anchored. | FR-9 |
| AC-14 | Swap then rollback restores the previous version; a healthy brain confirms and offers no rollback. | FR-10 |
| AC-15 | The update alerts (available, ready to restart, could not update, translocated) show the documented titles and buttons with the safe default. | FR-7, FR-10 |
| AC-16 | Headless `freedive-client update` upgrades from a fake GitHub, refuses tampered releases and rolls back (`app/scripts/e2e_update.sh`). | FR-11 |
| AC-17 | A real signed Freedive release, published on `rohitmaxxx/freedive`, is found, downloaded, verified and installed by a shipped build. | FR-1 to FR-10 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_update.py | `test_newer_release_found`, `test_draft_and_prerelease_ignored`, `test_same_and_older_ignored`, `test_newest_of_several_picked_and_bad_tags_skipped` | Python |
| AC-2 | tests/test_update.py | `test_requests_carry_no_cookies_auth_or_body`, `test_check_makes_no_request_without_being_called` | Python |
| AC-3 | tests/test_update.py | `test_empty_or_missing_key_list_means_no_verified_updates_and_no_request`, `test_shipped_key_file_is_valid`, `test_damaged_key_file_refused` | Python |
| AC-4 | tests/test_update.py | `test_invalid_signature_refused`, `test_tampered_manifest_refused`, `test_wrong_key_refused`, `test_rotated_keys_any_listed_key_verifies`, `test_signed_manifest_cannot_downgrade`, `test_manifest_schema_is_strict` | Python |
| AC-5 | tests/test_update.py | `test_no_build_for_platform` | Python |
| AC-6 | tests/test_update.py | `test_download_verifies_and_writes_only_into_folder`, `test_sha256_mismatch_refused_and_deleted`, `test_size_over_cap_refused_and_deleted`, `test_short_download_refused` | Python |
| AC-7 | tests/test_update.py | `test_redirect_to_foreign_host_refused`, `test_redirect_within_allowed_host_followed`, `test_real_feed_allows_only_github_https`, `test_test_feed_only_on_loopback`, `test_default_feed_is_github_and_test_env_needs_loopback`, `test_timeout` | Python |
| AC-8 | tests/test_update.py | `test_cli_check_and_download_json`, `test_cli_error_is_json_with_exit_1`, `test_cli_parser_has_update` | Python |
| AC-9 | app/Tests/FreediveCoreTests/UpdateCheckTests.swift | `parsesAvailableAndDownloaded`, `parsesOtherStatuses`, `progressLines`, `parseFailuresArePlain`, `refusesOfferThatIsNotNewer`, `runnerTimesOut` | Swift |
| AC-10 | app/Tests/FreediveCoreTests/UpdateCheckTests.swift; app/Tests/FreediveAppTests/UpdateSettingsTests.swift | `optInOffMeansNoAutomaticCheck`, `dailyCheckAtMostOnceADay`, `dailyCheckNeverDownloadsOnItsOwn`; `dailyUpdateCheckIsOffByDefaultAndTickDoesNothing` | Swift |
| AC-11 | app/Tests/FreediveAppTests/UpdateSettingsTests.swift | `updateMenuFollowsThePhase` | Swift |
| AC-12 | app/Tests/FreediveAppTests/UpdateSettingsTests.swift | `installGateWaitsForActiveTasksAndOpenMicrophone`, `installGateWaitsForAConfirmationOnScreen`, `installGateWaitsForAQueuedOrRunningBatch`, `installGateWaitsForAHeldKey`, `installGateAllowsRestingAndPausedConnectedSessions` | Swift |
| AC-13 | app/Tests/FreediveCoreTests/UpdateInstallTests.swift | `differentTeamIDRefusedAndAppUnchanged`, `selfSignedTeamIDIsNotTrusted`, `symlinkedAppInTheImageIsRefused`, `stagedCopyTamperedBeforeInstallIsRefused`, `developerIDRequirementIsAppleAnchoredAndCompiles` | Swift |
| AC-14 | app/Tests/FreediveCoreTests/UpdateInstallTests.swift | `swapThenRollback`, `healthyBrainConfirmsAndNoRollbackIsOffered` | Swift |
| AC-15 | none found | - | manual |
| AC-16 | app/scripts/e2e_update.sh (with tests/fake_github.py) | (script, not part of the automated suite) | manual |
| AC-17 | none | - | manual (needs a real signed release) |

## 12. Implementation status

- Status: In progress. Shipped code. AC-1 to AC-14 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: UPD-01, UPD-02, UPD-03, UPD-04, CLI-15.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-15 | `UpdateController` alerts have no test; only the menu phase is tested. | A Swift test on the alert builders, or a manual check on a build. |
| AC-16 | `app/scripts/e2e_update.sh` is a shell script outside the pytest/Swift/cargo suites. | Run `make venv && app/scripts/e2e_update.sh` on macOS (or wire it into CI). |
| AC-17 | `src/freedive/update_keys.json` ships `"keys": []`, so every shipped build answers `no_key`; no tool signs `freedive-update.json`; no signed release exists on `rohitmaxxx/freedive`. Needs real credentials and a notarized/signed DMG. | Specs 026 and 027, then a manual upgrade from one published release to the next. |

Known gaps (not ACs): `FREEDIVE_UPDATE_TEST_FEED`/`FREEDIVE_UPDATE_TEST_KEYS` are honoured in shipped builds (loopback only; docs/security/threat-model.md T4).
