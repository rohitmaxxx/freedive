# 023: Installers and packaging

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | macOS 14+ arm64 (DMG, source install), Windows x64 (MSI), Linux x86_64 (AppImage), CI (GitHub Actions) |
| Inventory IDs | PKG-01, PKG-02, PKG-03, PKG-04, PKG-05, PKG-06, PKG-07, PKG-08, PKG-09, PKG-10, PKG-11, PKG-12, PKG-13, PKG-14, PKG-15 |
| Related specs | 018-updates, 021-windows-client, 022-linux-client, 024-website, 026-update-manifest-signing-tooling, 028-windows-code-signing, 029-github-pages-deploy-workflow, 031-homebrew-tap-publishing |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

How Freedive is built, packaged, checked and released: the one-line installer (`docs/install.sh`), the macOS source install (`scripts/install.sh`, `make app`), the app bundler and signing (`app/scripts/bundle.sh`), the DMG with a pinned runtime and hash-locked brain (`scripts/build_dmg.sh`, `scripts/dmg_brain.py`) and its self-test check (`scripts/check_dmg.sh`), the Windows MSI (WiX 5, embeddable Python), the Linux AppImage and its `AppRun` launcher, the Homebrew cask template, the release and CI workflows, the Makefile targets and the dependency pins. Release target repository: `rohitmaxxx/freedive`; bundle ID `ai.freedive.app`.

## 2. Business requirements

