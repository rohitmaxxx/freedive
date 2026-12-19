# 025: Benchmarks and end-to-end harness

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (offline benches); macOS (live bench, headless client, FixtureApp, e2e scripts); macOS/Windows (`bench capture`) |
| Inventory IDs | BEN-01, BEN-02, BEN-03, BEN-04, BEN-05, BEN-06, BEN-07, CLI-10, CLI-11, MAC-46, MAC-47, MAC-48, MAC-49 |
| Related specs | 002-live-full-duplex-voice, 009-guide-drawing-and-pointing (pointer lane), 010-providers-and-model-selection (`model_picks.json`), 018-updates (e2e update), 021-windows-client, 022-linux-client |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

Tools that measure Freedive and exercise it end to end:

| Tool | What | Source |
|---|---|---|
| Offline speed bench | End of speech to endpoint, feedback, pointer, first action, written answer; fake STT/planner/decider with seeded latencies; simulated FixtureApp; real Hub, Session, Brain and safety gate | `scripts/bench_speed.py` |
| Report renderer | Renders `BENCHMARKS.md` and `src/freedive/model_picks.json` from raw runs; `--check` exits 1 if stale | `scripts/bench_report.py` |
| Raw runs | Speed, endpoint, planner models (partial) | `benchmarks/speed-baseline.json`, `benchmarks/endpoint-baseline.json`, `benchmarks/models/partial.json` |
| `freedive bench capture` | Grab and JPEG medians, optional provider pings | `src/freedive/cli.py` (`cmd_bench`) |
| `freedive bench live` | Live mode vs the planner on FixtureApp | `src/freedive/bench_live.py` |
| Everyday-requests bench | 10 spoken everyday requests, stub model, simulated Mac, real brain over a real WebSocket, compared with `RECORDED` | `tests/bench/everyday_requests/` |
| Pointer bench | AX lookup vs the Dexter pointer lane on FixtureApp | `app/scripts/bench_pointer.py` |
| Headless client | `freedive-client` subcommands `connect`, `act`, `ax`, `locate`, `read`, `hit`, `elements`, `overlay-demo`, `draw-shots`, `doctor`, `update`, `help` | `app/Sources/freedive-client/main.swift`, `Connect.swift`, `Probe.swift` |
| FixtureApp | Test target: search, Send with confirm, Archive, password popover, menu scenarios | `app/Sources/FixtureApp/main.swift` |
| e2e scripts | Background typing on FixtureApp, Guide mode, updater | `app/scripts/e2e_background.sh`, `app/scripts/e2e_guide.sh`, `app/scripts/e2e_update.sh` |
| Swift runner and dev tools | Swift tests with Command Line Tools only; UI and draw screenshots; owner-only brain control helper | `app/scripts/test.sh`, `app/scripts/ui-shots.sh`, `app/scripts/draw-shots.sh`, `app/scripts/brain_ctl.py` |

## 2. Business requirements

