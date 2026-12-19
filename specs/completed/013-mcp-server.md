# 013: MCP server

| Field | Value |
|---|---|
| Status | Completed |
| Platforms | All (stdio and HTTP); bridge self-capture on macOS and Windows |
| Inventory IDs | MCP-01, MCP-02, MCP-03, MCP-04, MCP-05, MCP-06, MCP-07, MCP-08, MCP-09, CLI-14 |
| Related specs | 012-brain-server-protocol-and-owner-token, 006-safety-gate-and-confirmations, 009-guide-drawing-and-pointing, 014-background-tasks-and-history, 005-decider-fast-decision-model |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

`freedive mcp` exposes the brain's tools to other agents as an MCP server named `freedive` (FastMCP). It runs over stdio by default, or over streamable HTTP at `127.0.0.1:<port>/mcp` with a bearer token. Tools reach the connected app session through the brain's local control channel (spec 012). With no app connected, the bridge captures the screen itself and runs only in dry-run.

## 2. Business requirements

- BR-1: Other agents can observe the screen, start Freedive tasks, act and ask questions about the screen through a standard protocol.
- BR-2: An MCP caller never gets more power than the user: every line passes the safety gate, Drive consent comes only from the app, and providers must pass the egress allowlist.
- BR-3: The HTTP transport is usable only by local callers that hold a secret.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | `freedive mcp` with no flag serves MCP over stdio (`build`, `run`). | `src/freedive/mcp/__init__.py` | MCP-01, CLI-14 |
| FR-2 | `freedive mcp --http 127.0.0.1:PORT` serves streamable HTTP. Any host other than `127.0.0.1` is refused ("MCP HTTP requires 127.0.0.1"). `FREEDIVE_MCP_TOKEN` must be 32+ printable ASCII characters with no spaces. Each request needs exactly one `Authorization: Bearer <token>`, compared with `hmac.compare_digest`; otherwise 401 with `WWW-Authenticate: Bearer`. | `src/freedive/mcp/__init__.py` (`LocalHTTP`, `run`) | MCP-02, CLI-14 |
| FR-3 | `freedive_observe` returns JSON `{seq, label, mode, tasks}` plus the newest frame as `image/jpeg`; it waits for a fresh frame and is refused while frames are held. | `src/freedive/mcp/__init__.py`, `src/freedive/server/session.py` (`call`) | MCP-03 |
| FR-4 | `freedive_run_task(text, mode?, provider?, decider?)` starts a task and returns `{task_id, title, state, notes, origin}` at once; origin is always `model`; provider and decider must pass `egress.check`; Drive needs app consent. | same | MCP-04 |
| FR-5 | `freedive_task_status(id)` and `freedive_tasks()` return tasks with `outcome` `completed`, `needs_input`, `stopped` or null (running/queued). Unknown or old ids return "unknown task"; ids are unique across reconnects and brain restarts. | same; `src/freedive/server/__init__.py` (`_task_id_start`) | MCP-04 |
| FR-6 | `freedive_act(lines)` sends each line through the gate in the current mode; coordinates are JPEG pixels; newlines inside a line are refused; returns confirmed or refused descriptions. | same | MCP-05 |
| FR-7 | `freedive_decide(questions)` answers `predicate`, `choice` and `score` questions (`levels` 2-10) about the screen without acting; returns `name`, `kind`, `probability`, `choice`, `probabilities`, `score`, `latency_ms`, `backend`, `confidence`. The label shows Thinking then returns to Listening (or keeps a running task's label). | same | MCP-06 |
| FR-8 | `freedive_point(instruction)` (non-empty) sends `point "<instruction>"` to the pointer lane; needs a pointer lane and a client in Private capture. | same | MCP-07 |
| FR-9 | `freedive_stop()` cancels the current task and pending commands and returns `{stopped: true}`. `freedive_set_mode(mode)` works only while idle and cannot grant Drive ("Only the app can grant drive consent"). | same | MCP-08 |
| FR-10 | Without an app session, the bridge uses a local `Session` that captures the screen itself (honouring capture settings) and runs dry-run only. With more than one app session connected, control is refused ("connect only one app for MCP control"). | `src/freedive/mcp/__init__.py` (`Bridge`) | MCP-09 |
| FR-11 | A bad tool call becomes a tool error with a plain sentence, not a crash. | `src/freedive/mcp/__init__.py` | MCP-05, MCP-07 |

## 4. Non-functional requirements

- HTTP default port 8766 when built for tests (`build(..., port=8766)`); the user picks the port with `--http`.
- Control channel: one JSON line per request, 5 s timeout (spec 012).
- Tests run offline with fake providers and an in-process ASGI transport.

## 5. User journeys

1. Claude Desktop (or another MCP client) launches `freedive mcp` over stdio, calls `freedive_observe`, then `freedive_run_task "archive this email"` and polls `freedive_task_status` until `outcome` is `completed` or `needs_input`.
2. A local tool uses `freedive mcp --http 127.0.0.1:8766` with `FREEDIVE_MCP_TOKEN` set and sends the bearer header on every request.
3. No Freedive app running: `freedive_observe` captures the screen locally; `freedive_act` only dry-runs.

## 6. UI requirements

None (no UI). The Mac app shows tasks started over MCP like any other task, with origin `model`.

## 7. API requirements

| Tool | Parameters | Returns |
|---|---|---|
| `freedive_observe` | none | text JSON `{seq, label, mode, tasks}` + JPEG image |
| `freedive_run_task` | `text: str`, `mode: "dry-run"\|"background"\|"drive"\|"guide"\|null`, `provider: str\|null`, `decider: str\|null` | `{task_id, title, state, notes, origin}` |
| `freedive_task_status` | `id: int` | task + `outcome` |
| `freedive_tasks` | none | list of tasks with `outcome` |
| `freedive_act` | `lines: list[str]` | list of line descriptions |
| `freedive_point` | `instruction: str` | same as `act` |
| `freedive_decide` | `questions: list[{name, kind, instructions, options?, levels?}]` | list of answers |
| `freedive_stop` | none | `{stopped: true}` |
| `freedive_set_mode` | `mode` | `{mode}` |

- CLI: `freedive mcp [--http HOST:PORT]`.
- Env: `FREEDIVE_MCP_TOKEN`.
- Control ops used underneath: `observe`, `tasks`, `task_status`, `set_mode`, `stop`, `run_task`, `act`, `decide`.

## 8. Data requirements

- No storage of its own. Tasks live in the brain's task store (spec 014). Control endpoint files are described in spec 012.
- `FREEDIVE_MCP_TOKEN` lives only in the environment of the server and its caller.

## 9. Security requirements

- SEC-1: HTTP binds `127.0.0.1` only and always requires the bearer token (constant-time compare).
- SEC-2: `freedive_act` and `freedive_point` lines go through the safety gate; a denied line is reported, never posted.
- SEC-3: MCP cannot grant Drive consent.
- SEC-4: A provider or decider named in `freedive_run_task` must pass `egress.check` (spec 012, SAF-11).
- SEC-5: Without an app, nothing is posted (dry-run only).

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Over the MCP SDK client, all tools are listed and callable through the stdio-style session. | FR-1 |
| AC-2 | An HTTP request without the correct bearer token gets 401; with it, the tool list (including `freedive_observe`) is returned. | FR-2 |
| AC-3 | `freedive_observe` returns an `image/jpeg` part; local observe uses the configured capture settings. | FR-3, FR-10 |
| AC-4 | `freedive_run_task` starts a task; an MCP caller cannot route it to an unconfigured cloud provider. | FR-4 |
| AC-5 | `freedive_task_status` says how a task ended (`completed`, `needs_input`, `stopped`), has no outcome while running or queued, and an unknown id is an error, never another task. | FR-5 |
| AC-6 | Task ids from before a reconnect or brain restart never answer for a newer task; two connected apps are refused. | FR-5, FR-10 |
| AC-7 | `freedive_act` with `type "sudo test"` is reported denied; a bad call is a tool error with a sentence. | FR-6, FR-11 |
| AC-8 | `freedive_decide` returns a probability; the label goes Thinking then Listening, keeps a task's label during a task, and returns to Listening after a failure. | FR-7 |
| AC-9 | `freedive_point` quotes the instruction into a `point` line; a missing instruction is a tool error. | FR-8, FR-11 |
| AC-10 | `freedive_set_mode("drive")` is an error; `freedive_stop` stops the task and its status reads stopped. | FR-9 |
| AC-11 | Without an app, the bridge starts capture itself and simulates (dry-run). | FR-10 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_server.py | `test_sdk_tools` | Python |
| AC-2 | tests/test_server.py | `test_http_auth` | Python |
| AC-3 | tests/test_server.py | `test_sdk_tools`, `test_local_observe_uses_capture_settings` | Python |
| AC-4 | tests/test_server.py; tests/test_egress_allowlist.py | `test_sdk_tools`; `test_an_mcp_caller_cannot_route_a_task_to_an_unconfigured_cloud` | Python |
| AC-5 | tests/test_mcp_task_outcome.py | `test_the_mcp_status_says_how_a_task_ended`, `test_a_running_or_queued_task_has_no_outcome_yet`, `test_the_user_closing_an_asked_task_ends_needs_input`, `test_an_unknown_id_is_an_error_never_another_task` | Python |
| AC-6 | tests/test_task_ids_across_sessions.py | `test_an_id_from_before_a_reconnect_never_answers_for_a_newer_task`, `test_an_id_from_before_a_brain_restart_never_answers_for_a_newer_task`, `test_two_connected_apps_are_still_refused` | Python |
| AC-7 | tests/test_server.py; tests/test_mcp_tool_errors.py | `test_sdk_tools`; `test_a_bad_call_is_a_tool_error_with_a_sentence` | Python |
| AC-8 | tests/test_server.py; tests/test_mcp_decide_label.py | `test_sdk_tools`; `test_decide_shows_thinking_then_listening`, `test_decide_during_a_task_keeps_the_task_label`, `test_a_failed_decide_still_goes_back_to_listening` | Python |
| AC-9 | tests/test_pointer.py; tests/test_mcp_tool_errors.py | `test_mcp_point_tool_quotes_the_instruction`; `test_point_says_the_instruction_is_missing` | Python |
| AC-10 | tests/test_server.py | `test_sdk_tools` | Python |
| AC-11 | tests/test_server.py | `test_fallback_starts_capture_and_simulates` | Python |

## 12. Implementation status

- Status: Completed. Shipped. Every AC above is mapped to an automated test; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: MCP-01, MCP-02, MCP-03, MCP-04, MCP-05, MCP-06, MCP-07, MCP-08, MCP-09, CLI-14.
- Date: 2026-12-19.
- Known gaps (not ACs): FastMCP settings may read `FASTMCP_*` variables or a `.env` in the working directory (docs/deployment/environment.md, open question 1); not confirmed for the pinned `mcp` version.
