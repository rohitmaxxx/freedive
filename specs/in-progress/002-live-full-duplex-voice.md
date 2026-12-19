# 002: Live full-duplex voice

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (brain); driven from the macOS app and the headless `freedive-client` |
| Inventory IDs | BRN-19, BRN-20, BRN-21, PRV-03, PRV-06, MAC-05 |
| Related specs | 001-voice-push-to-talk-and-speech-to-text, 006-safety-gate-and-confirmations, 010-providers-and-model-selection, 012-brain-server-protocol-and-owner-token, 016-macos-settings-and-popover, 025-benchmarks-and-e2e-harness |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

Live mode keeps one realtime model session open that hears the microphone and watches change-gated screen frames. The model talks back and calls tools (`act`, `find`, `check`, `say`, `draw`, `task`). Tool calls become Freedive command lines and pass the same safety gate as planner lines. Targets are resolved from the accessibility tree first, then by a grounding model. Backends: Gemini Live, Gemini full duplex (Interactions API), OpenAI Realtime, Qwen (experimental, CLI only) and a fake backend for tests.

## 2. Business requirements

- BR-1: Let the user talk while the agent watches and acts, without push-to-talk turns.
- BR-2: The user can interrupt the agent by talking over it or saying a stop word.
- BR-3: Live never weakens safety: every acting tool call is gated, and raw coordinates are trusted only near a found target.
- BR-4: Live never sends voice to a company the user has not accepted, and is off while voice stays on the computer.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | `LiveAgent` connects with `LIVE_PROMPT` and tools `act`, `find`, `check`, `say`, `draw`, `task`; `task` delegates to the planner loop | `live/agent.py` (`TOOLS`) | BRN-19 |
| FR-2 | `act` takes at most 12 lines per call; an oversized call is refused before any line is sent and the refusal says how many are allowed; a redelivered oversized call never runs a prefix | `live/agent.py` (`tool_act`) | BRN-19 |
| FR-3 | Raw coordinates in `act`/`draw` are accepted only within `RAW_TOLERANCE_PX` (16 px) of a `find` result; `@ref` targets resolve to found elements; drag destinations must be grounded | `live/agent.py` | BRN-19 |
| FR-4 | `act` lines go through `Session.live_act` → safety gate → `computer.commands`; one act holds the turn until it finishes; a pending Live confirmation blocks every other action; a denied act drops queued acts and draws | `live/agent.py`, `server/session.py` | BRN-19 |
| FR-5 | `draw` draws at found targets and never acts; `check` asks the decider a predicate; `say` speaks | `live/agent.py` | BRN-19 |
| FR-6 | Frame pacing: change-gated frames at ≤ the backend's `max_fps`, faster while speaking, burst for 2 s after an act; a held frame is never sent | `live/agent.py` | BRN-19 |
| FR-7 | Interruptions: talking over the agent drops its unfinished reply at once; a discarded reply never runs or reaches the gate; a spoken stop stops the work and refuses late tool calls; a request that starts with "stop" is not a stop | `live/agent.py`, `live/interactions.py` | BRN-19, BRN-21 |
| FR-8 | Target resolver: accessibility tree first (`ax.query`, element tables), then the grounding model `grounder` (default `gemini-computer-use:gemini-3.5-flash-lite`, `""` = AX only); retries when a changed frame arrives | `live/resolve.py` | BRN-20 |
| FR-9 | Backends via `make_backend`: `gemini-live:` (default `gemini-live-1`), `gemini-duplex:` (`gemini-live-duplex-1`, full duplex), `openai-realtime:`, `qwen:` (experimental, CLI only), `fake:`; unknown vendor raises | `live/__init__.py` | BRN-21 |
| FR-10 | Same-company fallbacks only (`FALLBACKS`); `live.start` reports the first reason when every model fails; a non-owner client gets only fallbacks allowed by `egress.check` | `live/__init__.py`, `server/session.py` | BRN-21 |
| FR-11 | `openai-realtime:` / `realtime:` provider over WebSocket: session update carries tools and server VAD; dispatches only completed function calls | `providers/openai_realtime.py`, `live/openai.py` | PRV-03 |
| FR-12 | `gemini-live:` provider: audio and frames in, 1 fps frame cap, audio resampled to 16 kHz, context compression, session resumption on GoAway and socket drop, setup timeout closes the socket | `providers/gemini_live.py`, `live/gemini.py` | PRV-06 |
| FR-13 | Live is refused while voice stays local (`voice_stays_local`), naming the switch or speech model in use | `server/session.py` (`live_start`) | BRN-19 |
| FR-14 | Model voice (`voice_out`, kind 3) reaches the client only when `live.start.speak` is true | `server/session.py` | BRN-19 |
| FR-15 | Mac popover "Live" switch calls `setLive(_:)`: refused while voice stays local, asks consent for the Live provider's company, opens the mic continuously; turns off when the brain fails to start on reconnect | `app/Sources/FreediveApp/PopoverView.swift`, `FreediveApp/AppState.swift` | MAC-05 |

## 4. Non-functional requirements

