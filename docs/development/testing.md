# Testing

Freedive is a rebrand of Freefall (MIT). It inherits Freefall's test suites unchanged apart from names. Paths are relative to the repo root.

## 1. Landscape

| Suite | Location | Size (approx.) | Runner | Platforms |
|---|---|---|---|---|
| Python brain | `tests/` | 218 `test_*.py` files + `tests/bench/everyday_requests/`, about 2,000 test functions | pytest | macOS, Linux, Windows (with skips) |
| Swift macOS client | `app/Tests/` (3 targets, 90 files) | about 700 `@Test`/`func test` | `swift test` via `app/scripts/test.sh` | macOS |
| Rust clients + Rust brain | `clients/*/src` (unit) and `clients/*/tests` (integration) | about 350 `#[test]`: core 100, windows 97, linux 61, gate 50, lines 23, protocol 8, pycompat 8 | `cargo test --locked` | any OS. Some e2e tests are Linux/Windows only |
| Cross-language parity | fixtures in `clients/brain/*/tests/fixtures/`, `protocol/freedive-protocol.v1.json`, `clients/core/fixtures/` | | pytest + cargo + swift | |
| End-to-end scripts | `app/scripts/e2e_*.sh`, `clients/linux/scripts/e2e.sh`, Windows `e2e_windows.rs` | | shell / cargo | per OS |
| Benchmarks | `scripts/bench_speed.py`, `scripts/bench_report.py`, `tests/bench/`, `app/scripts/bench_pointer.py`, `benchmarks/*.json` | | python | macOS/any |

Ground rules (`CONTRIBUTING.md` "Rules"): tests stay offline (no network, no real screen injection). Use `providers/fake.py`, `decide/fake.py`, `httpx.MockTransport` and synthetic frames. Rust OS seams have fakes (`clients/core/src/fakes.rs`) that never touch the real screen, pointer or keyboard.

## 2. Python suite (`tests/`)

Config (`pyproject.toml`): `testpaths = ["tests"]`, `addopts = "-q"`. Coverage `source = ["freedive"]`, data file `.scratch/coverage/.coverage`. The Makefile adds `-p no:cacheprovider --basetemp .scratch/pytest-tmp` (its own temp dir, because a shared one gets cleaned by parallel runs).

### Files by area (218)

