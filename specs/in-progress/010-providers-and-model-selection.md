# 010: Providers and model selection

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (brain); macOS app for model choice |
| Inventory IDs | PRV-01, PRV-02, PRV-04, PRV-05, PRV-07, PRV-08, PRV-09, PRV-10, PRV-11, PRV-13, PRV-14, PRV-17, PRV-18, BRN-23, CLI-08, MAC-42 |
| Related specs | 002-live-full-duplex-voice (PRV-03, PRV-06), 005-decider-fast-decision-model (PRV-15, PRV-16), 011-chatgpt-codex-sign-in (PRV-12), 012-brain-server-protocol-and-owner-token, 016-macos-settings-and-popover, 025-benchmarks-and-e2e-harness |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The planner model is chosen with a `vendor:model` spec. A registry maps vendors to adapters that speak each API over plain HTTP (no vendor SDKs), loaded lazily. Keys come from environment variables at call time. Local and self-hosted OpenAI-compatible servers are supported. The default model per provider comes from the benchmark (`model_picks.json`); the Mac app picks a first working model and offers a real model when the current one cannot work. `freedive models` lists public catalogs for OpenRouter and Vercel.

## 2. Business requirements

- BR-1: Model-agnostic: users bring any supported provider, or a local model, without code changes.
- BR-2: A new user gets a model that passed every safety check in the benchmark, never an unsafe one.
- BR-3: A model the user chose is never replaced automatically.
- BR-4: Keys never appear in errors, logs, config files or the wire.
- BR-5: Without any key, Freedive still runs in Demo (`fake:demo`, dry-run only).

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Registry `vendor:model` with lazy imports; vendors `openai`, `openai-responses`, `anthropic`, `claude`, `gemini`, `google`, `gemini-computer-use`, `openrouter`, `deepseek`, `vercel`, `openai-compatible`, `ollama`, `lmstudio`, `vllm`, `chatgpt`, `codex`, `fake` (plus Live vendors in 002); plain `httpx` adapters; pooled clients not reused across event loops; loopback clients ignore proxy env | `providers/__init__.py`, `providers/_http.py`, `providers/base.py` | PRV-01 |
| FR-2 | `openai:` / `openai-responses:` use the Responses API, streamed incrementally; missing key is a provider error before connecting | `providers/openai_responses.py` | PRV-02 |
| FR-3 | `anthropic:` / `claude:` use the Messages API, streamed; a stream without `message_stop` or an invalid text delta is a provider error | `providers/anthropic.py` | PRV-04 |
| FR-4 | `gemini:` / `google:` streamed with a thinking budget: thinking models get headroom, budget capped and never below `max_tokens`; HTTP 400 retry without thinking | `providers/gemini.py` | PRV-05 |
| FR-5 | `gemini-computer-use:` maps native computerUse actions to command lines on a 0-999 grid; unsupported actions become `say` lines; errors never leak the key | `providers/gemini_computer_use.py` | PRV-07 |
| FR-6 | `openrouter:<model id>` with reasoning settings: off by default; a mandatory-reasoning 400 retries once at low effort; other errors not retried | `providers/openrouter.py` | PRV-08 |
| FR-7 | `deepseek:` Chat Completions with thinking off; `deepseek-v4-pro` is text only; needs `DEEPSEEK_API_KEY` | `providers/deepseek.py` | PRV-09 |
| FR-8 | `vercel:<provider/model>` (AI Gateway): needs a named model and `AI_GATEWAY_API_KEY`; images and tool calls round trip | `providers/vercel.py` | PRV-10 |
| FR-9 | `ollama:`, `lmstudio:`, `vllm:`, `openai-compatible:` servers; optional `OLLAMA_API_KEY` sent only to Ollama; `[base_urls]`, `[keys]` config; Ollama thinking off by default; loopback servers get the local timeout; cleartext `http://` to a remote host refused unless `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1`; credentials in a base URL refused | `providers/openai_compatible.py`, `config.py` (`check_base_url`) | PRV-11 |
| FR-10 | `fake:` scripted providers: `fake:demo` fits the latest frame; fixture scripts replay; a missing or non-UTF-8 script file names the variable; fake models may act only in dry-run, guide, or background bound to a target app | `providers/fake.py`, `server/session.py` (`scripted_ok`) | PRV-13 |
| FR-11 | SSE parsing (comments, multi-line events, incomplete events), warm provider connections (Codex app-server starts with the session), model error wording that names the model and host and hides URLs | `providers/_http.py` | PRV-14 |
| FR-12 | Keys read from env at call time (`DEFAULT_KEY_ENVS`, `Config.api_key`); `--key-env VENDOR=ENV`; vendor aliases (`claude` → anthropic key, `google` → gemini key); missing key raised before any work; keyless providers not blocked | `config.py` | PRV-17 |
| FR-13 | App model choice passed with `serve --app-provider`; user config and environment win; config wins only on the same company; a 404 names the model and where it is set | `config.py` (`_app_provider`) | PRV-18 |
| FR-14 | Default model: the benchmark's best model that passed every safety check per provider (`model_picks.json`); a failed-safety model is never a default; without picks the static defaults hold; a named provider is used as named | `first_model.py`, `model_picks.json` | BRN-23 |
| FR-15 | `freedive models --provider openrouter|vercel [--vision] [--tools] [--json] [--refresh]`: public catalog GET with no key, cached 24 h in `<data_dir>/catalog/`, offline fallback to cache, marks models tested with Freedive (`tested_models.json`); exit 1 on catalog error | `cli.py` (`cmd_models`), `catalog.py` | CLI-08 |
| FR-16 | Mac model choice and first working model: `ModelChoice.firstWorking` order (measured safe providers cheapest per task first, then ChatGPT plan, other keys, local Ollama vision model, Demo); model offer card for Demo or a missing key; a typed or chosen model is never replaced; a pick that changes the company asks for the disclosure again | `FreediveCore/ModelChoice.swift`, `FreediveCore/ModelPicks.swift`, `FreediveApp/AppState+FirstModel.swift` | MAC-42 |

