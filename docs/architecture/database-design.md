# Data storage design

Freedive has no database server and no remote storage. Everything it keeps is local:

- files under a few folders in the user's home directory;
- one SQLite file, written only by the CLI `run` command;
- the macOS Keychain and UserDefaults, owned by the app;
- in-memory state that ends with the session.

This page lists every store, its schema where the code defines one, and who reads and writes it.

`freedive doctor` prints the data folder's privacy, whether it is writable, and the size and health of each store it knows (`src/freedive/datadir.py` `report()`). That report only reads; it never changes a file.

## Overview

| Store | Path | Format | Writer | Reader | Retention |
|---|---|---|---|---|---|
| Data folder | `~/.freedive/` (`Config.data_dir`, `FREEDIVE_DATA_DIR`) | directory, created with mode 0700 | brain | brain | permanent |
| Per-app notes | `<data_dir>/app-notes.json` (+ `.lock`) | JSON v1 | `freedive notes` (the app calls it with `--json`) | brain (planner prompt), app | until removed; the file is deleted when empty |
| Task store (CLI) | `<data_dir>/tasks.sqlite` | SQLite | `freedive run` only | `freedive run`, `doctor` | permanent, never pruned |
| Task store (server) | in memory (`:memory:`) | SQLite | `Session` | `Session`, MCP | ends with the WebSocket session |
| Model catalog cache | `<data_dir>/catalog/<vendor>.json` | JSON | `freedive models` | `freedive models` | 24 h fresh; a stale copy is used when offline |
| Run and timing logs | `<runs_dir>/<YYYYMMDD-HHMMSS-xxxxxx>.jsonl`, or `<runs_dir>/s_<hex>.jsonl` for server sessions | JSONL | `freedive run` (always), `serve --runs-dir` | `freedive replay` | never pruned |
| Control channel | `~/.freedive/control-<port>.sock` (POSIX), `~/.freedive/control-<port>.json` (Windows) | unix socket / JSON | `freedive serve` | `freedive mcp` | while the brain runs; the Windows file is removed on exit |
| Acting lock | `~/.freedive/acting.lock` (fixed path, ignores `data_dir`) | empty file with flock / msvcrt lock | any acting run | any acting run | file stays; the lock is released on close |
| On-device speech models | macOS: `~/Library/Application Support/Freedive/models/<model>/`; other OSes: `~/.freedive/models/<model>/`; override with `FREEDIVE_MODELS_DIR` | ONNX files, vocab, config | `freedive speech-model install` | brain (`audio/local_speech.py`) | until `speech-model remove` |
| Update downloads | `--to DIR` (created 0700) | installer file | `freedive update download` | the app's installer | the caller's choice |
| App readiness | `~/Library/Application Support/Freedive/readiness.json` | JSON v1 | the macOS app (`InputReadiness.swift`) | `freedive doctor` (`app_status.py`) | overwritten on each check |
| Keychain | login Keychain, service `ai.freedive.app`, account = env var name | generic passwords | the macOS app | the app, which passes them to the brain as env vars | until the user removes them |
| UserDefaults | domain `ai.freedive.app` (key `provider`, and others) | plist | the macOS app | the app; `doctor` runs `defaults read ai.freedive.app provider` | permanent |
| Config | `~/.config/freedive/config.toml`, `./freedive.toml`, or `--config` | TOML | the user | brain | the user's own |

## Brain-owned stores

### Data folder `~/.freedive/`

- Default: `Path.home() / ".freedive"` (`config.py`). A blank value is a `ConfigError`.
- The working-directory config cannot set it (`CWD_CONFIG_UNTRUSTED`).
- `server.socket_path` requires the folder to be owned by the user with mode 0700. A folder that others can read but not write is tightened to 0700. Anything looser makes the brain raise `PermissionError("~/.freedive must be private (0700)")`.
- `datadir._privacy` reports the folder as "private" or "shared" from its owner and mode.

### `app-notes.json`

Source: `src/freedive/app_notes.py`.

```json
{
  "version": 1,
  "apps": {
    "Mail": ["Sign emails with Best, Sam"]
  }
}
```

| Rule | Value |
|---|---|
| Apps | at most 10 (`MAX_APPS`) |
| Notes per app | at most 5 (`MAX_LINES`) |
| Characters per note | at most 200, printable, one line (`MAX_CHARS`) |
| App name | at most 256 characters, printable |
| Matching | `app_key()` ignores case, spaces and a trailing `.app`/`.exe` |
| Writes | atomic: a temp file from `mkstemp` (mode 0600), then `os.replace`, under an exclusive lock on `app-notes.json.lock` (0600) |
| Reads | `for_app()` never raises. A broken file means no notes. |
| Use | sent to the planner only for the session's target app or the reported front app, and only when `app_notes` is true in both config and session |

### `tasks.sqlite`