| Area | Count | Files (without the `test_` prefix) |
|---|---|---|
| Safety gate, decider, risk, privacy | 36 | `gate_backtracking`, `gate_bypasses`, `gate_fast_path`, `gate_floor`, `gate_focus_holds`, `gate_never_laxer`, `gate_preview`, `gate_quit_close`, `gate_round3/4/5`, `gate_rust_dialog`, `gate_self_launch`, `gate_typed_line`, `hold_bypass_probes`, `risk_word_forms`, `safety_decider_fallback`, `safety_tasks_capture`, `decide_malformed`, `local_decider`, `local_decider_word_forms`, `gemini_decider`, `nemotron_decider`, `mcp_decide_label`, `point_decline`, `confirm_typeahead`, `refused_retry_asks_again`, `refused_turns_stop_1226`, `stop_before_send`, `private_drive_shortcuts`, `canary_language`, `egress_allowlist`, `redact`, `privacy`, `owner_token`, `hosted_services_disclosed_1250` |
| Parity fixtures and protocol | 4 | `gate_parity_fixture`, `lines_parity_fixture`, `protocol_spec`, `spec_errors` |
| Commands, elements, drawing, acting, frames, planner | 41 | `act`, `acting_lock`, `commands`, `coordinates`, `demo_coordinates`, `draw`, `drive_draw_and_turns`, `drive_signature_and_stroke_limit`, `element_text`, `elements`, `empty_plan`, `frame_counts`, `frame_hold_recovery`, `frame_notifications`, `frame_receive`, `frame_wait_budget`, `frames_held`, `gestures`, `guide`, `inspect_context`, `inspect_never_aborts`, `instant`, `instant_browser_only`, `instant_shortcuts`, `background_open_note`, `background_recovery`, `issue86_background_done`, `let_go_where_pressed`, `mouse_hold`, `no_wait_for`, `open_links`, `planner_chat_return`, `planner_repeats`, `pointer`, `python_dash_m`, `replan_ax`, `reply_cut`, `session_chords`, `settle_race`, `stream_repeats`, `transient_targets` |
| Tasks, routines, replay, storage, MCP | 27 | `accounts`, `accounts_timeout`, `app_notes`, `catalog_cache_rows`, `catalog_tested_metadata`, `catalog_writes`, `cli_task_history`, `cli_task_input`, `companion`, `data_dir`, `mcp_task_outcome`, `mcp_tool_errors`, `replay`, `replay_bom`, `replay_path`, `replay_tail`, `routine_errors`, `routine_replay_asks_again`, `routine_steps`, `routines`, `storage_paths`, `task_asked`, `task_failure_messages`, `task_ids_across_sessions`, `task_note_ack`, `task_queries`, `task_updates` |
| Voice, speech, audio | 26 | `audio_cli`, `audio_resample`, `bench_voiced_boundaries`, `early_stt`, `issue264_ptt`, `issue544_local_voice`, `local_speech`, `mic_feedback`, `ptt_overlay_fits`, `session_audio_stop`, `speech_fallback`, `speech_model_storage`, `stale_voice`, `vad_empty_frame`, `vad_noise_escape`, `voice_decision_errors`, `voice_e2e`, `voice_file_stt_errors`, `voice_local`, `voice_missing_key`, `voice_partial_cancel`, `voice_session_errors`, `voice_snapshots`, `voice_startup`, `wav_truncation`, `wav_write_validation` |
| CLI, config, doctor, server, session | 24 | `app_status`, `brain`, `cli_capture_loss`, `cli_exact_flags`, `cli_refocus`, `cli_stops_on_refusal`, `clock_report_without_cmd_id_1226`, `config_errors`, `config_key_map_types`, `config_path`, `config_validation`, `disconnect_cleanup`, `doctor_data_folder`, `doctor_local_servers`, `doctor_ping`, `doctor_selected_local`, `fake_script_file`, `firstrun`, `report_width`, `serve_args`, `server`, `session_timeout`, `shutdown_control`, `timing_table` |
| Providers and models | 22 | `app_provider`, `chatgpt_provider`, `first_model`, `gemini_providers`, `gemini_thinking_budget`, `http_client_loops`, `key_vendor_aliases`, `local_planner_keeps_jobs_local_1220`, `local_timeout_1225`, `missing_key`, `missing_key_544`, `model_blip_retry`, `model_errors`, `model_space_qwen35_holo_1509`, `ollama_api_key_1276`, `openai_adapters`, `openrouter_reasoning`, `provider_sse`, `provider_warm`, `providers`, `providers_plus`, `unreadable_reply_retry` |
| Packaging, install, release, updater, CI | 18 | `bundle_signing`, `check_msi`, `ci_gate`, `install_script`, `linux_appimage_pipewire`, `linux_appimage_signals`, `migrate_monorepo`, `msi_paths`, `msi_rustflags`, `msi_wix`, `open_links_release_checks`, `release_files`, `site_facts`, `sources_compile`, `update`, `version`, `windows_msi_installer`, `windows_msi_python` |
| Windows/Linux platform adapters (Python) | 9 | `mss_capture`, `platform`, `windows_control`, `windows_display`, `windows_drive_type_pacing`, `windows_hook`, `windows_input`, `windows_microphone`, `windows_policy` |
| Live / duplex sessions | 7 | `live`, `live_act_limit`, `live_agent_refs`, `live_burst`, `live_duplex`, `live_late_disconnect_1374`, `bench_live` |
| Benchmark code | 4 | `bench_client`, `bench_client_startup`, `bench_report`, `bench_speed` |

The grouping is by file name. Some files cover more than one area.

### Helpers and fixtures

| File | Role |
|---|---|
| `tests/conftest.py` | `WINDOWS_KNOWN_FAILURES`: tests skipped on Windows by node id with a reason (POSIX uid/modes, `/tmp`), tracked as upstream "issue #63" |
| `tests/brain_host.py` | `as_brain_host` helper used by the parity fixture tests |
| `tests/fake_github.py` | fake GitHub release server plus Ed25519 `keygen`/`sign`/`manifest_for` for updater tests |
| `tests/ws_test_server.py`, `tests/coarse_clock.py`, `tests/codex_stub.py` | WebSocket test server, clock helper, stub Codex CLI for `test_chatgpt_provider.py` |
| `tests/fixtures/voice/` (9 WAVs), `tests/fixtures/voice-bench/` (7) | spoken requests (macOS `say`), silence, cough |
| `tests/bench/everyday_requests/` | `test_everyday_requests.py` (+ `everyday_cases.py`, `everyday_mac.py`): spoken requests to a real brain over a real WebSocket with a stub planner and a simulated Mac. Compares against a `RECORDED` result. Collected by the normal pytest run |

