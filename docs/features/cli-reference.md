# `freedive` CLI reference

Freedive is based on Freefall (MIT). This page lists every subcommand and flag of the Python `freedive` command. It was checked against `build_parser()` in `src/freedive/cli.py` and `add_parser()` in `src/freedive/update.py`, not copied from the README.

- **Entry points:** `freedive = "freedive.cli:main"` in `pyproject.toml`, and `python -m freedive` through `src/freedive/__main__.py`.
- **Parser:** `_ExactArgs`, an `argparse.ArgumentParser` created with `allow_abbrev=False`. Flags cannot be abbreviated: `--yes` is not `--yes-live`. Subcommands inherit this. Test: `tests/test_cli_exact_flags.py`.
- **Config errors:** any `ConfigError` raised by a subcommand prints `error: ...` and exits **2** (`main()`).

Other tools are documented elsewhere:
- The headless Swift client `freedive-client`: `docs/features/macos-app-features.md` and `docs/features/feature-inventory.md` (MAC rows).
- The Rust `freedive-windows` and `freedive-linux` clients: `docs/features/feature-inventory.md` (WIN and LNX rows).

## Top level

| Flag | Default | Purpose |
|---|---|---|
| `--version` | - | Print `freedive <version>` and exit. |
| `-h`, `--help` | - | Help. |
| `<subcommand>` | required | One of `run`, `doctor`, `models`, `replay`, `bench`, `serve`, `speech-model`, `mcp`, `update`, `notes`. |

## Shared flags of `run`, `doctor` and `bench`

These come from the `common()` helper in `build_parser()`. `serve`, `models`, `notes`, `replay`, `speech-model`, `mcp` and `update` do **not** take them, apart from their own `--config` where listed.

| Flag | Default | Purpose |
|---|---|---|
| `--config PATH` | none: `~/.config/freedive/config.toml`, then `./freedive.toml` (restricted keys only) | TOML config path. |
| `--key-env VENDOR=ENV` (repeatable) | built-in env var names per vendor (`DEFAULT_KEY_ENVS`) | Read VENDOR's API key from env var ENV, for example `anthropic=MY_CLAUDE_KEY`. |
| `--display N` | config `display` = 0 | 0 means the display under the cursor; N means the Nth display. |
| `--exclude-app BUNDLE_ID` (repeatable) | none | Hide an app from capture (macOS only, ScreenCaptureKit filter). Added to config `exclude_bundle_ids`. |
| `--capture-backend {auto,sck,mss}` | `auto` | Screen grab backend: ScreenCaptureKit, mss, or automatic choice. |

## `freedive run`

Runs the agent loop in this terminal (`cmd_run`).
- **Platforms:** macOS and Windows. Input is posted through Quartz or SendInput.
- **Tests:** `tests/test_cli_task_input.py`, `tests/test_cli_task_history.py`, `tests/test_cli_stops_on_refusal.py`, `tests/test_cli_refocus.py`, `tests/test_cli_capture_loss.py`, `tests/test_audio_cli.py`, `tests/test_confirm_typeahead.py`.

| Flag | Default | Purpose |
|---|---|---|
| shared flags | see above | |
| `--provider SPEC` | config `provider` (built-in `openrouter:anthropic/claude-haiku-5.5`) | Planner model as `vendor:model`. |
| `--decider SPEC` | config `decider` (built-in `openai:gpt-6-luna`); falls back to `local` when its key is missing | Decision model: `local`, `openai:<model>`, `gemini-decision[:<model>]`, `structured:<provider>`, `jev[...]`, `nemotron[...]`. |
| `--text TEXT` | none | The task text. |
| `--voice` | off | Listen on the microphone (needs the `voice` extra). |
| `--voice-file WAV` | none | Use a 16-bit WAV file as the microphone. A blank path exits 2. |
| `--stt SPEC` | config `stt` (built-in `openai:gpt-4o-mini-transcribe`) | Speech-to-text spec, e.g. `deepseek:asr`, `parakeet:v3`, `whisper-local`, `off`. |
| `--stt-language CODE` | config `stt_language` ("" = auto) | ISO 639-1 code (`es`, `fr`, `pt-BR`, ...) or `auto`. Sent to speech-to-text and named in the planner prompt. |
| `--dry-run` | on | Print commands and the OS events they map to; inject nothing. Mutually exclusive with `--live`. |
| `--live` | off | Inject real input. Asks you to type `live` first. Refused with a `fake:` provider, and with `--no-tap` on Windows. |
| `--yes-live` | off | Skip the interactive `live` confirmation. |
| `--max-turns N` | config `max_turns` = 0, meaning 10 with `--live` and 6 in dry-run | Turn limit. Must be 0 or more. |
| `--fps F` | config `fps` = 4.0 | Capture rate. |
| `--runs-dir DIR` | config `runs_dir` = `runs` | Where the JSONL run log is written. |
| `--no-tap` | off | Disable the user-input monitor (Esc-twice and takeover). On Windows, allowed only in dry-run. |
| `--no-confirm` | off | Never ask before sending, deleting, paying or entering credentials. Deny rules and the quit/close confirmations still apply. |
| `--quiet` | off | Hide the mapped OS events in the output. |

