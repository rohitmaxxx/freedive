# 005: Decider (fast decision model)

| Field | Value |
|---|---|
| Status | Completed |
| Platforms | All |
| Inventory IDs | PRV-15, PRV-16 |
| Related specs | 006-safety-gate-and-confirmations, 001-voice-push-to-talk-and-speech-to-text, 010-providers-and-model-selection, 013-mcp-server |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The decider answers short, typed questions about the screen or an utterance: predicates (probability), choices (one of the options) and scores (0 to `levels-1`). The brain uses it for the safety gate's `risk` score, `step_done` verification, voice "addressed to agent" decisions, `target` and `needs_replan`, and MCP `freedive_decide`. A pluggable registry maps a spec string to a backend; an offline heuristic decider (`local`) needs no key and is the fallback whenever a hosted decider is missing, slow or unreachable.

## 2. Business requirements

- BR-1: Safety and verification decisions must be fast and cheap compared with the planner.
- BR-2: Freedive must work fully offline: a decider must always be available without a key.
- BR-3: A decider that answers garbage must never make the gate more permissive.
- BR-4: Users choose the backend by one spec string, as with providers.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Registry `DECIDERS`: `local`/`heuristic`/`none` (offline), `fake`, `openai:<model>` (also `openai-decisions`, `decisions`; OpenAI Decisions API), `gemini-decision[:<model>]` and `gemini:gemini-decision-2` (Gemini Decisions API, default `gemini-decision-2`), `structured:<provider spec>` (JSON answers from any provider), `jev[:<model>]` / `typesafe` and `jev:openrouter:<model>` (TypeSafe Jev), `nemotron[:<model>]` (own vLLM/SGLang server, text only, no key). | `src/freedive/decide/__init__.py` (`DECIDERS`, `get_decider`) | PRV-15 |
| FR-2 | An unknown decider kind raises `ConfigError` naming the known kinds; a backend module missing from the build raises `ConfigError` "not available in this build". | `src/freedive/decide/__init__.py` | PRV-15 |
| FR-3 | Shared contract: `Question{name, kind: predicate\|choice\|score, instructions, options?, levels? (2-10)}` and `Answer{name, kind, probability, choice, probabilities, score, latency_ms, backend, confidence}`; helper questions `addressed_to_agent`, `target`, `step_done`, `risk`, `needs_replan`. | `src/freedive/decide/base.py` | PRV-15 |
| FR-4 | A backend that answers with nothing usable (error status, no JSON, incomplete set, wrong type, out-of-range value, unknown choice) raises `MalformedDecision`, which fails closed: the gate asks instead of falling back. The message never carries the reply body or URL. | `src/freedive/decide/base.py` (`MalformedDecision`), backend modules | PRV-15 |
| FR-5 | A backend that cannot be reached, is busy or times out (gate timeout `risk_timeout_s` 2.5 s) is a failed decider; the gate falls back to the offline `local` decider. | `src/freedive/safety/gate.py`, `src/freedive/config.py` | PRV-15, PRV-16 |
| FR-6 | Built-in default decider is `openai:gpt-6-luna`; when its key is missing, `run` and `serve` fall back to `local` and say so. | `src/freedive/config.py`, `src/freedive/cli.py` (`_run_async`, `serve_notes`) | PRV-16 |
| FR-7 | Offline heuristic decider: risky (irreversible) words get the top level, mild words the middle, ordinary text low; whole words and word forms only (case-insensitive); `addressed_to_agent` follows imperative words; choice picks the option sharing most words, else the first; one answer per question, in order. | `src/freedive/decide/local.py` | PRV-16 |
| FR-8 | A text-only decider never scores risk below the offline check; it can raise it. | `src/freedive/safety/gate.py` | PRV-16 |
| FR-9 | Nemotron refuses a screenshot-only question and sends no key; Jev text-only omits the image header; `jev:openrouter:` is opt-in. | `src/freedive/decide/nemotron.py`, `src/freedive/decide/jev.py` | PRV-15 |
| FR-10 | `step_done` judges the newest frame when the model writes `done`: probability ≥ 0.5 (`done_threshold`) is `done`; below it the run continues or ends `unverified`. In live modes, after an acting turn, an overlapped `step_done` with p ≥ 0.8 (`early_done_threshold`) ends the task early; off in dry-run. | `src/freedive/brain/loop.py` | PRV-15 |
| FR-11 | Questions and choices are mapped to each API's shape (Gemini option ids map back to options; question names must fit the API). | `src/freedive/decide/gemini_decisions.py`, `src/freedive/decide/openai_decisions.py`, `src/freedive/decide/structured.py` | PRV-15 |