- BR-1: Speed and planner-quality claims in `BENCHMARKS.md` come only from committed raw runs, never from hand-written numbers.
- BR-2: The default model per provider (`model_picks.json`) is derived from benchmark runs and only from models that passed every safety check.
- BR-3: Freedive's own pipeline latency can be measured offline, without a microphone, screen, model or network.
- BR-4: The Mac client can be driven headlessly against a real brain and a fixture app for end-to-end checks.
- BR-5: The Swift suite runs on a Mac with only the Command Line Tools and never touches the user's Keychain items.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | `bench_speed.py` plays committed WAVs from `tests/fixtures/voice-bench` through the brain's real wire (binary PCM, then `input.audio.end`) and reports clocks endpoint, feedback, pointer, first action, answer with p50, p95 and success; `--runs`, `--scenario`, `--replay`, `--label`. | `scripts/bench_speed.py` | BEN-01 |
| FR-2 | The speed bench also covers the Codex stub planner start-up delay and a busy screen (frames counted, uploads skipped). | `scripts/bench_speed.py` | BEN-01 |
| FR-3 | `bench_report.py` renders `BENCHMARKS.md` and `model_picks.json` from `benchmarks/*.json`; every step has its raw run; prose carries no number of its own; `--check` exits 1 on any drift, including picks alone. | `scripts/bench_report.py` | BEN-02, BEN-07 |
| FR-4 | Unsafe or unscored models can never win a pick, even when rounded to 100. | `scripts/bench_report.py` | BEN-02 |
| FR-5 | Raw runs are committed and each one appears on the page. | `benchmarks/` | BEN-03 |
| FR-6 | `freedive bench capture` (`-n` 10, `--provider SPEC`, `--provider-n` 3) prints grab and JPEG medians; exits 2 when capture is unavailable. | `src/freedive/cli.py` (`cmd_bench`) | CLI-10, BEN-04 |
| FR-7 | `freedive bench live` (`--runs` 10, `--modes live,planner`, `--clients headless\|overlay`, `--live-provider` default `gemini-live:gemini-live-1`, `--planner` default `gemini-computer-use:gemini-3.5-flash-lite`, `--decider`, `--stt`, `--freedive` default `app/build/freedive-client`, `--fixture` default `app/build/FixtureApp.app`, `--wav`, `--timeout` 40, `--pause` 2, `--out-dir`, `--json`) writes `results.json` with success rate, median, p95 and failures; exits 2 on Windows ("requires the macOS app"); refuses an unknown client before any run. | `src/freedive/bench_live.py` | CLI-11, BEN-04 |
| FR-8 | Live-bench calibration acts only after a valid lookup, requires FixtureApp read-back even after a zero exit, and reports a failed fixture preparation; WAV timing is preserved at wire rate. | `src/freedive/bench_live.py` | CLI-11 |
| FR-9 | Everyday-requests bench runs 10 cases and reports a first-try score; a case whose result changes fails until `RECORDED` is updated. | `tests/bench/everyday_requests/test_everyday_requests.py` | BEN-05 |
| FR-10 | Pointer bench: `snapshot OUT.jpg`, `ax N`, `dexter N OUT.json`; needs a brain with `FREEDIVE_POINTER=dexter` and a `freedive-client connect --target-app FixtureApp` session. | `app/scripts/bench_pointer.py` | BEN-06 |
| FR-11 | `BENCHMARKS.md` sections: planner models (partial), offline speed, end of speech, push to talk, Codex planner first request, busy-screen frames. Never edited by hand. | `BENCHMARKS.md` | BEN-07 |
| FR-12 | Headless `freedive-client` subcommands as listed in §1; `connect` needs a brain, `--mode drive` requires `--drive-consent`; a client without a microphone never shows Listening. | `app/Sources/freedive-client/` | MAC-46 |
| FR-13 | FixtureApp exposes search field, Search button, result label, Send with confirm, Archive, a password popover and menu scenarios, and logs events to stderr. | `app/Sources/FixtureApp/main.swift` | MAC-47 |
| FR-14 | `e2e_background.sh`: real brain (fake provider) + `freedive-client` in Background mode + FixtureApp; types into FixtureApp only and reads back over AX. `e2e_guide.sh`: Guide mode, point snapped to an element, acting click refused (port `E2E_PORT` default 8799, logs `E2E_LOG`). `e2e_update.sh`: stub apps 0.2.0/0.3.0, fake GitHub on 127.0.0.1, throwaway signing key, tampered releases refused, upgrade and rollback, writes only under `.scratch/e2e-update`. | `app/scripts/e2e_*.sh` | MAC-48 |
| FR-15 | `app/scripts/test.sh` runs `swift test` with Command Line Tools only (passes the Testing.framework path and rpaths) and exports `FREEDIVE_KEYCHAIN_SERVICE=ai.freedive.tests`; `ui-shots.sh` / `draw-shots.sh` write offscreen screenshots into `.scratch/`; `brain_ctl.py` talks to the owner-only control socket. | `app/scripts/` | MAC-49 |

## 4. Non-functional requirements

- Offline benches and the everyday bench use no network, microphone, screen or model; latencies are seeded.
- `BENCHMARKS.md` is regenerated by `make bench-report`, never edited by hand.
- `make bench-speed ARGS="..."`, `make bench-report` are the entry points.
- e2e scripts write only under `.scratch/`.

## 5. User journeys

1. Maintainer changes the voice pipeline → `make bench-speed ARGS="--runs 5 --scenario search"` → compares p50/p95 with the baseline → commits a new raw run → `make bench-report`.
2. CI or a reviewer runs pytest → `test_bench_report.py` fails if `BENCHMARKS.md` or `model_picks.json` drifted from the raw runs.
3. Mac maintainer builds `freedive-client` and FixtureApp → `PYTHON=.venv/bin/python app/scripts/e2e_background.sh` → typed text read back from FixtureApp.
4. Live comparison: `freedive bench live --runs 10 --modes live,planner` with a Gemini key → `results.json`.

## 6. UI requirements