### Commands

```
make test-python                       # install .[dev] into .venv, run pytest
make test-brain                        # same via `make venv`
.venv/bin/python -m pytest -p no:cacheprovider tests/test_commands.py -k press
make ci-python                         # with coverage and the floor (macOS)
```

## 3. Swift suites (`app/Tests/`)

| Target | Files | Covers (examples) |
|---|---|---|
| `FreediveCoreTests` | 37 | parser (`ParserTests`, `GuideParserTests`), protocol (`ProtocolTests`, `ProtocolSpecTests`, `LiveProtocolTests`), safety (`SafetyTests`, `ControlPermissionTests`), disclosure, brain launch/URL/logs, element tables, draw, mapping and plan, updater (`UpdateCheckTests`, `UpdateInstallTests`), onboarding, ChatGPT sign-in, speech install |
| `FreediveClientTests` | 33 | headless client: AX search, secure-field masking (`SecureFieldMask*Tests`), brain process and proof (`BrainProcessTests`, `BrainProofTests`), process identity, capture start, keys end to end, guide end to end, transient targets, microphone formats, planning takeover |
| `FreediveAppTests` | 20 | app UI and state: onboarding, popover layout, menu bar, history, task book, foreign brain, update settings, speech models |

Runner: `app/scripts/test.sh`. It exports `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests` (default) so suites never touch the real `ai.freedive.app` Keychain items. With Command Line Tools only (no Xcode), it passes the `Testing.framework` path and rpaths so swift-testing actually runs. Extra args go to `swift test`.

```
make test-swift                                  # = app/scripts/test.sh
app/scripts/test.sh --filter ParserTests
make ci-swift                                    # bare-@State lint + swift build + tests (macOS)
```

## 4. Rust tests (`clients/`)

| Crate | Integration tests | Notes |
|---|---|---|
| `freedive-client-core` | `tests/spec.rs` (protocol, dialog fixture), `tests/session_fake.rs` (session with fakes), `tests/brain_e2e.rs` (real Python brain with `fake:demo`) | `brain_e2e` runs only when `FREEDIVE_PYTHON` is set, otherwise it is skipped |
| `freedive-protocol` | `tests/spec.rs` | decodes every schema example via `ClientEvent::decode` |
| `freedive-windows` | `tests/brain_platform.rs`, `tests/brain_connection_hint.rs`, `tests/e2e_windows.rs` | `e2e_windows` needs `FREEDIVE_WINDOWS_E2E=1` on a real Windows desktop and one process per test (CI loops `--exact <name> --test-threads=1`) |
| `freedive-linux` | `tests/bare_launch.rs`, `tests/xvfb_e2e.rs` | `xvfb_e2e` compiles on Linux only and runs only with `FREEDIVE_LINUX_E2E=1` (set by `clients/linux/scripts/e2e.sh`) |
| `freedive-gate` | `tests/parity.rs`, `tests/backtracking.rs` | `backtracking` timing guard is skipped in debug builds. Run it with `--release` |
| `freedive-lines` | `tests/parity.rs`, `tests/act_parity.rs` | |
| `freedive-pycompat` | unit tests only | |

```
make test-clients                 # every Rust test, with FREEDIVE_PYTHON for e2e against the real brain
make test-windows | make test-linux
make check-windows | make check-linux    # type-check other-OS backends from any OS
make ci-rust                      # clippy -D warnings (host + msvc target), tests, release backtracking
```

Rust always comes from the pinned rustup toolchain 1.98.1. A Homebrew `cargo` on PATH has no Windows std (`Makefile` comments). Install: `rustup toolchain install 1.98.1 --component clippy,rustfmt` and `rustup target add x86_64-pc-windows-msvc --toolchain 1.98.1` (`CONTRIBUTING.md`).