**Run checks:**
- With no `--text`, `--voice` or `--voice-file`, it prints `nothing to do` and exits 2.
- A local speech model that cannot run exits 2.

**Exit codes:**

| Code | Meaning |
|---|---|
| 0 | Status `done`, `asked` or `max_turns`, or `unverified` in a dry run |
| 1 | Any other status |
| 2 | Refusal or usage error |
| 130 | Ctrl+C. Held keys are released. |
| 3 | `--voice-file` only: transcription or a decision failed before an accepted request |
| 1 | `--voice-file` only: silence or background speech alone |

## `freedive doctor`

Checks permissions, keys and providers (`cmd_doctor`). It always exits 0 and lists numbered fixes.

Tests: `tests/test_doctor_ping.py`, `tests/test_doctor_local_servers.py`, `tests/test_doctor_selected_local.py`, `tests/test_doctor_data_folder.py`, `tests/test_report_width.py`, `tests/test_app_status.py`.

| Flag | Default | Purpose |
|---|---|---|
| shared flags | see above | |
| `--ping` | off | Send a tiny text request (max 20 tokens) to each provider that has a key. Charges may apply. |
| `--ping-spec SPEC` (repeatable) | the configured/default spec per provider | Ping only this spec, e.g. `gemini:YOUR_MODEL_ID`. |
| `--stt SPEC` | config `stt` | Check this speech-to-text spec instead, e.g. `whisper-local`. |
| `--stt-language CODE` | config | Same as in `run`. |

## `freedive models`

Lists a provider's public models (`cmd_models`, `src/freedive/catalog.py`). No key is sent. The list is cached for 24 h in `<data_dir>/catalog/`.
- **Exits:** 1 on a catalog error.
- **Tests:** `tests/test_catalog_cache_rows.py`, `tests/test_catalog_writes.py`, `tests/test_catalog_tested_metadata.py`.