| Item | Requirement |
|---|---|
| Rate limits | Frame rates stay within each API's limit (`burst_rates_stay_within_each_api`); Gemini Live 1 fps cap |
| Audio | PCM16 24 kHz mono on the wire (`live.state.audio_rate` 24000); resampled to 16 kHz for Gemini |
| Frames | Large frames scaled to 1280 px for the duplex backend |
| Stop latency | `stop` does not wait long for a stalled tool reply and never leaves the session busy |
| Proxy | Uses the system SOCKS proxy; a loopback base URL never goes through it |
| Offline tests | Fake backend and scripted server events; no realtime network calls in the suite |

## 5. User journeys

1. Mac: popover → switch "Live" on → disclosure for Gemini if not yet accepted → subtitle "provider · N fps" → speak "open the downloads folder" → model calls `find` then `act` → gate → client acts → spoken reply.
2. Interrupt: while the agent speaks, the user talks → agent voice stops at once; user says "stop" → work stops.
3. Local voice on: switch Live → refused; notice names "Voice stays on this Mac" or the speech model.
4. Failure: the Live model is not served → brain tries `gemini-live:gemini-4-live` → if all fail, `live.state {on:false, error}` with the first reason.

## 6. UI requirements

- Popover switch labelled "Live"; subtitle "Talk while it watches and acts", or `liveDetail` ("provider · N fps") when on.
- `CompanionNotice.liveRefused` when voice is local; notices "Microphone stopped: Live is off", "No brain to talk to: Live is off".
- Speech bubble shows Live transcripts.
- No UI chooses the Live provider (`liveProvider` UserDefaults key, default `gemini-live:gemini-live-1`).

## 7. API requirements

- Client → brain: `live.start {provider, speak}`, `live.stop`; audio as binary kind 2 goes straight to the Live backend while Live is on; `ax.result` for `ax.query`.
- Brain → client: `live.state {on, provider, fps, audio_rate, error}`, `live.transcript {role, text, final}`, `live.activity {who, active, interrupted}`, `ax.query {query_id, app}`, binary kind 3 `voice_out`.
- Capability `live` in `session.create.capabilities`.
- Config: `live_provider`, `grounder`; keys `GEMINI_API_KEY`, `OPENAI_API_KEY`, `DASHSCOPE_API_KEY`.
- CLI: `freedive bench live --live-provider SPEC` (see 025).

## 8. Data requirements

- `state.live` is not persisted in the Mac app; `liveProvider` key persisted.
- Duplex interactions are created unstored; cumulative usage converted to deltas for cost reporting.
- Transcripts are not written to disk by the brain except in the opt-in session JSONL (`--runs-dir`).

## 9. Security requirements

- SEC-1: Every `act` line passes the safety gate; denied acts drop queued work.
- SEC-2: Raw coordinates outside 16 px of a found target are rejected.
- SEC-3: Owner session may pick any Live provider; others must pass `egress.check("live provider", ...)`.
- SEC-4: Errors never include the key or proxy passwords (`redact`).
- SEC-5: Live refused while voice stays local.

## 10. Acceptance criteria