## 5. Cross-language parity

| What | Fixture | Python | Rust | Swift | One command |
|---|---|---|---|---|---|
| Protocol v1 | `protocol/freedive-protocol.v1.json` (schema + `examples`) | `tests/test_protocol_spec.py` (brain frames, plus reads `Protocol.swift`) | `clients/core/tests/spec.rs`, `clients/protocol/tests/spec.rs` | `ProtocolSpecTests.swift` | `make test-protocol` |
| Safety gate verdicts | `clients/brain/gate/tests/fixtures/gate_cases.json`, allowed gaps in `clients/brain/gate/tests/pending_rust.json` | `tests/test_gate_parity_fixture.py` (fixture still matches Python; `pypatterns.rs` matches the Python patterns) | `clients/brain/gate/tests/parity.rs` | | `make test-gate-parity` |
| Deny-pattern linearity | `clients/brain/gate/tests/fixtures/backtracking.json` | `tests/test_gate_backtracking.py` | `clients/brain/gate/tests/backtracking.rs` | | `make test-gate-parity` |
| Line grammar, element tables, event plans | `clients/brain/lines/tests/fixtures/lines_cases.json` | `tests/test_lines_parity_fixture.py` | `clients/brain/lines/tests/parity.rs`, `act_parity.rs` | | `make test-lines-parity` |
| Dialog element table | `clients/core/fixtures/dialog_elements.json` | | `clients/core/tests/spec.rs` | | `make test-clients` |

The gate and lines fixtures were recorded with Python 3.13 / Unicode 15.1.0. The Python checks compare a code point only when the running Python's Unicode tables agree with that recording. The fixtures are generated by a generator in the upstream private dev repo (`make parity-fixtures` there), which is not in this tree. Details: `docs/architecture/clients-architecture.md` section 3.

## 6. End-to-end scripts

| Script | Platform | What | Run |
|---|---|---|---|
| `app/scripts/e2e_background.sh` | macOS | real brain (fake provider) + `freedive-client` in background mode + FixtureApp. Types into FixtureApp only and reads back over AX | `PYTHON=.venv/bin/python app/scripts/e2e_background.sh` (needs `swift build --product freedive-client` and `app/scripts/bundle.sh` for FixtureApp) |
| `app/scripts/e2e_guide.sh` | macOS | Guide mode, dry. Point snapped to an element, acting click refused. Port `E2E_PORT` (default 8799), logs in `E2E_LOG` | `app/scripts/e2e_guide.sh` |
| `app/scripts/e2e_update.sh` | macOS | updater end to end: stub apps 0.2.0/0.3.0, fake GitHub on 127.0.0.1, throwaway signing key, tampered releases refused, upgrade and rollback. Writes only under `.scratch/e2e-update` | `make venv && app/scripts/e2e_update.sh` |
| `clients/linux/scripts/e2e.sh` | Linux | Xvfb, private D-Bus session, at-spi2-core, two GTK fixture windows (`clients/linux/fixtures/gtk_fixture.py`). Runs `xvfb_e2e.rs`. With `FREEDIVE_PYTHON` it also runs the full client against the brain | `make e2e-linux` |
| `freedive-windows --test e2e_windows` | Windows | fixture app (`freedive-fixture`), UIA, capture, hooks | CI `rust-windows` job, or `FREEDIVE_WINDOWS_E2E=1 cargo test -p freedive-windows --test e2e_windows -- --exact <name> --test-threads=1` |
| `scripts/check_dmg.sh` | macOS | mounts the DMG and runs the app self-test against the bundled brain | `make dmg-check` |
| `clients/windows/packaging/check-msi.ps1` | Windows (admin) | install, inspect, uninstall the MSI | CI `msi` job |
| CI `install` job | macOS | `scripts/install.sh --debug` then `make doctor` on a clean runner | CI only |

Other dev tools: `app/scripts/ui-shots.sh`, `app/scripts/draw-shots.sh` (offscreen screenshots into `.scratch/`), `app/scripts/frame_guard.py`, `app/scripts/brain_ctl.py`, `app/scripts/compare_ui.py`.

## 7. Benchmarks