| Flag | Default | Purpose |
|---|---|---|
| `--config PATH` | standard paths | TOML config path. |
| `--provider {openrouter,vercel}` | **required** | Which catalog to list. |
| `--vision` | off | Only models that take images. |
| `--tools` | off | Only models that call tools. |
| `--json` | off | Machine-readable output (used by the app's model picker). |
| `--refresh` | off | Fetch now instead of using the cache. |

## `freedive replay`

Prints a recorded JSONL run and its six-clock timing table (`cmd_replay`).
- **Exits 1:** no runs, an unreadable file, or an incomplete tail.
- **Tests:** `tests/test_replay.py`, `tests/test_replay_bom.py`, `tests/test_replay_path.py`, `tests/test_replay_tail.py`.

| Argument | Default | Purpose |
|---|---|---|
| `run` (positional, optional) | `runs` | A run file, or a directory (the newest `*.jsonl` is used). |

## `freedive bench`

Measures capture and provider latency, or compares Live mode with the planner (`cmd_bench`, `src/freedive/bench_live.py`).
- `bench live` on Windows exits 2 ("requires the macOS app").
- `bench capture` exits 2 when capture is unavailable.
- **Tests:** `tests/test_bench_live.py`, `tests/test_bench_client.py`, `tests/test_bench_client_startup.py`, `tests/test_bench_voiced_boundaries.py`. No test was found for `bench capture`.

| Flag | Default | Purpose |
|---|---|---|
| shared flags | see above | |
| `target` (positional) | `capture` | `capture` or `live`. |
| `-n N` | 10 | Capture samples (`capture`). |
| `--provider SPEC` | none | Also ping this provider (`capture`). |
| `--provider-n N` | 3 | Pings per provider (`capture`). |
| `--runs N` | 10 | Runs per mode (`live`). |
| `--modes LIST` | `live,planner` | Comma list: `live`, `planner`. |
| `--clients LIST` | `headless` | Comma list: `headless`, `overlay` (the client with the companion overlay). |
| `--live-provider SPEC` | `gemini-live:gemini-live-1` | Live backend. |
| `--planner SPEC` | `gemini-computer-use:gemini-3.5-flash-lite` | Provider for the planner loop. |
| `--decider SPEC` | from config | Decider for the safety gate and `check`. |
| `--stt SPEC` | from config | Speech-to-text for the planner path. |
| `--freedive PATH` | `app/build/freedive-client` | Path to the native headless client. |
| `--fixture PATH` | `app/build/FixtureApp.app` | Path to FixtureApp. |
| `--wav PATH` | generated with macOS `say` | Request WAV (16-bit mono). |
| `--timeout S` | 40.0 | Seconds per run. |
| `--pause S` | 2.0 | Seconds between runs. |
| `--out-dir DIR` | a temp dir | Logs and `results.json`. |
| `--json PATH` | none | Also copy `results.json` here. |

## `freedive serve`

Runs the brain: listens for v1 app sessions on `ws://HOST:PORT/v1/session` (`cmd_serve`, `src/freedive/server/`).

**Behaviour:**
- Exits 2 when the port is out of range, already in use, or the host cannot be resolved.
- Exits 2 on an invalid pointer lane.
- With env `FREEDIVE_EXIT_WITH_APP=1`, it exits when the parent app exits.

**Tests:** `tests/test_serve_args.py`, `tests/test_server.py`, `tests/test_app_provider.py`, `tests/test_hosted_services_disclosed_1250.py`, `tests/test_firstrun.py`.

| Flag | Default | Purpose |
|---|---|---|
| `--host HOST` | `127.0.0.1` | Bind address. |
| `--port N` | 8765 | Bind port (0-65535). |
| `--provider SPEC` | config | Planner model. |
| `--decider SPEC` | config | Decision model. |
| `--stt SPEC` | config | Speech-to-text. |
| `--config PATH` | standard paths | TOML config path. |
| `--app-provider SPEC` | none | The app's model choice. Used unless the config file or environment sets `provider`. |
| `--stt-language CODE` | config | Spoken language. |
| `--runs-dir DIR` | none | Write a JSONL timing log per app session here (sets `log_sessions`). |
| `--pointer LANE` | config `pointer` ("") | Pointer lane for `point` lines: `dexter` or `dexter:ws://host:port/ws`. |
| `--only-named-hosted` | off | Use a hosted safety checker or speech-to-text only when it was named (config, `FREEDIVE_DECIDER`/`FREEDIVE_STT`, `--decider`/`--stt`), never just because its key is set. |

## `freedive speech-model`

Downloads, checks or removes an on-device speech-to-text model (`cmd_speech_model`, `src/freedive/audio/local_speech.py`).

Output is line-based because the Mac app reads it:
- `status` prints `unavailable` or `needs-runtime`, then `<spec> ready|missing` for each model.
- `install` prints `progress 0.42` lines, then `ready` or `error <why>`. SIGTERM cancels and deletes the partial file.
- `remove` prints `missing`.

Tests: `tests/test_local_speech.py`, `tests/test_speech_model_storage.py`.

| Argument | Default | Purpose |
|---|---|---|
| `action` (positional) | required | `install`, `status` or `remove`. |
| `model` (positional, optional) | `parakeet:v3` | `parakeet:v3`, `canary:180m-flash`, `whisper:small` or `whisper:turbo`. |

## `freedive mcp`

Exposes the local brain tools as an MCP server (`cmd_mcp`, `src/freedive/mcp/__init__.py`).

| Flag | Default | Purpose |
|---|---|---|
| `--http HOST:PORT` | none (stdio) | Serve streamable HTTP instead of stdio. The host must be `127.0.0.1`. Requires env `FREEDIVE_MCP_TOKEN` (32+ printable ASCII characters, no spaces). Every request must send `Authorization: Bearer <token>`; otherwise the reply is 401. |

- **Tools:** `freedive_observe`, `freedive_run_task`, `freedive_task_status`, `freedive_tasks`, `freedive_act`, `freedive_point`, `freedive_decide`, `freedive_stop`, `freedive_set_mode`.
- **Tests:** `tests/test_server.py`, `tests/test_mcp_tool_errors.py`, `tests/test_mcp_task_outcome.py`, `tests/test_mcp_decide_label.py`, `tests/test_egress_allowlist.py`.

## `freedive update`

Checks GitHub for a signed newer release, or downloads and verifies it (`cmd_update`, `src/freedive/update.py`).
- **Exits:** 0 for any answer, 1 for `status: error`.
- **Test:** `tests/test_update.py`.

| Subcommand / flag | Default | Purpose |
|---|---|---|
| `check` | - | Say whether a verified newer release exists (one GET). |
| `download` | - | Download the installer and verify it; prints its path. |
| `--json` (both) | off | Print one JSON object. |
| `--current VERSION` (both) | this brain's version | The installed version. |
| `--platform {macos-arm64,windows-x64,linux-x86_64}` (both) | this computer | Target platform. |
| `--to DIR` (`download`) | **required** | Folder for the verified file (created 0700). |
| `--progress` (`download`) | off | JSON progress lines (`{"progress","total"}`) on stderr. |

## `freedive notes`

Per-app notes: instructions the model follows in one app only (`cmd_notes`, `src/freedive/app_notes.py`).
- **Storage:** `<data_dir>/app-notes.json` (default `~/.freedive/app-notes.json`).
- **Limits:** up to 10 apps, 5 notes each, 200 characters per note.
- **Test:** `tests/test_app_notes.py`.

| Subcommand / flag | Default | Purpose |
|---|---|---|
| `--config PATH` | standard paths | TOML config path. Goes before the subcommand. |
| `--json` | off | One JSON object `{ok, error, app, apps, enabled}`, read by Freedive.app. Goes before the subcommand. |
| `list` | the default when no subcommand is given | Show every app's notes. |
| `add APP TEXT` | - | Add a note for an app. Warns when macOS shows the app under another (localized) name. |
| `remove APP` | - | Forget every note for an app. Exits 1 if there were none. |
| `clear` | - | Forget all notes for all apps. |

## Configuration the CLI reads (not flags)

- **Config files:**
  - `~/.config/freedive/config.toml`.
  - `./freedive.toml`. This one may not set `base_urls`, `keys`, `key_envs`, `decider` or the other keys in `CWD_CONFIG_UNTRUSTED`.
- **Environment:**
  - `FREEDIVE_<FIELD>` for every config field, e.g. `FREEDIVE_PROVIDER`, `FREEDIVE_STT_LANGUAGE`, `FREEDIVE_DATA_DIR`.
  - `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL`, `FREEDIVE_POINTER_GUARD_BOX`, `FREEDIVE_DEXTER_ALLOW_CLEARTEXT`.
  - `FREEDIVE_<VENDOR>_BASE_URL` and `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL`.
  - `FREEDIVE_MCP_TOKEN`, `FREEDIVE_EXIT_WITH_APP` and `FREEDIVE_OWNER_TOKEN`.
- **Provider keys** come from env vars only (`OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `OPENROUTER_API_KEY`, `DEEPSEEK_API_KEY`, `AI_GATEWAY_API_KEY`, `OPENAI_COMPATIBLE_API_KEY`, `TYPESAFE_API_KEY`, `OLLAMA_API_KEY`, ...). They are read at call time and never written to disk. See `.env.example` and `DEFAULT_KEY_ENVS` in `src/freedive/config.py`.