- BR-1: A user installs Freedive with one command on macOS or Linux, or a direct MSI download on Windows, without sudo.
- BR-2: Every installer is integrity-checked (SHA256SUMS) before anything is installed.
- BR-3: Bundled brains are reproducible: pinned runtimes and hash-locked dependencies from PyPI only.
- BR-4: Releases are drafts reviewed by a maintainer, with SBOM and provenance attestation.
- BR-5: macOS permission grants survive rebuilds (stable signing identity).

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | One-line installer: fetch with `curl --proto '=https,file' --proto-redir '=https'`; verify `SHA256SUMS` before mounting or installing; never sudo; macOS 14+ DMG to `/Applications` (or `~/Applications` when not writable); clear `com.apple.quarantine` on the verified app only; open it unless `FREEDIVE_NO_OPEN=1`; Linux AppImage to `~/.local/bin/freedive` (x86_64 only); Windows prints the MSI link; env `FREEDIVE_RELEASE_URL`, `FREEDIVE_OS`, `FREEDIVE_ARCH`, `FREEDIVE_INSTALL_DIR`, `FREEDIVE_NO_OPEN`; refuses an unrendered `{{` repo; `REPO='rohitmaxxx/freedive'` | `docs/install.sh` | PKG-01 |
| FR-2 | Source install: `.venv` brain (with `local-stt` on Python 3.12/3.13), records `~/Library/Application Support/Freedive/brain.json`, Swift 6 check, app bundle; flags `--debug`, `--brain`, `--open`; unknown option exits 2; stable signing identity by default | `scripts/install.sh` | PKG-02 |
| FR-3 | App bundler and signing modes: ad-hoc, stable self-signed identity, Developer ID; an identity name is never run as shell; a bad mode is refused before anything runs; FixtureApp bundle | `app/scripts/bundle.sh`, `app/scripts/local-identity.sh`, `app/Resources/Freedive-Info.plist`, `app/Resources/Freedive.entitlements` | PKG-03 |
| FR-4 | DMG build: plan mode `adhoc`/`signed`/`notarize`/`error`; python-build-standalone CPython 3.13.18 (SHA-256 pinned) into `Freedive.app/Contents/Resources/brain`; deps from `scripts/brain-lock.txt` with `--require-hashes --no-deps`; sign inside out with hardened runtime; leak check for build root/home; optional notarization and stapling; `dist/Freedive.dmg` and `dist/SHA256SUMS`; a DMG never uses the stable local identity | `scripts/build_dmg.sh`, `scripts/dmg_brain.py`, `scripts/brain-lock.txt` | PKG-04 |
| FR-5 | DMG check: mount read-only, verify the signature, run the app self-test with `PATH=/bin:/sbin`, confirm the bundled brain ran a dry run | `scripts/check_dmg.sh` | PKG-05 |
| FR-6 | Windows MSI: static-CRT `freedive-windows` build with path remapping; python.org embeddable 3.13.17 pinned by SHA-256 and signer-checked; deps from `scripts/brain-lock-windows.txt` (`--require-hashes --only-binary :all:`); WiX 5.0.2; per-machine install to Program Files\Freedive; `bin\` on system PATH; Start menu entry to `freedive.cmd`; ARP links to the GitHub repo, no Modify; `out/Freedive-<version>-x64.msi` | `clients/windows/packaging/build-msi.ps1`, `Freedive.wxs`, `scripts/brain-lock-windows.txt` | PKG-06 |
| FR-7 | MSI checks: `check_msi.py tables` (launchers, Start menu, PATH, setup pages) and `imports` (no VC++ runtime DLL); `check-msi.ps1` silent install, inspect, uninstall | `scripts/ci/check_msi.py`, `clients/windows/packaging/check-msi.ps1` | PKG-07 |
| FR-8 | Windows `.cmd` launchers: Start menu task loop (starts the brain once with an owner token, runs tasks in dry-run, stops when the client fails), brain launcher (`python.exe -I -B -m freedive.cli serve`), `bin` shim usable by name from PATH | `clients/windows/packaging/freedive.cmd`, `freedive-brain.cmd`, `bin/freedive-brain.cmd` | PKG-08 |
| FR-9 | AppImage build (Linux x86_64): pinned CPython 3.12.16, appimagetool 1.9.1, type2 runtime; `--features pipewire` unless `--no-pipewire`; `--remap-path-prefix`; drops `direct_url.json`; fails on home/repo path leaks; output `.scratch/appimage/Freedive-x86_64.AppImage` (not published) | `clients/linux/packaging/build-appimage.sh` | PKG-09 |
| FR-10 | `AppRun`: `brain` / `client` subcommands; starts the brain on 127.0.0.1:8765 if none runs, with one owner token for brain and client (`serve --only-named-hosted`); attaches to a running brain by exec; libpipewire install hint (only for a pipewire client); stops its children on signal and keeps the client's exit status; stops nothing by name or port; `freedive.desktop` (`Exec=freedive`, `Icon=freedive`) and `freedive.svg` | `clients/linux/packaging/AppRun`, `freedive.desktop`, `freedive.svg` | PKG-10 |
| FR-11 | Homebrew cask template `version "0.0.0"`, all-zero `sha256` (fails closed); filled at release from the tag and DMG hash into `dist/freedive.rb`; URL `https://github.com/rohitmaxxx/freedive/releases/download/v#{version}/Freedive-macOS.dmg`; arm64, Sonoma+; not published | `packaging/homebrew/freedive.rb`, `scripts/ci/fill_cask.py` | PKG-11 |
| FR-12 | Release workflow: tag must equal the version everywhere `tests/test_version.py` checks; jobs `dmg`, `appimage`, `msi`, then `draft-release` (cask, SBOM, SHA256SUMS, `release_files.py`, provenance attestation, DRAFT with `docs/release-notes/<tag>.md`); `release_files.py` allows only `Freedive-macOS.dmg`, `Freedive-linux-x86_64.AppImage`, `Freedive-windows-x64.msi`, `freedive.rb`, `freedive-sbom.spdx.json`, `SHA256SUMS`, needs at least one installer and exact hashes; signing secrets all or none | `.github/workflows/release.yml`, `scripts/ci/release_files.py` | PKG-12 |
| FR-13 | CI workflow (lint, schema, Python on 3 OSes, Rust, Linux e2e, Swift, install, gitleaks, audit, workflow policy, MSI), CodeQL, Scorecard; actions pinned by SHA, `contents: read`, `persist-credentials: false`, every job has a timeout; leak and conflict-marker scans | `.github/workflows/ci.yml`, `codeql.yml`, `scorecard.yml`, `scripts/ci/gate.py`, `scripts/ci/tools.sh` | PKG-13 |
| FR-14 | Makefile targets: `app`, `app-debug`, `app-stable`, `app-adhoc`, `forget-signing`, `brain-only`, `brain`, `doctor`, `demo`, `dmg`, `dmg-check`, `test*`, `check-windows/linux`, `e2e-linux`, `appimage-linux`, `ci*`, `fmt`, `bench-speed`, `bench-report`, `clean` | `Makefile` | PKG-14 |
| FR-15 | Every Python requirement pinned `name==version`; extras `dev`, `voice`, `local-stt`; `.env.example` lists key variable names | `pyproject.toml`, `.env.example` | PKG-15 |

## 4. Non-functional requirements