Source: `src/freedive/tasks/__init__.py`. Written by `freedive run` (`cli._run_async`: `TaskStore(Path(cfg.data_dir) / "tasks.sqlite", session=tele.session_id)`). The server's `Session` uses `TaskStore()` with no path, which means an in-memory database.

```sql
CREATE TABLE IF NOT EXISTS tasks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('active','queued','done')),
  created REAL NOT NULL,   -- epoch seconds
  updated REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS notes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  task_id INTEGER,         -- NULL: unassigned note
  text TEXT NOT NULL,
  created REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  task_id INTEGER,
  session TEXT,            -- telemetry session id
  kind TEXT NOT NULL,      -- task_add | task_activate | task_done
  text TEXT NOT NULL,
  created REAL NOT NULL
);
```

- At most one task is `active`; adding or activating a task moves the others to `queued`.
- In memory, the store adds an index `notes_by_task`.
- The server passes `next_id`, a per-process random id block (`server/__init__.py` `_task_id_start`). Ids are therefore never reused across reconnects or brain restarts.
- No migration, no pruning.
- `datadir._tasks_problem` opens the file read-only to check `SELECT count(*) FROM tasks`.
- The task "state" `stopped` seen on the wire is not stored here. It lives in the session's in-memory `stopped` set.

### `catalog/<vendor>.json`

Source: `src/freedive/catalog.py`. The vendor is `openrouter` or `vercel`.

```json
{
  "fetched_at": 1765800000.0,
  "models": [
    {"id": "anthropic/claude-haiku-5.5", "name": "…", "vision": true, "tools": true, "context": 200000}
  ]
}
```

- A cache younger than 24 h (`TTL_S`) is used without a network call, unless `--refresh` is passed.
- On a network failure, any cached copy is used and its date is shown.
- Rows are validated on read: `id` and `name` are strings, `vision` and `tools` are bools, `context` is an int of 0 or more.
- `tested` is not stored. It comes from the packaged `tested_models.json` on each load.
- Writes are atomic: a temp file, then `os.replace`.

### Run logs (`runs_dir`)

Source: `src/freedive/telemetry.py`.

- One JSONL file per session. The folder is created 0700 and files 0600; append-only.
- Each line is `{"t": <session seconds>, "type": "<event>", …fields}`.
- Event types include `session`, `turn`, `turn_done`, `timing`, `run_done`, `task_start`, `stt_early`, `done_check`, `early_done`, `turn_retry`, `interrupt`, `rejected`, `refocus`, `provider_error`, `frames_held` and `type_too_long`. See `_log`/`event` calls in `brain/loop.py` and `server/session.py`.
- A `timing` record is `ActionTiming.to_dict()`:

| Field | Meaning |
|---|---|
| `turn`, `index`, `command` | which line |
| `frame_t`, `request_t`, `headers_t`, `line_start_t`, `line_done_t`, `dispatched_t`, `app_response_t`, `feedback_t` | session-clock marks |
| `extra` | other details |
| `clocks` | `observation`, `transport`, `inference`, `dispatch`, `app_response`, `feedback`, `line` in ms |

- The `session` record from `run` carries `version`, `live`, `provider`, `decider` and `config` (`Config.public_dict()` without `key_envs`/`base_urls`).
- Frames are never stored. **Typed text is stored.** Memory and earlier-task hints are kept out (`Brain.private_hints`). Instant-command timings drop their arguments (`Session._log_instant`).
- `freedive replay` reads these files with `iter_run()`, which tolerates an unterminated last line.

### Control channel files

Source: `src/freedive/server/__init__.py`.

- **POSIX**: `~/.freedive/control-<port>.sock` (`asyncio.start_unix_server`). Access control is the 0700 folder.
- **Windows**: `~/.freedive/control-<port>.json`, written atomically, contains `{"port": <loopback port>, "token": "<64 hex>"}`. A new random token is made on each run. The brain checks the token on every request and deletes the file on exit.
- The default port 8765 comes from `FREEDIVE_PORT` on the MCP side.

### `acting.lock`

Source: `src/freedive/safety/acting.py`.

- `~/.freedive/acting.lock`, mode 0600, always under the home directory so `--data-dir` cannot pick another lock.
- `fcntl.flock(LOCK_EX|LOCK_NB)` on macOS and Linux; `msvcrt.locking` on byte 0 on Windows.
- Held for the whole of any run that posts real input. A crashed process releases it at once.

### On-device speech models

Source: `src/freedive/audio/local_speech.py`.

| Spec | Folder | Upstream repo (pinned revision) |
|---|---|---|
| `parakeet:v3` | `parakeet-tdt-0.6b-v3-int8` | `istupakov/parakeet-tdt-0.6b-v3-onnx` |
| `canary:180m-flash`, `whisper:small`, `whisper:turbo` | see `MODELS` | see `MODELS` |