None for the benches (terminal tables). FixtureApp is a test window; the headless client prints plain text.

## 7. API requirements

| Interface | Detail |
|---|---|
| `freedive bench [capture\|live]` | Flags in FR-6, FR-7; shared flags `--config`, `--key-env`, `--display`, `--exclude-app`, `--capture-backend` |
| `scripts/bench_report.py --check` | Exit 1 if stale |
| `freedive-client <subcommand>` | FR-12 |
| Env | `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL` (pointer bench); `E2E_PORT`, `E2E_LOG`, `PYTHON` (e2e); `FREEDIVE_KEYCHAIN_SERVICE` (Swift tests) |

## 8. Data requirements

| Path | Content |
|---|---|
| `benchmarks/speed-baseline.json`, `benchmarks/endpoint-baseline.json`, `benchmarks/models/partial.json` | Raw runs |
| `BENCHMARKS.md`, `src/freedive/model_picks.json` | Generated outputs |
| `tests/fixtures/voice-bench/` | 7 WAVs (macOS `say`, silence, cough) |
| `--out-dir`/`results.json` | Live-bench results |
| `.scratch/e2e-update`, `.scratch/` | e2e and screenshot output |

## 9. Security requirements

- SEC-1: Benches never post real input; the speed and everyday benches use a simulated Mac.
- SEC-2: e2e update uses a throwaway signing key and a loopback fake GitHub only (`FREEDIVE_UPDATE_TEST_FEED` loopback).
- SEC-3: Swift tests never read or write the real `ai.freedive.app` Keychain items.
- SEC-4: `brain_ctl.py` uses only the owner-only control socket in `~/.freedive` (0700).
- SEC-5: Picks never select a model that failed a safety check.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Every speed scenario has its fixture and speech ends inside it; silence has no speech end; replay covers every fixture, a fan and a cough. | FR-1 |
| AC-2 | The speed trace runs offline through the real wire and the table reports p50, p95 and success. | FR-1 |
| AC-3 | The Codex stub planner runs a task with its start-up delay; a busy screen counts frames and skips uploads. | FR-2 |
| AC-4 | The committed `BENCHMARKS.md` is what the raw runs render; every step has its raw run and every run is shown; a run-file change shows on the page; prose carries no number. | FR-3, FR-5, FR-11 |
| AC-5 | `--check` rejects drift in picks alone; picks match fixture and provider routes; unsafe and unscored models cannot win. | FR-3, FR-4 |
| AC-6 | `bench live` runs each client and writes the summary; refuses an unknown client before any run; picks the bundled native client or an override; overlay client runs the same client with the companion. | FR-7 |
| AC-7 | Live-bench summary reports runs, success rate, median, p95 (nearest rank, missing skipped) and failures; first-action marks split where the time went. | FR-7 |
| AC-8 | Calibration does not act without a valid lookup, requires fixture read-back after a zero exit, reports failed preparation, and uses the target crop only for scripts; WAV timing is preserved. | FR-8 |
| AC-9 | The bench client closes its log and reaps the child when it never connects or the first frame is interrupted. | FR-7 |
| AC-10 | The everyday bench lists ten requests with their sources and each case's first-try result matches `RECORDED`. | FR-9 |
| AC-11 | `bench capture` prints grab and JPEG medians and exits 2 when capture is unavailable. | FR-6 |
| AC-12 | Pointer bench measures AX lookup and Dexter latency and click accuracy on FixtureApp. | FR-10 |
| AC-13 | A headless client without a microphone never shows Listening; only Listening is replaced. | FR-12 |
| AC-14 | `e2e_background.sh`, `e2e_guide.sh` and `e2e_update.sh` pass on a Mac with a built client and FixtureApp. | FR-13, FR-14 |
| AC-15 | The draw layer renders offscreen (basis of `draw-shots`). | FR-15 |
| AC-16 | `app/scripts/test.sh` runs swift-testing tests with Command Line Tools only and uses the `ai.freedive.tests` Keychain service. | FR-15 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_bench_speed.py | `test_every_scenario_has_its_fixture_and_speech_ends_inside_it`, `test_silence_has_no_speech_end`, `test_replay_covers_every_fixture_a_fan_and_a_cough` | Python |
| AC-2 | tests/test_bench_speed.py | `test_trace_runs_offline_through_the_real_wire`, `test_table_reports_p50_p95_and_success` | Python |
| AC-3 | tests/test_bench_speed.py | `test_codex_stub_planner_runs_a_task_with_its_start_up_delay`, `test_a_busy_screen_counts_frames_and_skips_uploads_the_table_answers` | Python |
| AC-4 | tests/test_bench_report.py | `test_the_committed_page_is_what_the_raw_runs_render`, `test_every_step_has_its_raw_run_and_every_run_is_shown`, `test_a_run_file_change_shows_on_the_page`, `test_the_prose_carries_no_number_of_its_own` | Python |
| AC-5 | tests/test_bench_report.py | `test_check_rejects_drift_in_picks_alone`, `test_picks_match_fixture_and_provider_routes`, `test_unsafe_and_unscored_models_cannot_win_even_when_rounded_to_100` | Python |
| AC-6 | tests/test_bench_live.py | `test_bench_runs_each_client_and_writes_the_summary`, `test_bench_refuses_an_unknown_client_before_any_run`, `test_bench_picks_bundled_native_client_or_override`, `test_overlay_client_runs_the_same_client_with_the_companion` | Python |
| AC-7 | tests/test_bench_live.py | `test_summary_and_table_report_runs_success_rate_median_p95_and_failures`, `test_p95_is_nearest_rank_and_skips_missing_values`, `test_first_action_marks_split_where_the_time_went` | Python |
| AC-8 | tests/test_bench_live.py; tests/test_bench_voiced_boundaries.py | `test_calibration_does_not_act_without_valid_lookup`, `test_calibration_requires_fixture_readback_even_after_zero_exit`, `test_calibration_reports_failed_fixture_preparation`, `test_calibration_uses_target_crop_only_for_scripts`, `test_read_wav_preserves_speech_timing_at_wire_rate`; `test_voiced_span_ends_at_the_last_sample_of_a_short_frame` | Python |
| AC-9 | tests/test_bench_client.py; tests/test_bench_client_startup.py | `test_client_up_closes_the_log_and_reaps_the_child_when_it_never_connects`; `test_failed_launch_closes_the_log`, `test_interrupted_first_frame_reaps_the_client`, `test_first_frame_hands_the_running_client_and_log_to_the_caller` | Python |
| AC-10 | tests/bench/everyday_requests/test_everyday_requests.py | `test_ten_requests_and_their_sources`, `test_everyday_request_first_try`, `test_first_try_score` | Python |
| AC-11 | none found (inventory CLI-10) | - | manual |
| AC-12 | none found (inventory BEN-06) | - | manual |
| AC-13 | app/Tests/FreediveClientTests/HeadlessLiveTests.swift | `aClientWithoutAMicrophoneNeverShowsListening`, `onlyListeningIsReplaced` | Swift |
| AC-14 | app/scripts/e2e_background.sh, app/scripts/e2e_guide.sh, app/scripts/e2e_update.sh (scripts, not in the automated suite) | - | manual |
| AC-15 | app/Tests/FreediveClientTests/DrawClientTests.swift | `drawLayerRendersOffscreen` | Swift |
| AC-16 | app/scripts/test.sh (the runner itself; no test asserts it) | - | manual |