- Pinned runtimes by SHA-256: CPython 3.13.18 (DMG), 3.13.17 embeddable (MSI), 3.12.16 (AppImage); appimagetool 1.9.1; WiX 5.0.2 pinned by version only.
- Rust release builds `--locked`, `lto = true`, `strip = true`; toolchain 1.98.1.
- CI line-coverage floor 80.11% on macOS (`COV_FLOOR`).
- Installer download uses `--retry 2`; any hash mismatch or missing entry installs nothing and keeps an existing install.

## 5. User journeys

1. macOS: `curl -fsSL https://rohitmaxxx.github.io/freedive/install.sh | sh` → SHA256SUMS check → `Freedive.app` copied → quarantine cleared → app opens.
2. Linux: same command → AppImage to `~/.local/bin/freedive` → `freedive` starts brain + client.
3. Windows: installer prints the MSI link → MSI → Start menu "Freedive" → task loop in dry-run.
4. Developer: `make app` → `.venv` brain + stable-signed `Freedive.app`.
5. Maintainer: bump versions → tag `vX.Y.Z` → release workflow → review draft → publish.

## 6. UI requirements

- Installer output lines, e.g. `Freedive needs macOS 14 or newer (this Mac has …).`, `/Applications is not writable for this user, installing to …`, and the refusal `this is the unrendered template of the installer; use the one-liner from the README`.
- MSI: `WixUI_Minimal` pages that say where Freedive went; Apps and features entry with links and no Modify.
- AppImage: libpipewire install command printed when missing.

## 7. API requirements

- `docs/install.sh` env: `FREEDIVE_RELEASE_URL`, `FREEDIVE_OS`, `FREEDIVE_ARCH`, `FREEDIVE_INSTALL_DIR`, `FREEDIVE_NO_OPEN`.
- `scripts/install.sh [--debug] [--brain] [--open]`; `FREEDIVE_SIGNING=adhoc`.
- DMG build env: `FREEDIVE_SIGN_ID`, `FREEDIVE_NOTARY_PROFILE` or `FREEDIVE_NOTARY_KEY`/`_KEY_ID`/`_ISSUER`, `FREEDIVE_CHECK_OUT`.
- `AppRun [brain|client] [client flags]`; `FREEDIVE_OS_RELEASE` overrides `/etc/os-release` for the hint.
- Release secrets (names only): `MACOS_CERT_P12`, `MACOS_CERT_PASSWORD`, `MACOS_SIGN_ID`, `NOTARY_KEY`, `NOTARY_KEY_ID`, `NOTARY_ISSUER`.

## 8. Data requirements

- Release assets: `Freedive-macOS.dmg`, `Freedive-windows-x64.msi`, `Freedive-linux-x86_64.AppImage`, `freedive.rb`, `freedive-sbom.spdx.json`, `SHA256SUMS`.
- `~/Library/Application Support/Freedive/brain.json` (source install brain location).
- Lock files: `scripts/brain-lock.txt`, `scripts/brain-lock-windows.txt`; `clients/Cargo.lock`.
- Version copies kept equal: `pyproject.toml`, `clients/Cargo.toml` + `Cargo.lock`, `app/Resources/Freedive-Info.plist`, `app/Sources/FreediveCore/Protocol.swift`, `build-msi.ps1`, `check-msi.ps1`.

## 9. Security requirements