- Each file has an expected size and SHA-256. A file gets its final name only after its hash matches; `.part` temp files are deleted.
- `installed()` checks sizes only.
- On macOS, install first tries to copy matching files from another app's folder, `~/Library/Application Support/com.pais.handy/models` (the Handy app). The copies are hash-checked like downloads.

## App-owned stores the brain reads

### `readiness.json`

Read by `src/freedive/app_status.py`, written by `app/Sources/FreediveCore/InputReadiness.swift` at launch and on each request. It holds no keys and no request text.

| Field | Type | Required | Meaning |
|---|---|---|---|
| `version` | int, must be `1` | yes | schema version |
| `checked_at` | ISO-8601 string | yes | when the app checked |
| `screen_recording` | bool | yes | Screen Recording granted to the app |
| `accessibility` | bool | yes | Accessibility granted |
| `microphone` | string: `allowed`, `not-asked`, `denied`, `restricted` | yes | microphone status |
| `app_path` | string | no | where the app runs from |
| `talk_shortcut_problem` | string | no | why the talk shortcut fails |

A file that is missing or does not match these types is treated as "no check recorded".

### Keychain and UserDefaults

- **Keys.** The app stores provider keys as generic passwords with service `ai.freedive.app` (override with `FREEDIVE_KEYCHAIN_SERVICE` for `doctor`) and account set to the env var name, for example `OPENROUTER_API_KEY` (`cli.py` `APP_ID`, `KEY_ENV_FOR`).
  - The app passes them only to the brain it starts, as environment variables (`BrainLaunch.childEnvironment`).
  - The brain never reads the Keychain. `doctor` runs `security find-generic-password -s ai.freedive.app -a <ENV>` without `-g`/`-w`, so it learns only whether an item exists and never sees the value (`cli.app_selection`).
- **Settings.** `doctor` reads the app's chosen provider with `defaults read ai.freedive.app provider`. The values are the app's provider names: OpenRouter, OpenAI, Anthropic, Gemini, DeepSeek, Vercel AI Gateway, Local, Demo (`cli.APP_PROVIDERS`). The brain reads no other UserDefaults keys.

## App-only stores

These are written and read by the Swift app, not the brain. They are listed so the picture is complete; their schemas are outside the brain's scope.

| Path | Purpose (source) |
|---|---|
| `~/Library/Application Support/Freedive/history.json` | Task history list (`FreediveApp/AppState.swift` `HistoryStore`, `[TaskRecord]`) |
| `~/.freedive/memory.json` | User memory: `version`, `tasks`, `preferences`; at most 12 entries each, 200 characters each (`FreediveCore/Memory.swift`). It reaches the brain only as a `memory.set` message (at most 2,000 characters), which the brain keeps in memory and never writes to disk. |
| `~/Library/Application Support/Freedive/brain.json` | `{python, root}` of a source install, written by `make app` (`FreediveClient/BrainProcess.swift`) |
| `~/Library/Application Support/Freedive/update-state.json`, `Freedive-previous.app` | Update install state and rollback copy (`FreediveCore/UpdateInstall.swift`) |
| `~/Library/Application Support/Freedive/manual-accessibility.json` | Secure-field mask state (`FreediveApp/main.swift`) |
| `~/Library/Logs/Freedive/brain.log`, `brain.1.log` … `brain.3.log` | The brain's stderr, rotated on each start (`FreediveCore/BrainLogs.swift`) |
| `~/Library/Application Support/Freedive/signing-keychain.pass`, `~/Library/Keychains/freedive-signing.keychain-db` | Local code-signing identity for `make app` (`Makefile` `forget-signing`) |
| `~/.freedive/client-consent.json` | The Windows and Linux clients' record of accepted hosted services (README, "What leaves your computer") |

## In-memory session state (not persisted)

Held by `server/session.py` `Session` and lost on disconnect:

| State | Lifetime and limits |
|---|---|
| Frame ring | `ring_size` frames |
| Element tables | per session |
| Task store | per session |
| `stopped` and `asked` sets | per session |
| User memory | at most 2,000 characters |
| Earlier-task history | 6 tasks, 30-minute lifetime, same mode only; cleared when memory is cleared |
| Guide history | 6 question-and-answer pairs |
| Routines | at most 32, supplied by the client in `routines.set` |
| Acknowledged-action times | at most 200 |
| `TypedLine` | the session's typed text since the last Return, for the gate |
| Owner nonce set | per brain process (`Hub._nonces`), so each nonce is accepted once |

## Unverified / open questions

- **The doctor report looks in the wrong place for logs.** `datadir.stores()` reports `<data_dir>/runs/`, but `Config.runs_dir` defaults to `runs` relative to the working directory, not to the data folder. CLI logs therefore usually land outside what `doctor` reports.
- The Windows and Linux clients' `client-consent.json` schema was not read. Its path comes from the README.
- These docs did not check whether the app's `history.json` has its own size cap or pruning.