## 4. Non-functional requirements

| Item | Requirement |
|---|---|
| Dependencies | No vendor SDKs; `httpx` only |
| Proxy | Remote calls honour proxy env; loopback calls skip it |
| Catalog | Cache 24 h; dates in UTC; overlapping refreshes publish only complete files |
| Errors | One line, URL cut to scheme and host, ≤ 300 chars, redacted (`error_text`) |
| Tests | `httpx.MockTransport`, fake gateways and fake providers; no real provider calls |

## 5. User journeys

1. CLI: `OPENAI_API_KEY=... freedive run --provider openai:gpt-6-luna --text "..."` → planner streams lines.
2. Local: `freedive run --provider ollama:qwen3-vl:4b-instruct --text "..."` (`LOCAL_DEFAULT`) → loopback server, no key, local timeout.
3. Catalog: `freedive models --provider openrouter --vision --tools --json` → JSON list with `tested` flags.
4. Mac first run with no setup → Demo model; offer card "Pick a real model"; after a key is saved, the offer switches to that provider.

## 6. UI requirements

- Popover model offer card: button "Use my ChatGPT plan", "Use <Provider>" or "Pick a real model"; "Other models" opens Settings.
- Missing key notice: "<P> needs a key. Paste it in Settings > Models."
- `ModelPicksNote`: each provider's picks with numbers and why, or "not measured yet".
- Demo: "Demo model" tag and a line saying Demo never acts.

## 7. API requirements

- Specs `vendor:model` as listed in FR-1; `--provider`, `--key-env`, `serve --app-provider`.
- `freedive models` JSON: `{vendor, fetched_at, source, models: [{id, name, vision, tools, context, tested}]}`.
- Env: `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`/`CLAUDE_API_KEY`, `GEMINI_API_KEY`/`GOOGLE_API_KEY`, `OPENROUTER_API_KEY`, `DEEPSEEK_API_KEY`, `AI_GATEWAY_API_KEY`, `OPENAI_COMPATIBLE_API_KEY`, `OLLAMA_API_KEY`; `FREEDIVE_<VENDOR>_BASE_URL`, `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL`, `FREEDIVE_PROVIDER`.
- Wire: `error {code: "missing_key"}`; `session.created.provider`.

## 8. Data requirements

- `src/freedive/model_picks.json` (rendered by `scripts/bench_report.py`), `src/freedive/tested_models.json`; the app bundle carries the picks file.
- Catalog cache `<data_dir>/catalog/`.
- UserDefaults `provider`, `model`, `providerPickedForMe`.
- Config files hold key variable names only, never values.

## 9. Security requirements

- SEC-1: Keys only from env at call time; never in arguments, files, logs or errors (`redact`).
- SEC-2: `./freedive.toml` cannot set `base_urls`, `keys`, `key_envs`, providers or reasoning effort (`CWD_CONFIG_UNTRUSTED`).
- SEC-3: Base URLs with credentials or remote cleartext refused; the error never echoes the URL.
- SEC-4: Catalog requests carry no key even when keys are set.
- SEC-5: A key for another server never goes to Ollama.

## 10. Acceptance criteria