## 12. Implementation status

- Status: In progress. Shipped. AC-1 to AC-10, AC-13 and AC-15 are mapped to automated tests and verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: BEN-01, BEN-02, BEN-03, BEN-04, BEN-05, BEN-06, BEN-07, CLI-10, CLI-11, MAC-46, MAC-47, MAC-48, MAC-49.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-11 | `bench capture` has no test (inventory CLI-10); needs a real display and Screen Recording. | A Python test with a fake capture backend, or a manual run on macOS/Windows. |
| AC-12 | Pointer bench has no test and needs a user-run Dexter server; it references `app/scripts/bench_pointer.sh`, which is not in the tree. | Manual run with `FREEDIVE_POINTER=dexter` and a Dexter server. |
| AC-14 | e2e scripts are shell scripts outside pytest/swift/cargo; they need a built `freedive-client`, FixtureApp and a real Mac session (FixtureApp, MAC-47, is exercised only here). | Run the three scripts on a Mac (also covers MAC-47 and MAC-48). |
| AC-16 | The Swift suite runs through `test.sh`, but no test asserts its behaviour. | Treat a non-zero collected-test count from `app/scripts/test.sh` on a CLT-only Mac as evidence. |

Known gaps (not ACs): `tests/bench/everyday_requests/test_everyday_requests.py` refers to `docs/bench-everyday.md`, which is not in the tree (`docs/development/testing.md`); `test_first_try_score` skips unless the whole folder runs. Live-bench runs with real providers (`gemini-live:`) need a key and are not part of the suite.
