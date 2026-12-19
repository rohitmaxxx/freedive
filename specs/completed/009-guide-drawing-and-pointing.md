# 009: Guide mode, drawing and pointing

| Field | Value |
|---|---|
| Status | Completed |
| Platforms | All (brain); drawing overlay on macOS; Rust clients get v1 lines only (`draw` capability is a TODO there) |
| Inventory IDs | BRN-09, BRN-22, MOD-04, MAC-26 |
| Related specs | 004-planner-line-protocol-and-command-vocabulary, 008-input-modes, 017-companion-overlay, 013-mcp-server |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

Guide mode explains, points and draws; the user does the clicking and every acting line is refused, by the brain and again by the client. The model draws with a dedicated grammar (`point`, `circle`, `arrow`, `highlight`, `box`, `ellipse`, `line`, `stroke`, `step`, `label`, `card`, `text`, `pen`, `marker`, `erase`, `answer`, `clear`, `ink` prefix), anchored to screen points or to elements of the turn's table, under per-turn and per-window budgets. The macOS client renders drawings on a click-through overlay that follows windows, avoids password fields and clears on Esc. Separately, the pointer lane hands a `point "instruction"` line to a user-run Dexter-1 server whose returned gestures pass the safety gate.

## 2. Business requirements

- BR-1: Users who want to learn or stay in control can be shown where to click without the agent acting.
- BR-2: Drawings must never post input and never cover or ask for secrets.
- BR-3: A stuck model must not flood the screen with drawings.
- BR-4: Users with a local grounding server can use it for precise pointing without weakening safety.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Guide allows only `GUIDE_VERBS` (`say`, `done`, `note`, `task`, `wait`, `inspect`, `point`, every draw verb); every other verb, including `open` and instant commands, is refused in code by the brain (`WireSink`) and by the client (`Command.isGuideSafe`); confirmations-off cannot let Guide act. | `src/freedive/commands.py` (`GUIDE_VERBS`, `SHOW_VERBS`), `src/freedive/server/dispatch.py`, `app/Sources/FreediveCore/Commands.swift` | MOD-04 |
| FR-2 | Guide is available only when the client offers it in `modes`; the planner prompt switches to the Guide prompt; an `inspect` gets another turn and the written answer ends the run; a turn of only refused lines gets another turn. | `src/freedive/brain/prompt.py`, `src/freedive/server/session.py` | MOD-04 |
| FR-3 | `point X Y "label"` / `point #N` snaps to the smallest element under it; element-anchored shapes (`box`, `highlight`, `circle`, `ellipse`, `arrow`, `step`, `label`, `card`, `answer` with `#N`) need the turn's table. | `src/freedive/draw.py` (`ELEMENT_SHAPES`), `src/freedive/commands.py` | BRN-09 |
| FR-4 | Draw grammar: shapes `box highlight circle ellipse line arrow stroke step label card text pen marker erase answer` plus `clear`; aliases (`rect`, `oval`, `polyline`, `highlighter`, `badge`, `eraser`, `callout`); `ink` prefix; 0–1000 grid lines scaled like clicks; limits `MAX_LABEL`/`MAX_TEXT` 120, `MAX_CARD` 600, `MAX_ANSWER` 4000, `MAX_STROKE_POINTS` 48, `MAX_INK_MOVES` 64; colours must be visible (`MIN_ALPHA`) and system marks refused; drawn words never ask for a secret; links in cards/answers become plain text. | `src/freedive/draw.py` | BRN-09 |
| FR-5 | `DrawBudget`: at most 12 draw lines per turn, 24 per 10 s window, 8 kept drawings, 2 answer cards per turn; over-limit lines never reach the client and do not stop the run; dismissed or refused drawings free their slots. | `src/freedive/draw.py` (`DrawBudget`) | BRN-09 |
| FR-6 | Capability gating: clients with `draw` get the full grammar; others only `point` and the v1 shapes; `draw.visible` makes the client's frames include its drawings; prompts offer drawing only to clients that draw. | `src/freedive/draw.py`, `src/freedive/server/session.py` | BRN-09 |
| FR-7 | `draw.event {kind: cleared\|dismissed\|moved\|paused\|resumed, ids, by}` becomes one feedback line for the planner; repeated feedback is dropped; bad events are refused. | `src/freedive/draw.py` (`EVENT_KINDS`), `src/freedive/server/session.py` | BRN-09 |
| FR-8 | Mouse drawing in acting modes is a separate path (`drag` / `hold mouse` … `release mouse`) capped at 6 strokes and 40 held points per turn; no signature is offered as a place to draw; Guide gets neither. | `src/freedive/commands.py` (`MAX_STROKES_PER_TURN`, `MAX_STROKE_POINTS`), `src/freedive/brain/prompt.py` | BRN-09 |
| FR-9 | macOS draw overlay: renders shapes, steps, notes, pen/marker ink and the answer card (**Copy**, **✕**, a click dismisses); drawings follow their window, stay on their display, cover each display, and are never drawn over password fields (`draw_secure_field`); left-click on the outline dismisses, inside stays click-through; right-click menu "Erase this drawing", "Erase drawings in this window"; Esc once clears all and the brain hears it; "Let Freedive draw on my screen" off refuses with `draw_paused`; too many on screen pushes out the oldest not kept (`draw_limit`); drawn words carry the Freedive mark; offscreen draw shots render. | `app/Sources/FreediveClient/UI/DrawOverlay.swift`, `app/Sources/FreediveClient/UI/DrawLayer.swift`, `app/Sources/FreediveCore/Draw.swift` | MAC-26 |
| FR-10 | Draw lines run in every mode and post nothing; drawings are in frames by default and hidden from every frame when "Let the model see its drawings" is off. | `app/Sources/FreediveCore/Draw.swift`, `app/Sources/FreediveClient/Capture.swift` | MAC-26 |
| FR-11 | Pointer lane: `point "instruction"` (max 200 chars) goes to a Dexter-1 server (`--pointer dexter` or `dexter:ws://host:port/ws`, `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL`, optional `FREEDIVE_DEXTER_KEY`); masked frames stream to it; returned click, double, drag and scroll gestures become Freedive lines that pass the gate; small moves accumulate, jitter is dropped; a denied or failed line stops the pointer; dry-run stops after the first press; repeated presses stop at a limit; built only for a client with a target app. | `src/freedive/point/__init__.py`, `src/freedive/point/dexter.py`, `src/freedive/point/gestures.py`, `src/freedive/point/wire.py` | BRN-22 |
| FR-12 | Pointer transport: `wss://` or loopback only unless `FREEDIVE_DEXTER_ALLOW_CLEARTEXT=1`; URL errors never print a secret; remote servers go through the system proxy; a bad proxy fails cleanly; an unreachable server is an error, not a crash; a `point` line without a pointer lane feeds back and runs nothing; pointer lines cannot nest a `point`. | `src/freedive/point/__init__.py` | BRN-22 |