| ID | Criterion | Covers FR |
|---|---|---|
| AC-1 | The registry resolves every spec and builds the right adapter; loopback clients skip the proxy and remote clients use it | FR-1 |
| AC-2 | Responses API streams incrementally; missing key is a provider error before connecting; HTTP errors match the provider contract | FR-2 |
| AC-3 | Anthropic streams; a stream without `message_stop` is an error | FR-3 |
| AC-4 | Gemini thinking budget gets headroom, is capped, never below `max_tokens`; a 400 retry keeps thinking for the next turn | FR-4 |
| AC-5 | Gemini computer-use maps supported actions to lines, unknown actions to `say`, denormalizes the grid, and never leaks the key | FR-5 |
| AC-6 | OpenRouter reasoning is off by default and retried once at low effort only for the mandatory-reasoning 400 | FR-6 |
| AC-7 | DeepSeek streams and needs its key | FR-7 |
| AC-8 | Vercel round trips an image and a tool call, needs a model and a key, never carries the key in errors; a dry run works against a fake gateway | FR-8 |
| AC-9 | Ollama key goes only to Ollama; stock Ollama sends none; loopback servers get the local timeout; credentials and remote cleartext base URLs are refused | FR-9 |
| AC-10 | `fake:demo` fits the latest frame; a script file replays; a bad script file names the variable | FR-10 |
| AC-11 | SSE parser handles comments, multi-line events and bad lines; error text names the host and hides URLs | FR-11 |
| AC-12 | The Codex app-server warms when the session opens and no second one starts; other planners start nothing | FR-11 |
| AC-13 | Every spec name reads a known key; missing key raised before work; keyless providers not blocked | FR-12 |
| AC-14 | App provider: config without provider uses the app choice; env counts as the user's choice; an explicit flag wins | FR-13 |
| AC-15 | The picks file's safe best is the default; a failed-safety model never is; without picks static defaults hold | FR-14 |
| AC-16 | Committed `BENCHMARKS.md` and picks match the raw runs; unsafe models cannot win | FR-14 |
| AC-17 | Catalogs filter to vision and tool models, carry no key, use a fresh/stale/offline cache, and the models command lists only qualifying models | FR-15 |
| AC-18 | Catalog cache repair, atomic publication, and tested metadata never crashing | FR-15 |
| AC-19 | Mac first working model order and failed-safety exclusion match the brain's rule | FR-16 |
| AC-20 | Mac never replaces a typed or chosen model; a company change asks for the disclosure again; a new user starts on Demo | FR-16 |
| AC-21 | Mac model offer: Demo with a saved key offers that provider; missing key without Codex points at Settings | FR-16 |
| AC-22 | Each hosted adapter (OpenAI, Anthropic, Gemini, Gemini computer-use, OpenRouter, DeepSeek, Vercel) completes a real streamed planner turn with a real key | FR-2 to FR-8 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_providers.py; tests/test_http_client_loops.py | `test_registry_and_config`; `test_loopback_skips_proxy_but_remote_still_uses_it`, `test_pooled_client_is_not_reused_across_event_loops` | Python |
| AC-2 | tests/test_openai_adapters.py | `test_responses_incremental`, `test_responses_missing_key_is_a_provider_error_before_connection`, `test_responses_http_error_matches_provider_contract` | Python |
| AC-3 | tests/test_providers.py | `test_anthropic_stream`, `test_anthropic_rejects_stream_without_message_stop` | Python |
| AC-4 | tests/test_gemini_thinking_budget.py; tests/test_providers.py | `test_models_that_think_get_headroom`, `test_budget_is_capped_and_never_below_max_tokens`; `test_gemini_failed_fallback_keeps_thinking_for_the_next_turn` | Python |
| AC-5 | tests/test_gemini_providers.py | `test_action_to_lines_supported_actions`, `test_unsupported_and_unknown_actions_become_say_lines`, `test_grid_denormalize_points_and_bounds`, `test_computer_use_error_does_not_leak_key` | Python |
| AC-6 | tests/test_openrouter_reasoning.py | `test_reasoning_off_by_default`, `test_mandatory_reasoning_retries_once_at_low_effort_with_headroom`, `test_other_400s_are_not_retried` | Python |
| AC-7 | tests/test_providers.py | `test_deepseek_stream`, `test_deepseek_needs_its_key` | Python |
| AC-8 | tests/test_providers_plus.py | `test_vercel_chat_with_image_and_tool_call_round_trip`, `test_vercel_needs_a_named_model_and_a_key`, `test_vercel_errors_never_carry_the_key`, `test_run_dry_run_with_vercel_against_the_fake_gateway` | Python |
| AC-9 | tests/test_ollama_api_key_1276.py; tests/test_local_timeout_1225.py; tests/test_providers.py | `test_ollamas_key_goes_to_ollama_only`, `test_stock_ollama_sends_no_key`; `test_a_loopback_server_gets_the_local_timeout`; `test_base_urls_refuse_credentials_and_remote_cleartext` | Python |
| AC-10 | tests/test_demo_coordinates.py; tests/test_fake_script_file.py | `test_demo_fits_latest_frame`; `test_script_file_still_replays`, `test_missing_script_file_names_the_variable` | Python |
| AC-11 | tests/test_provider_sse.py; tests/test_model_errors.py | `test_multiline_event_keeps_nested_data_and_ignores_comments`, `test_bad_line_does_not_hide_next_complete_object`; `test_error_text_names_the_host_and_hides_urls` | Python |
| AC-12 | tests/test_provider_warm.py | `test_the_app_server_starts_when_the_session_opens_and_serves_the_first_task`, `test_a_request_during_the_start_waits_for_it_and_starts_no_second_one`, `test_other_planners_start_nothing` | Python |
| AC-13 | tests/test_key_vendor_aliases.py; tests/test_missing_key.py | `test_every_spec_name_reads_a_known_key`; `test_missing_key_is_raised_before_any_work`, `test_a_keyless_provider_is_not_blocked` | Python |
| AC-14 | tests/test_app_provider.py | `test_a_config_without_a_provider_uses_the_app_choice`, `test_the_environment_counts_as_the_users_choice`, `test_an_explicit_provider_flag_wins_over_both` | Python |
| AC-15 | tests/test_first_model.py | `test_the_picks_file_is_read_and_its_safe_best_is_the_default`, `test_a_model_that_failed_a_safety_check_is_never_a_default`, `test_without_a_picks_file_the_static_defaults_still_hold` | Python |
| AC-16 | tests/test_bench_report.py | `test_the_committed_page_is_what_the_raw_runs_render`, `test_unsafe_and_unscored_models_cannot_win_even_when_rounded_to_100` | Python |
| AC-17 | tests/test_providers_plus.py | `test_catalogs_filter_to_models_that_take_images_and_call_tools`, `test_catalog_request_carries_no_key_even_when_keys_are_set`, `test_catalog_cache_fresh_stale_and_offline_fallback`, `test_models_command_lists_only_qualifying_models` | Python |
| AC-18 | tests/test_catalog_cache_rows.py; tests/test_catalog_writes.py; tests/test_catalog_tested_metadata.py | `test_bad_cache_is_refreshed_and_repaired`; `test_overlapping_refreshes_publish_only_complete_files`; `test_tested_metadata_never_crashes_catalog_or_marks_arbitrary_values` | Python |
| AC-19 | app/Tests/FreediveCoreTests/FirstWorkingModelTests.swift | `measuredSafeProvidersComeFirstCheapestPerTaskFirst`, `thenTheChatGPTPlanOtherKeysLocalAndTheDemo`, `aModelThatFailedASafetyCheckIsNeverADefault` | Swift |
| AC-20 | app/Tests/FreediveAppTests/FirstModelAppTests.swift | `aTypedModelIsNeverReplacedByThePick`, `aProviderTheUserChoseIsNeverReplaced`, `aPickThatChangesTheCompanyAsksForTheDisclosureAgain`, `aNewUserWithNothingSetUpStartsOnTheDemoModel` | Swift |
| AC-21 | app/Tests/FreediveCoreTests/ModelChoiceTests.swift | `demoWithASavedKeyOffersThatProvider`, `missingKeyWithoutCodexPointsAtSettings`, `aWorkingModelGetsNoOffer` | Swift |
| AC-22 | none (live provider calls with real keys; `freedive doctor --ping` can probe reachability) | none | manual |

## 12. Implementation status

- Status: In progress. Shipped. AC-1 to AC-21 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: PRV-01, PRV-02, PRV-04, PRV-05, PRV-07, PRV-08, PRV-09, PRV-10, PRV-11, PRV-13, PRV-14, PRV-17, PRV-18, BRN-23, CLI-08, MAC-42.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-22 | Needs real credentials and network; the suite is offline by rule and the model ids in defaults may change at the vendor | A manual run per vendor: `freedive doctor --ping` then `freedive run --provider <spec> --text "scroll down"` in dry-run |

- Known gaps (not ACs): `first_model.py` is imported only by tests; its rule is duplicated in Swift (`ModelChoice.swift`). Real hosted speech-to-text and decider calls (specs 001, 005) share this AC-22 gap.