## 4. Non-functional requirements

- Gate risk-score timeout 2.5 s (`risk_timeout_s`), then offline fallback.
- `local` makes no network call.
- Answers are bounded types; scores normalized 0..1 for the gate (`risk_threshold` 0.6, spec 006).
- Tests use `decide/fake.py` and mock transports; no live API calls.

## 5. User journeys

1. No keys at all: `freedive serve` notes the decider fell back to `local`; risk checks run offline.
2. User sets `decider = "gemini-decision"` and `GEMINI_API_KEY`: risk and `step_done` go to the Gemini Decisions API; if it is busy, the gate uses `local`.
3. A hosted decider returns a malformed reply: the gate asks the user (`confirm "no usable risk score: …"`).

## 6. UI requirements

None in the decider itself. Its results appear as gate reasons (spec 006) and the popover/overlay label "Thinking" during MCP `freedive_decide` (spec 013).

## 7. API requirements

- Config `decider` / `FREEDIVE_DECIDER`; CLI `--decider SPEC` on `run`, `serve`, `bench live`.
- Keys: `OPENAI_API_KEY` (openai), `GEMINI_API_KEY`/`GOOGLE_API_KEY` (gemini-decision), `TYPESAFE_API_KEY` (jev), `OPENROUTER_API_KEY` (jev:openrouter); none for `local`, `nemotron`, `fake`.
- Adapter convention: each backend module exposes `create(spec_rest, config) -> Decider`.
- MCP `freedive_decide(questions)` returns `Answer` rows (spec 013).

## 8. Data requirements

- No persistent data. Questions carry frame JPEG (except text-only backends) and element/target text marked as untrusted app data.

## 9. Security requirements