## 4. Non-functional requirements

- Dexter timeouts: warm-up 240 s, step 10 s, open 10 s; JPEG quality 50.
- Draw window budget 24 lines per 10 s.
- All tests offline (fake Dexter server, synthetic frames); `GuideEndToEndTests` runs only with `FREEDIVE_E2E_GUIDE=1` and is not counted here.

## 5. User journeys

1. User switches to Guide and asks "where do I search?": the model writes `point #12 "Search"`; an arrow and label appear at the search field; nothing is clicked.
2. The model tries `click 300 200` in Guide: the brain refuses it; even if sent, the Mac client refuses it.
3. User presses Esc once: all drawings clear; the brain gets `draw.event {kind: "cleared", by: "user"}`.
4. Brain runs with `--pointer dexter`; the model writes `point "the blue Save button"`; Dexter returns a click; the gate allows it; the click runs in Background.

## 6. UI requirements

- Overlay drawings, answer card with **Copy** and **✕**, context menu "Erase this drawing" / "Erase drawings in this window".
- Settings > General: "Let Freedive draw on my screen" (`drawingOn`), "Let the model see its drawings" (`drawingsVisible`, full screen only, reconnects), "Pointer speed" (spec 016).
- Mode note for Guide (spec 008).

## 7. API requirements

- Capabilities `draw`, `draw.visible`; events `ink.draw` (v1 shapes), `computer.commands` draw lines, `draw.event`.
- Client errors `draw_limit`, `draw_secure_field`, `draw_paused`.
- CLI `serve --pointer LANE`; env `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL`, `FREEDIVE_DEXTER_KEY`, `FREEDIVE_DEXTER_ALLOW_CLEARTEXT`, `FREEDIVE_POINTER_GUARD_BOX`; `serve` exits 2 on an invalid pointer lane.
- MCP `freedive_point {instruction}` (spec 013).

