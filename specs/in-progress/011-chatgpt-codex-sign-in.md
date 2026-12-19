# 011: ChatGPT plan through Codex sign-in

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | All (brain); macOS app sign-in UI and account detection |
| Inventory IDs | PRV-12, MAC-41, DOC-11 |
| Related specs | 006-safety-gate-and-confirmations, 010-providers-and-model-selection, 015-macos-onboarding, 016-macos-settings-and-popover, 019-diagnostics-doctor-readiness-self-test (DOC-09) |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

People with a ChatGPT plan can use Freedive without an API key. The `chatgpt:` (alias `codex:`) provider runs the user's own Codex CLI in app-server mode over stdio and gives the model exactly one tool, `freedive_commands`, whose lines go through the normal parser and safety gate. Codex runs locked down. Freedive never reads Codex credentials; sign-in state comes from `account/read` or `codex login status`, classified to a category. The Mac app detects agent CLIs signed in on the Mac (Codex, Claude, Antigravity), offers "Sign in with ChatGPT" (runs `codex login`), and a "Use my ChatGPT plan" toggle.

## 2. Business requirements

- BR-1: A ChatGPT plan subscriber can run Freedive with no API key.
- BR-2: Freedive never touches the user's Codex or other agent credentials.
- BR-3: The third-party CLI cannot act outside Freedive's command grammar and safety gate.
- BR-4: Claude Code sign-in is detected but not used as a model (Anthropic's terms); it leads to an API key instead.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Find `codex` in usual install folders first, then absolute PATH entries only (never empty, relative or current-folder entries), or an absolute `codex_bin` / `FREEDIVE_CODEX_BIN`; binary and folder owned by root or the user and not writable by others (`trusted_executable`); never installs it | `providers/chatgpt.py` | PRV-12 |
| FR-2 | `chatgpt:` needs no API key and no model; runs app-server over stdio (JSON-RPC lines); one app-server process per event loop and binary serves many turns; each turn is one ephemeral thread | `providers/chatgpt.py` | PRV-12 |
| FR-3 | Lockdown: shell, apps, plugins, browser, computer use, image tools, sub-agents and web search off; every configured MCP server disabled and the app-server must report none on, or the launch stops; read-only sandbox; approval requests cancelled; empty working folder; trimmed environment without API keys | `providers/chatgpt.py` | PRV-12 |
| FR-4 | Only tool `freedive_commands`: lines cleaned and capped, streamed out as plain text to the line parser; any other tool interrupts the turn and fails closed; images stay in memory | `providers/chatgpt.py` | PRV-12 |
| FR-5 | Cancel and stop interrupt Codex at every loop step; a hung turn times out and is interrupted; Codex requests time out (default 60 s, `account/read` 30 s) | `providers/chatgpt.py` (`request`) | PRV-12 |
| FR-6 | Plain errors: missing CLI, signed out (sign-in hint), a model the plan does not offer; `codex login` works without restarting the brain | `providers/chatgpt.py` | PRV-12 |
| FR-7 | Agent account detection: runs `codex login status`, `claude auth status`, `agy login --status` with a trimmed environment and trusted path; a hanging CLI times out without holding up the others and its process group is stopped; output is classified to a category (signed in, signed out, missing) and dropped | `accounts.py`, `app/Sources/FreediveCore/AgentAccounts.swift` | DOC-11 |
| FR-8 | Mac ChatGPT plan: `ChatGPTPlan` finds Codex like the brain does; the plan provider is key-free, not scripted and not the default | `FreediveCore/ChatGPTPlan.swift` | MAC-41 |
| FR-9 | Mac sign-in: "Sign in with ChatGPT" offered only when Codex is installed and the ChatGPT plan is not in use; runs `codex login` only; offers only OpenAI's own HTTPS sign-in page; each outcome (success, failure, cancel, not installed) says what happened; on success the plan is selected or the brain restarts | `FreediveApp/ChatGPTPlanOption.swift` (`ChatGPTSignInControls`) | MAC-41 |
| FR-10 | Mac "Use my ChatGPT plan" toggle saves the previous provider (`providerBeforeChatGPT`, `modelBeforeChatGPT`) and restores it when turned off, never back to Demo | `FreediveApp/ChatGPTPlanOption.swift` | MAC-41 |

## 4. Non-functional requirements

| Item | Requirement |
|---|---|
| Startup | App-server warms when the session opens (see 010 FR-11) |
| Timeouts | Status commands 15 s; Codex requests 60 s (30 s for `account/read` and MCP status) |
| Tests | Stub Codex CLI `tests/codex_stub.py`; no real Codex or ChatGPT account in the suite |

## 5. User journeys

1. Onboarding agent page: "Signed in on this Mac" lists Codex → user picks it → ChatGPT plan selected.
2. Codex installed but not signed in: **Sign in with ChatGPT** → spinner "Finish signing in on the page Codex opened in your browser." → success → plan selected.
3. Settings > Models: toggle "Use my ChatGPT plan" off → previous provider restored.
4. CLI: `freedive run --provider chatgpt: --text "open a new Safari tab"` → Codex plans through `freedive_commands` → dry-run actions.

## 6. UI requirements

- Account rows (Codex, Claude, Antigravity): icon, name, card line, "Data goes to …", button title from `AgentCLI.buttonTitle` or "Selected".
- Sign-in states: **Sign in with ChatGPT**; waiting spinner with **Cancel** and **No page opened? Open the sign-in page**; failure reason with **Try again**; "The Codex CLI is not installed…".
- `ChatGPTPlanRow`: toggle "Use my ChatGPT plan" (disabled unless usable or already on), explainer, status line with **Check again**.
- Popover offer card "Use my ChatGPT plan" (see 010).

## 7. API requirements

- Provider specs `chatgpt:`, `codex:`; config `codex_bin`; env `FREEDIVE_CODEX_BIN`.
- Codex JSON-RPC methods used include `account/read`, `mcpServerStatus/list`; tool `freedive_commands`.
- `freedive doctor` ChatGPT plan and agent-CLI lines (DOC-09, spec 019).

## 8. Data requirements

- No Codex credentials read, copied or stored; only the account type/plan category.
- UserDefaults `provider`, `model`, `providerBeforeChatGPT`, `modelBeforeChatGPT`.
- Threads are ephemeral (not saved by Codex).

## 9. Security requirements

- SEC-1: Only trusted executables run (ownership and write checks); a cloned repo's config cannot choose the Codex binary.
- SEC-2: Trimmed environment: no API keys reach Codex or status CLIs.
- SEC-3: All MCP servers verified off; any other tool interrupts and fails closed.
- SEC-4: Every command line from Codex passes the safety gate in the current mode.
- SEC-5: Status output is classified and dropped (may contain an email or masked key).

## 10. Acceptance criteria

| ID | Criterion | Covers FR |
|---|---|---|
| AC-1 | `codex` is found in trusted folders first, never from relative/empty PATH entries, never installed; a writable-by-others binary is refused; a cloned repo config cannot choose it | FR-1 |
| AC-2 | `chatgpt:` needs no key and no model; one Codex process serves many turns | FR-2 |
| AC-3 | Launch argv turns off tools and MCP servers; a Codex that cannot turn off the shell is refused; the app-server must prove no MCP server is on | FR-3 |
| AC-4 | Codex gets a trimmed environment without API keys; approval requests are cancelled | FR-3 |
| AC-5 | Tool lines stream out cleaned and capped; any other tool stops the step; a shell attempt from the stub fails closed | FR-4 |
| AC-6 | Cancel and stop interrupt Codex; a hung turn times out and is interrupted | FR-5 |
| AC-7 | Signed-out and missing CLI fail with plain words; login works without restarting the brain | FR-6 |
| AC-8 | A stub round trip is locked down on the wire and a request reaches a dry-run action on FixtureApp | FR-2, FR-4 |
| AC-9 | Account detection: every status command and its answer; hanging CLI times out without blocking others; children get no keys; output classified to a category only | FR-7 |
| AC-10 | Claude sign-in leads to an API key, not its plan | FR-7 |
| AC-11 | Mac finds Codex like the brain and the plan provider is key-free and not the default | FR-8 |
| AC-12 | Mac sign-in is offered only when Codex is installed and not on the plan; runs `codex login` only; only OpenAI's HTTPS page is offered; each ending says what happened | FR-9 |
| AC-13 | Turning the ChatGPT plan off never goes back to Demo | FR-10 |
| AC-14 | A real `codex login` with a real ChatGPT account completes and a real planner turn runs through the user's plan | FR-2, FR-6, FR-9 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_chatgpt_provider.py | `test_find_codex_uses_trusted_folders_and_never_installs`, `test_relative_empty_and_current_folder_path_entries_never_run`, `test_codex_others_can_replace_is_refused`, `test_a_cloned_repo_config_cannot_choose_the_codex_binary` | Python |
| AC-2 | tests/test_chatgpt_provider.py | `test_chatgpt_needs_no_api_key_and_no_model`, `test_one_codex_process_serves_many_turns` | Python |
| AC-3 | tests/test_chatgpt_provider.py | `test_launch_argv_turns_off_tools_and_mcp_servers`, `test_a_codex_that_cannot_turn_off_the_shell_is_refused`, `test_app_server_must_prove_no_mcp_server_is_on` | Python |
| AC-4 | tests/test_chatgpt_provider.py | `test_codex_gets_a_trimmed_environment_and_no_api_keys`, `test_approval_requests_are_cancelled` | Python |
| AC-5 | tests/test_chatgpt_provider.py | `test_tool_lines_are_cleaned_and_capped`, `test_any_other_tool_stops_the_step_and_interrupts_codex`, `test_shell_attempt_from_stub_fails_closed` | Python |
| AC-6 | tests/test_chatgpt_provider.py | `test_a_cancelled_request_is_cancelled_at_every_loop_step`, `test_stopping_mid_turn_interrupts_codex`, `test_a_hung_turn_times_out_and_is_interrupted` | Python |
| AC-7 | tests/test_chatgpt_provider.py | `test_signed_out_codex_fails_with_the_sign_in_hint`, `test_missing_cli_fails_with_plain_words`, `test_codex_login_works_without_restarting_the_brain` | Python |
| AC-8 | tests/test_chatgpt_provider.py | `test_stub_process_round_trip_is_locked_down_on_the_wire`, `test_open_a_new_safari_tab_reaches_a_dry_run_action_on_fixture_app` | Python |
| AC-9 | tests/test_accounts.py; tests/test_accounts_timeout.py; app/Tests/FreediveCoreTests/AgentAccountsTests.swift | `test_every_status_command`, `test_a_hanging_cli_times_out_without_holding_up_the_others`, `test_the_child_gets_no_keys`, `test_classify_keeps_a_category_only`; `test_run_status_stops_a_timed_out_child`; `aTimeoutStopsTheWholeProcessGroup`, `classifyKeepsOnlyACategory` | Python, Swift |
| AC-10 | app/Tests/FreediveCoreTests/AgentAccountsTests.swift | `claudeLeadsToAnAPIKeyNotItsPlan` | Swift |
| AC-11 | app/Tests/FreediveCoreTests/ChatGPTPlanTests.swift | `findsCodexInUsualFoldersThenAbsolutePathOnly`, `trustedExecutableOnDisk`, `providerIsKeyFreeNotScriptedAndNotTheDefault` | Swift |
| AC-12 | app/Tests/FreediveCoreTests/ChatGPTSignInTests.swift | `signInIsOfferedOnlyWhenCodexIsInstalledAndNotOnTheChatGPTPlan`, `theSignInRunsCodexLoginOnly`, `onlyOpenAIsOwnHTTPSSignInPageIsEverOffered`, `eachWayItCanEndSaysWhatHappened` | Swift |
| AC-13 | app/Tests/FreediveCoreTests/ModelChoiceTests.swift | `turningTheChatGPTPlanOffNeverGoesBackToDemo` | Swift |
| AC-14 | none (needs a real ChatGPT account and Codex CLI) | none | manual |

## 12. Implementation status

- Status: In progress. Shipped. AC-1 to AC-13 are mapped to automated tests (stub Codex); verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: PRV-12, MAC-41, DOC-11.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-14 | Needs real credentials (a ChatGPT plan) and the real Codex CLI; the suite uses `tests/codex_stub.py` | Manual: `codex login`, then `freedive doctor` (ChatGPT plan line) and `freedive run --provider chatgpt: --text "scroll down"` |