| Tool | What | Run |
|---|---|---|
| `scripts/bench_speed.py` | end of speech → endpoint, feedback, pointer, first action, written answer. Offline: fixture WAVs, fake STT/planner/decider with seeded latencies, simulated FixtureApp | `make bench-speed ARGS="--runs 5 --scenario search"`, `ARGS="--replay"` |
| `scripts/bench_report.py` | renders `BENCHMARKS.md` from `benchmarks/*.json` (never edit `BENCHMARKS.md` by hand) | `make bench-report` |
| `tests/bench/everyday_requests/` | first-try success on everyday spoken requests, stub model | part of pytest |
| `app/scripts/bench_pointer.py` | AX lookup vs the Dexter pointer lane. Needs a brain with `FREEDIVE_POINTER=dexter` and a connected `freedive-client` | manual |

## 8. The CI gate

`make ci` = `ci-lint` → `ci-schema` → `ci-python` → `ci-rust` → `ci-swift` → `ci-security`. It stops at the first failure. CI runs each part as a separate job (`.github/workflows/ci.yml`). Full target list: `docs/deployment/build-and-release.md` section 1.

| Check | Gate? | Detail | Source |
|---|---|---|---|
| ruff check / ruff format --check | yes | rules `E4 E7 E9 F B PLE`, ignores `B905 E741`, line length 120, py311 | `pyproject.toml` |
| cargo fmt --check | yes | `max_width = 120` | `clients/rustfmt.toml` |
| mypy | **no, report only** | `files = ["src/freedive"]`. The count is printed. It becomes a gate when the count reaches zero | `Makefile` `ci-types`, `pyproject.toml` |
| protocol schema | yes | `tests/test_protocol_spec.py` | `Makefile` `ci-schema` |
| pytest + coverage | yes | line coverage floor **80.11%** on macOS only (measured 81.11% on 15 Dec 2026; raise the floor when coverage goes up, never lower it). Linux/Windows report without a floor | `Makefile` `COV_FLOOR` |
| clippy | yes | `-D warnings` for the host and `x86_64-pc-windows-msvc` | `Makefile` `ci-rust` |
| Rust tests | yes | whole workspace with `FREEDIVE_PYTHON`, plus release `backtracking` | `Makefile` `ci-rust` |
| Swift | yes (macOS) | no bare `@State`; `swift build`; `app/scripts/test.sh` | `Makefile` `ci-swift` |
| gitleaks | yes | full history, `--redact` | `Makefile` `ci-secrets` |
| pip-audit | yes | every exact pin, `scripts/brain-lock.txt`, `scripts/ci/requirements-tools.txt` | `Makefile` `ci-deps` |
| cargo-deny | yes | advisories, licenses, sources (`clients/deny.toml`) | `Makefile` `ci-deps` |
| actionlint, zizmor, workflow policy | yes | `scripts/ci/gate.py workflows`; `scripts/ci/test_tools.sh` checks the Make tool graph offline | `Makefile` `ci-workflows` |
| leak scan | yes | no home-folder paths or real emails in tracked files (`docs/` skipped) | `scripts/ci/gate.py leaks` |
| conflict markers | yes | all tracked text files, `docs/` included | `scripts/ci/gate.py conflicts` |
| dependency-review | yes (PRs, CI only) | high severity or disallowed license fails | `ci.yml` |
| CodeQL, Scorecard | separate workflows | `codeql.yml`, `scorecard.yml` | |

Tools come from `make tools` (`scripts/ci/tools.sh`: pinned, SHA-256-verified, into `.tools/`; macOS arm64 and Linux x86_64 only).

```
make tools        # once
make ci           # everything CI runs (Swift part skipped off macOS)
make fmt          # auto-fix formatting and safe lint fixes
```

## Unverified / open questions

- Test function counts are grep counts (`def test_` at column 0, `@Test`/`func test`, `#[test]`). Parametrized cases and class methods make the real collected counts differ.
- `tests/bench/everyday_requests/test_everyday_requests.py` and `tests/test_voice_local.py` refer to `docs/bench-everyday.md` and `docs/i18n`, which are not in this tree ("dev repo only"). I did not check whether those tests skip or fail without them.
- The parity fixtures and generated Rust tables cannot be regenerated from this tree (section 5).
- How long the suites take, and whether they pass on this copy after the rename: nothing was run.