- SEC-1: Malformed answers fail closed (ask), never allow.
- SEC-2: Errors never echo the reply body, URL or key (`test_bad_request_fails_closed_without_echoing_the_body`, `test_no_key_is_sent_and_nothing_leaks`).
- SEC-3: Target and state text sent to the decider are labelled untrusted.
- SEC-4: A decider named by an MCP caller or non-owner client must pass the egress allowlist (spec 012/013).

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | An unknown decider spec is a `ConfigError`; a usable spec builds. | FR-1, FR-2 |
| AC-2 | OpenAI Decisions batches questions and maps answers; invalid, empty, refusal and malformed answers are rejected. | FR-1, FR-4 |
| AC-3 | `structured:` and `jev`/`jev:openrouter` decode answers; Jev text-only omits the image; `jev:openrouter` is opt-in. | FR-1, FR-9 |
| AC-4 | Gemini decider request matches the documented shape, maps option ids back, fails closed on malformed replies and unknown choices, and sends no request without a key. | FR-4, FR-11 |
| AC-5 | A busy or unreachable backend is a failed decider (not an answer). | FR-5 |
| AC-6 | Nemotron answers in the shared shape, needs no key, refuses a screenshot-only question and asks on bad output. | FR-9, FR-4 |
| AC-7 | Malformed rows raise `ValueError`/`MalformedDecision`; valid answers are kept. | FR-3, FR-4 |
| AC-8 | Offline decider: risky words top level, mild middle, ordinary low; whole words and word forms only; risky beats mild; imperative words address the agent; choice by word overlap. | FR-7 |
| AC-9 | Gate: empty, missing, non-finite or out-of-range scores ask; a failing decider falls back to the offline check; a text-only decider never scores below the offline check. | FR-4, FR-5, FR-8 |
| AC-10 | `serve` falls back to `local` when the decider key is missing. | FR-6 |
| AC-11 | `step_done` verifies `done`; early `step_done` ends a task before the next turn acts at p ≥ 0.8, lets it act below, and is off in dry-run. | FR-10 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_spec_errors.py | `test_an_unknown_decider_is_a_config_error`, `test_a_usable_spec_still_builds` | Python |
| AC-2 | tests/test_openai_adapters.py | `test_decisions_batch`, `test_invalid_and_empty`, `test_refusal_and_malformed_answers` | Python |
| AC-3 | tests/test_openai_adapters.py | `test_structured`, `test_jev`, `test_jev_text_only_omits_image_header`, `test_jev_openrouter`, `test_jev_openrouter_spec_is_opt_in` | Python |
| AC-4 | tests/test_gemini_decider.py | `test_request_matches_the_documented_shape`, `test_mapped_option_id_comes_back_as_its_option`, `test_malformed_reply_fails_closed`, `test_unknown_choice_fails_closed`, `test_no_key_no_request`, `test_bad_request_fails_closed_without_echoing_the_body` | Python |
| AC-5 | tests/test_gemini_decider.py; tests/test_nemotron_decider.py | `test_busy_backend_is_a_failed_decider_not_an_answer`; `test_an_unreachable_server_is_a_failed_decider_like_any_other` | Python |
| AC-6 | tests/test_nemotron_decider.py; tests/test_openai_adapters.py | `test_answers_have_the_same_shape_as_jev`, `test_gate_asks_on_bad_output`, `test_no_key_is_sent_and_nothing_leaks`; `test_nemotron_spec_needs_no_key`, `test_nemotron_refuses_a_screenshot_alone` | Python |
| AC-7 | tests/test_decide_malformed.py | `test_malformed_decider_reply_is_a_value_error`, `test_answers_rejects_malformed_rows_with_value_error`, `test_answers_keeps_a_valid_answer` | Python |
| AC-8 | tests/test_local_decider.py; tests/test_local_decider_word_forms.py | `test_irreversible_words_get_the_top_level`, `test_mild_words_get_the_middle_level`, `test_ordinary_text_is_not_risky`, `test_only_whole_words_count`, `test_risky_beats_mild`, `test_addressed_to_agent_follows_imperative_words`, `test_choice_prefers_the_option_sharing_most_words`; `test_word_forms_of_risky_words_get_the_top_level`, `test_everyday_words_that_share_a_prefix_stay_safe` | Python |
| AC-9 | tests/test_safety_decider_fallback.py | `test_empty_decider_answers_ask`, `test_missing_score_asks`, `test_hole_5_a_non_finite_score_asks`, `test_hole_7_an_out_of_range_score_asks`, `test_a_failing_decider_still_falls_back_to_the_offline_check`, `test_text_only_decider_never_scores_below_the_offline_check` | Python |
| AC-10 | tests/test_firstrun.py | `test_serve_falls_back_to_local_decider` | Python |
| AC-11 | tests/test_brain.py | `test_step_done_verification_and_timing_table`, `test_early_step_done_ends_task_before_the_next_turn_acts`, `test_early_step_done_below_threshold_lets_the_turn_act`, `test_early_step_done_is_off_in_dry_run_and_when_disabled` | Python |

## 12. Implementation status

- Status: Completed. Shipped. Every AC above is mapped to an automated test; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: PRV-15, PRV-16.
- Date: 2026-12-19.
- Known gaps (not ACs): real round trips to hosted Decisions APIs need keys and are tracked under spec 010's unverified live-provider AC. The decider's risk question text (`src/freedive/decide/base.py`, `q.risk`) has not been reviewed independently (docs/security/threat-model.md open question).