| ID | Criterion | Covers FR |
|---|---|---|
| AC-1 | The Live agent runs end to end with the fake backend: tools dispatch to the session | FR-1 |
| AC-2 | The act limit is 12, the model is told; an oversized act is refused before any line and never runs a prefix | FR-2 |
| AC-3 | `act` rejects raw coordinates and unknown refs; drag rejects ungrounded destinations | FR-3 |
| AC-4 | A Live act blocks another turn until it finishes; a pending Live confirmation blocks other actions; a denied act drops queued acts and draws | FR-4 |
| AC-5 | The `draw` tool draws at found targets and never acts | FR-5 |
| AC-6 | Changed frames burst for 2 s after an act; a held frame is never sent; burst rates stay within each API | FR-6 |
| AC-7 | Talking over the agent drops its voice; a discarded reply never reaches the gate; a spoken stop refuses late tool calls; a request starting with "stop" is not a stop | FR-7 |
| AC-8 | The resolver uses AX first and the grounder follows the provider coordinate space; it retries on a changed frame | FR-8 |
| AC-9 | `make_backend` builds every spec; the default Live model is `gemini-live-1`; the duplex backend needs a key | FR-9 |
| AC-10 | Fallbacks stay with the same company; the first reason is reported when all fail; a non-owner client gets only allowed fallbacks | FR-10 |
| AC-11 | OpenAI Realtime session update has tools and VAD; only completed function calls dispatch | FR-11 |
| AC-12 | Gemini Live: setup payload, 1 fps cap, resumption on GoAway and socket drop, setup timeout raises a provider error | FR-12 |
| AC-13 | Live is refused while voice stays local and names the cause | FR-13 |
| AC-14 | Live voice reaches the client only when it asked for it | FR-14 |
| AC-15 | Mac: refusal names the switch or speech model; Live turns off when the brain fails to start on reconnect; `live.start` asks for voice only when told | FR-15 |
| AC-16 | A real Gemini Live, Gemini duplex and OpenAI Realtime session connects with a real key, hears speech, sees frames and completes one gated `act` | FR-9, FR-11, FR-12 |
| AC-17 | On a real Mac, the popover Live switch opens the microphone continuously and a spoken request is acted on through the overlay client | FR-15 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_live.py | `test_live_agent_end_to_end_with_fake_backend` | Python |
| AC-2 | tests/test_live_act_limit.py | `test_the_limit_is_twelve_and_the_model_is_told`, `test_oversized_act_is_refused_before_any_line_is_sent`, `test_redelivered_oversized_call_never_runs_a_prefix` | Python |
| AC-3 | tests/test_live.py; tests/test_live_agent_refs.py | `test_act_rejects_raw_coordinates_and_unknown_refs`; `test_drag_rejects_ungrounded_destination_coordinates`, `test_drag_resolves_both_target_refs` | Python |
| AC-4 | tests/test_live.py | `test_live_act_blocks_another_turn_until_it_finishes`, `test_a_pending_live_confirmation_blocks_every_other_action_and_stop_clears_it`, `test_a_denied_live_act_drops_the_acts_and_draws_queued_behind_it` | Python |
| AC-5 | tests/test_live.py | `test_draw_tool_draws_at_found_targets_and_never_acts` | Python |
| AC-6 | tests/test_live_burst.py; tests/test_live.py | `test_changed_frames_burst_for_two_seconds_after_an_act`, `test_a_held_frame_is_never_sent_even_in_the_burst`, `test_burst_rates_stay_within_each_api`; `test_frame_pacing_fast_when_speaking_slow_when_idle` | Python |
| AC-7 | tests/test_live_duplex.py; tests/test_live.py | `test_duplex_talking_over_the_agent_drops_its_voice_at_once`, `test_duplex_spoken_stop_stops_the_work_and_refuses_late_tool_calls`, `test_duplex_a_request_that_starts_with_stop_is_not_a_stop`; `test_live_discarded_reply_never_runs_or_reaches_the_gate` | Python |
| AC-8 | tests/test_live.py; tests/test_live_burst.py | `test_match_ax_targets_and_ordinals`, `test_live_ax_poll_still_finds_a_target_missing_from_the_table`, `test_grounder_follows_the_provider_coordinate_space`; `test_resolver_retries_when_a_changed_frame_arrives` | Python |
| AC-9 | tests/test_live.py; tests/test_live_duplex.py | `test_make_backend_specs`; `test_default_live_model_is_gemini_live_1`, `test_make_backend_builds_the_duplex_backend_and_needs_a_key` | Python |
| AC-10 | tests/test_live_duplex.py | `test_fallbacks_stay_with_the_same_company`, `test_live_start_reports_the_first_reason_when_every_model_fails`, `test_a_client_other_than_the_app_gets_only_allowed_fallbacks` | Python |
| AC-11 | tests/test_live.py | `test_openai_session_update_has_tools_and_vad`, `test_openai_dispatches_only_completed_function_calls` | Python |
| AC-12 | tests/test_gemini_providers.py | `test_live_ws_url_and_setup_payload`, `test_live_frame_rate_cap_allows_after_one_second`, `test_live_session_resumption_on_goaway_and_socket_drop`, `test_live_setup_timeout_closes_socket_and_raises_provider_error` | Python |
| AC-13 | tests/test_voice_local.py | `test_live_mode_is_refused_while_voice_stays_on_the_mac`, `test_live_refusal_names_the_speech_model_in_use` | Python |
| AC-14 | tests/test_live.py | `test_live_voice_reaches_the_client_only_when_it_asked_for_it` | Python |
| AC-15 | app/Tests/FreediveAppTests/LiveRefusedTests.swift; app/Tests/FreediveAppTests/LiveReconnectFailureTests.swift; app/Tests/FreediveCoreTests/LiveProtocolTests.swift | `theSwitchIsNamedWhenItIsOn`, `aSpeechModelIsNamedInsteadOfTheSwitch`; `liveTurnsOffWhenTheBrainFailsToStartOnReconnect`; `liveStartAsksForVoiceOnlyWhenTold`, `defaultIsGeminiLive1AndDuplexIsAChoice` | Swift |
| AC-16 | none (needs real keys and network) | none | manual |
| AC-17 | none (needs a real Mac, microphone and key); `freedive bench live` (025) can exercise it | none | manual |

## 12. Implementation status

- Status: In progress. Shipped; brain behaviour is covered with fake backends. AC-1 to AC-15 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: BRN-19, BRN-20, BRN-21, PRV-03, PRV-06, MAC-05.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-16 | Needs real Gemini and OpenAI keys and live realtime sessions; the suite is offline by rule | A manual run with `freedive bench live --live-provider gemini-live:gemini-live-1` (and `gemini-duplex:`, `openai-realtime:`) on a Mac with keys |
| AC-17 | Needs real hardware (microphone, Screen Recording, Accessibility) and a Live key | Manual check on a signed Freedive.app build |

- Known gaps (not ACs): no UI chooses the Live provider (`liveProvider` has no control); `qwen:` is experimental and refused by the app (`appNeverStartsTheQwenStubOrTheFake`).