## 8. Data requirements

- UserDefaults `drawingOn` (true), `drawingsVisible` (true), `cursorSpeed`.
- Drawings are in memory only; kept slots tracked per session.

## 9. Security requirements

- SEC-1: Guide never posts input (brain and client both refuse).
- SEC-2: Drawings never over password fields; drawn words never ask for secrets; no live links.
- SEC-3: Pointer gestures pass the same gate as model lines; frames to Dexter are masked; cleartext to remote hosts needs explicit opt-in.
- SEC-4: `FREEDIVE_DEXTER_KEY` never appears in errors.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Guide verbs are exactly the showing ones; every acting command, instant command and `open` is refused in Guide, even with confirmations off. | FR-1 |
| AC-2 | The wire sink refuses acting lines in Guide without the brain; the Mac client refuses a click line from the wire and never opens an app in Guide. | FR-1 |
| AC-3 | Guide needs the client to offer it; the prompt switches; `inspect` gets another turn and the answer ends the run. | FR-2 |
| AC-4 | `point` snaps to the smallest element; element shapes need the turn table; "where do I search" points at the search field. | FR-3 |
| AC-5 | Every shape parses to a canonical line; lines are checked; grid lines scale like clicks; links become plain text; no system marks or invisible colours; drawn words never ask for a secret. | FR-4 |
| AC-6 | Budgets per turn, per window and kept hold; over-limit lines never reach the client; a refused drawing does not stop the run. | FR-5 |
| AC-7 | A client without `draw` gets only v1 lines; prompts offer drawing only to drawing clients. | FR-6 |
| AC-8 | Draw events become feedback; bad events are refused; repeated feedback is dropped. | FR-7 |
| AC-9 | Mouse drawing is capped at 6 strokes and 40 points per turn; no signature drawing; Guide gets neither. | FR-8 |
| AC-10 | Mac overlay: shown and acknowledged, never over a password field, Esc once clears and tells the brain, paused drawing refuses, on-screen limits, outline click dismisses. | FR-9 |
| AC-11 | Mac draw core: shapes parse, element shapes follow the element, erase/dismiss/move/expire, kept drawings capped, cards stay on the display, hidden drawings stay out of every frame. | FR-9, FR-10 |
| AC-12 | Draw lines run in every mode and post nothing; showing lines plan no events. | FR-10 |
| AC-13 | Pointer lane maps Dexter gestures to gated lines; a denied line stops it; dry-run stops after the first press; repeated presses stop; unreachable server is an error. | FR-11 |
| AC-14 | A declined or failed `point` line stops the run; an approved one lets it go on. | FR-11 |
| AC-15 | Small pointer moves accumulate and jitter is dropped. | FR-11 |
| AC-16 | Remote cleartext needs explicit opt-in; URL errors never print a secret; `point` without a lane runs nothing; pointer lines cannot nest. | FR-12 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_guide.py | `test_guide_verbs_are_exactly_the_showing_ones`, `test_every_acting_command_is_refused_in_guide_mode`, `test_instant_commands_are_refused_in_guide`, `test_guide_refuses_open_lines_from_act`, `test_confirmations_off_cannot_let_guide_act` | Python |
| AC-2 | tests/test_guide.py; app/Tests/FreediveClientTests/GuideTests.swift | `test_wire_sink_refuses_acting_lines_in_guide_even_without_the_brain`; `guideSessionRefusesAClickLineFromTheWire`, `everyActingCommandIsRefusedInGuideMode`, `guideNeverOpensAnApp` | Python, Swift |
| AC-3 | tests/test_guide.py | `test_guide_needs_the_client_to_offer_it`, `test_prompt_switches_with_guide`, `test_inspect_gets_another_turn_then_the_answer_ends_the_run`, `test_a_turn_of_only_refused_lines_gets_another_turn` | Python |
| AC-4 | tests/test_guide.py; tests/test_draw.py | `test_point_snaps_to_the_smallest_element_under_it`, `test_point_element_lines_parse_against_the_table`, `test_where_do_i_search_points_at_the_search_field`; `test_element_shapes_need_the_turn_table` | Python |
| AC-5 | tests/test_draw.py | `test_every_shape_parses_to_a_canonical_line`, `test_lines_are_checked`, `test_grid_lines_are_scaled_like_clicks`, `test_answer_and_card_links_become_plain_text`, `test_no_system_marks_and_no_invisible_colours`, `test_drawn_words_never_ask_for_a_secret` | Python |
| AC-6 | tests/test_draw.py | `test_budget_per_turn_per_window_and_kept`, `test_over_the_limit_lines_never_reach_the_client`, `test_a_refused_drawing_does_not_stop_the_run`, `test_kept_slots_free_when_dismissed_or_refused` | Python |
| AC-7 | tests/test_draw.py | `test_a_client_without_draw_gets_only_v1_lines`, `test_prompts_offer_drawing_only_to_clients_that_draw`, `test_legacy_lines_go_to_every_client` | Python |
| AC-8 | tests/test_draw.py | `test_draw_events_become_feedback`, `test_bad_draw_events_are_refused`, `test_repeated_draw_feedback_is_dropped` | Python |
| AC-9 | tests/test_drive_signature_and_stroke_limit.py; tests/test_drive_draw_and_turns.py | `test_the_limits_are_six_strokes_and_forty_points`, `test_the_seventh_drag_of_a_turn_is_skipped_and_the_run_goes_on`, `test_the_forty_first_point_is_skipped_and_the_button_is_still_let_go`, `test_no_signature_is_offered_as_a_place_to_draw`, `test_guide_mode_gets_neither_line`; `test_guide_mode_never_acts_so_it_gets_no_mouse_drawing` | Python |
| AC-10 | app/Tests/FreediveClientTests/DrawClientTests.swift | `drawLinesAreShownAndAcknowledged`, `neverOverAPasswordField`, `escOnceClearsDrawingsAndTheBrainHearsIt`, `pausedDrawingRefusesAndTellsTheBrain`, `limitsOnScreen`, `aClickOnTheOutlineDismissesButTheInsideStaysClickThrough`, `drawLayerRendersOffscreen` | Swift |
| AC-11 | app/Tests/FreediveCoreTests/DrawTests.swift | `everyShapeParses`, `elementShapesFollowTheElement`, `eraseDismissMoveAndExpire`, `keptDrawingsAreCapped`, `cardsStayOnTheDisplay`, `hidingThemKeepsThemOutOfEveryFrame`, `drawingsAreInTheFramesByDefault` | Swift |
| AC-12 | app/Tests/FreediveClientTests/DrawClientTests.swift; app/Tests/FreediveCoreTests/GuideParserTests.swift; tests/test_draw.py | `drawLinesRunInEveryModeAndPostNothing`; `showLinesPlanNoEvents`, `onlyShowingLinesAreGuideSafe`; `test_draw_lines_show_and_never_act` | Swift, Python |
| AC-13 | tests/test_pointer.py | `test_lane_maps_gestures_to_gated_freedive_lines`, `test_a_denied_line_stops_the_pointer`, `test_dry_run_stops_after_the_first_press`, `test_repeated_presses_stop_at_the_limit`, `test_unreachable_server_is_an_error_not_a_crash`, `test_planner_point_line_runs_pointer_lines_through_the_gate` | Python |
| AC-14 | tests/test_point_decline.py | `test_a_declined_point_line_stops_lines_the_gate_would_allow`, `test_a_failed_point_line_stops_the_run`, `test_an_approved_point_line_lets_the_run_go_on` | Python |
| AC-15 | tests/test_gestures.py | `test_small_moves_accumulate_instead_of_being_lost`, `test_jitter_around_the_last_sent_point_is_still_dropped` | Python |
| AC-16 | tests/test_pointer.py | `test_remote_cleartext_needs_an_explicit_opt_in`, `test_url_errors_never_print_a_secret`, `test_point_without_a_pointer_feeds_back_and_runs_nothing`, `test_pointer_lines_cannot_nest_a_point`, `test_a_bad_system_proxy_fails_cleanly_without_echoing_it` | Python |

## 12. Implementation status

- Status: Completed. Shipped. Every AC above is mapped to an automated test; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: BRN-09, BRN-22, MOD-04, MAC-26.
- Date: 2026-12-19.
- Known gaps (not ACs):
  - The `draw` capability is a TODO for the Windows and Linux clients (`clients/protocol/src/lib.rs`), which get v1 lines only.
  - `GuideEndToEndTests` (`FREEDIVE_E2E_GUIDE=1`) and `app/scripts/e2e_guide.sh` exercise Guide against a real brain and FixtureApp outside the default suite (spec 025).
  - Real pointing quality depends on a user-run Dexter server; benchmarked manually by `app/scripts/bench_pointer.py` (BEN-06, spec 025).