- SEC-1: HTTPS-only download (file:// for tests), hash check before mount/install, no sudo, quarantine cleared only on the verified app.
- SEC-2: Bundled brains run isolated (`-I`), deps hash-locked from PyPI only; python.org binaries must carry their expected signer.
- SEC-3: Build-path and home-folder leak checks in DMG and AppImage.
- SEC-4: Release creates drafts only; partial signing secrets fail the job.
- SEC-5: CI uses no secrets, read-only token, pinned actions, gitleaks, pip-audit, cargo-deny.
- Residual (threat model T4): SHA256SUMS come from the same release (integrity, not authenticity); attestations are not verified by the installer.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | A good hash installs the app (and replaces an older install) on macOS | FR-1 |
| AC-2 | A bad or missing hash installs nothing and keeps an existing install | FR-1 |
| AC-3 | Linux: good hash installs the AppImage; bad hash installs nothing; other arch refused | FR-1 |
| AC-4 | Windows OS prints the MSI link and installs nothing | FR-1 |
| AC-5 | The script runs only from its last line (safe against a truncated download) and is shellcheck-clean | FR-1 |
| AC-6 | An unrendered `{{REPO_SLUG}}` template refuses to guess a repo | FR-1 |
| AC-7 | Source installs default to the stable identity; `make app-adhoc` undoes it; a DMG never uses it | FR-2, FR-3, FR-14 |
| AC-8 | A bad signing mode is refused before anything runs; identity names are never run as shell | FR-3 |
| AC-9 | Release files: expected set passes; any other file, subfolder or missing installer fails; SHA256SUMS must match exactly | FR-12 |
| AC-10 | The release workflow refuses a tag for another version; every version copy carries the release version | FR-12 |
| AC-11 | MSI keeps its package identity, Start menu entry runs the launcher, ARP lists links without Modify, pages say where Freedive went | FR-6 |
| AC-12 | MSI bundles the pinned python.org embeddable zip, checks each binary's signer, installs from the Windows hash lock, starts the brain isolated | FR-6 |
| AC-13 | MSI table check passes a complete package and names each missing piece; the client must not need the VC++ runtime | FR-7 |
| AC-14 | Launcher starts the brain once, runs tasks in dry-run, stops when the client fails; `freedive-brain.cmd` works by name from PATH | FR-8 |
| AC-15 | AppImage: missing libpipewire prints the install command and starts nothing; the brain alone does not need it; build marks a pipewire client | FR-9, FR-10 |
| AC-16 | AppRun gives brain and client one owner token, attaches to a running brain, stops its children on signal and stops nothing by name or port | FR-10 |
| AC-17 | Release fills the cask version and sha256; the real cask template can be filled | FR-11 |
| AC-18 | Workflow policy rules enforced (pins, timeouts); repo workflows pass; leak patterns and conflict markers caught | FR-13 |
| AC-19 | Every Python dependency is pinned exactly | FR-15 |
| AC-20 | DMG check mounts the image and the app self-test completes a Demo dry run with the bundled brain | FR-5 |
| AC-21 | A notarized, Developer ID signed DMG is produced and stapled | FR-4 |
| AC-22 | MSI installs and uninstalls cleanly on an admin Windows machine (`check-msi.ps1`) | FR-7 |
| AC-23 | `build-appimage.sh` produces a working AppImage on Linux x86_64 with no path leaks | FR-9 |
| AC-24 | A tag push produces a draft release with SBOM, SHA256SUMS and provenance attestation on GitHub | FR-12 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_install_script.py | `test_good_hash_installs_the_app`, `test_good_hash_replaces_an_older_install` (skip without macOS `hdiutil`) | Python |
| AC-2 | tests/test_install_script.py | `test_bad_or_missing_hash_installs_nothing`, `test_bad_hash_keeps_the_existing_install`, `test_missing_release_fails` | Python |
| AC-3 | tests/test_install_script.py | `test_linux_good_hash_installs_the_appimage`, `test_linux_bad_hash_installs_nothing`, `test_linux_other_arch_is_refused` | Python |
| AC-4 | tests/test_install_script.py | `test_windows_prints_the_msi_link` | Python |
| AC-5 | tests/test_install_script.py | `test_script_runs_only_from_its_last_line`, `test_shellcheck_clean` (skips without shellcheck) | Python |
| AC-6 | tests/test_install_script.py | `test_unrendered_template_refuses_to_guess_a_repo` (skips on the rendered `docs/install.sh`) | Python (skips) |
| AC-7 | tests/test_bundle_signing.py | `test_a_source_install_defaults_to_stable_and_the_dmg_never_does`, `test_make_app_is_stable_and_make_app_adhoc_undoes_it`, `test_the_stable_identity_choice` | Python |
| AC-8 | tests/test_bundle_signing.py | `test_a_bad_signing_mode_is_refused_before_anything_runs`, `test_an_identity_name_is_never_run_as_shell` | Python |
| AC-9 | tests/test_release_files.py | `test_the_expected_release_passes`, `test_any_other_file_fails`, `test_a_subfolder_fails`, `test_no_installer_fails`, `test_sha256sums_must_match_the_files_exactly`, `test_release_yml_releases_dist_only_after_the_check` | Python |
| AC-10 | tests/test_version.py | `test_the_release_workflow_refuses_a_tag_for_another_version`, `test_the_client_crates_and_their_lock_entries_carry_it`, `test_the_mac_app_carries_it`, `test_the_msi_build_defaults_to_it` | Python |
| AC-11 | tests/test_windows_msi_installer.py | `test_the_package_keeps_its_identity`, `test_a_start_menu_entry_runs_the_launcher`, `test_apps_and_features_lists_it_with_links_and_no_modify`, `test_the_installer_has_pages_and_says_where_freedive_went` | Python |
| AC-12 | tests/test_windows_msi_python.py | `test_the_bundled_python_is_the_pinned_python_org_embeddable_zip`, `test_every_python_org_binary_needs_its_exact_signer`, `test_dependencies_install_from_the_windows_hash_lock`, `test_the_brain_starts_isolated` | Python |
| AC-13 | tests/test_check_msi.py; tests/test_msi_wix.py; tests/test_msi_paths.py; tests/test_msi_rustflags.py | `test_a_complete_package_passes`, `test_each_missing_piece_fails`, `test_the_client_must_not_need_the_visual_cpp_runtime`; `test_wix_cache_follows_the_requested_version`; `test_msi_uses_literal_checkout_paths`; `test_msi_restores_rustflags` | Python |
| AC-14 | tests/test_windows_msi_installer.py | `test_the_launcher_starts_the_brain_once_and_runs_tasks_in_dry_run`, `test_the_launcher_stops_when_the_client_fails_and_never_says_ready`, `test_freedive_brain_cmd_works_by_name_from_path` | Python |
| AC-15 | tests/test_linux_appimage_pipewire.py | `test_missing_libpipewire_prints_the_install_command_and_starts_nothing`, `test_the_brain_alone_does_not_need_libpipewire`, `test_the_build_marks_a_pipewire_client` | Python |
| AC-16 | tests/test_linux_appimage_signals.py | `test_apprun_gives_the_brain_it_starts_and_the_client_one_owner_token`, `test_apprun_attaches_to_a_running_brain_by_exec`, `test_apprun_stops_its_children_on_signal`, `test_apprun_stops_nothing_by_name_or_port` | Python |
| AC-17 | tests/test_ci_gate.py | `test_release_fills_the_cask_version_and_sha256`, `test_the_real_cask_can_be_filled` | Python |
| AC-18 | tests/test_ci_gate.py | `test_each_policy_rule_is_enforced`, `test_the_repo_workflows_pass_the_policy`, `test_a_job_key_written_plainly_still_needs_a_timeout`, `test_leak_patterns`, `test_conflict_markers_are_found` | Python |
| AC-19 | tests/test_ci_gate.py | `test_every_python_dependency_is_pinned_exactly` | Python |
| AC-20 | none (`scripts/check_dmg.sh`, run in the release `dmg` job) | none | manual |
| AC-21 | none | none | manual (Apple credentials) |
| AC-22 | none (`clients/windows/packaging/check-msi.ps1`, CI `msi` job) | none | manual (admin Windows) |
| AC-23 | none (`make appimage-linux`) | none | manual (Linux x86_64) |
| AC-24 | none (`.github/workflows/release.yml`) | none | manual (GitHub) |

## 12. Implementation status

- Status: In progress. Shipped (v0.3.0 packaging). AC-1 to AC-5 and AC-7 to AC-19 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: PKG-01 to PKG-15.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-6 | The test skips on the rendered `docs/install.sh` (it needs the `{{REPO_SLUG}}` template from `scripts/public/site/`, which is not in this tree) | A template copy of the installer in the tree |
| AC-20 | `scripts/check_dmg.sh` has no automated test (inventory: "none found"); runs only in the release `dmg` job | `make dmg && make dmg-check` on macOS arm64 |
| AC-21 | Notarization needs the Developer ID certificate and App Store Connect key (release environment secrets); none configured for Freedive yet | A tagged release with all five secrets set |
| AC-22 | `check-msi.ps1` needs an admin Windows runner | CI `msi` job on GitHub |
| AC-23 | The AppImage build runs only on Linux x86_64; tests check the launcher and script markers, not a real build | `make appimage-linux` on Linux |
| AC-24 | The release workflow has not run for `rohitmaxxx/freedive` | Push a `vX.Y.Z` tag on the GitHub repo |

Known gaps (not ACs):
- Windows MSI and client are unsigned (028-windows-code-signing).
- The MSI `UpgradeCode` and component GUIDs were replaced with Freedive's own on 2026-12-19 (ADR 0002); `test_the_package_keeps_its_identity` pins the new value.
- The AppImage installs the brain without a hash lock (the DMG and MSI use one).
- No signed update manifest is produced (026-update-manifest-signing-tooling); nothing publishes the cask to a tap (031-homebrew-tap-publishing).
- `scripts/install.sh` installs exact pins without hashes.
