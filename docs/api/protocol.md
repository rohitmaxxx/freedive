# Brain API: WebSocket protocol, MCP tools, CLI

The brain has three API surfaces:

1. **The client–brain WebSocket protocol, v1.** The macOS, Windows and Linux clients use it.
2. **MCP tools.** Other agents use them through `freedive mcp`.
3. **The CLI.** Subcommands with machine-readable output, used by the app and by scripts.

The protocol's source of truth is `protocol/freedive-protocol.v1.json` (JSON Schema draft 2020-12, `$id` `urn:freedive:protocol:v1`), together with `protocol/README.md`. Behavior described here comes from `src/freedive/server/` unless another file is named.

---

## 1. WebSocket protocol v1

### Transport

| Item | Value | Source |
|---|---|---|
| URL | `ws://127.0.0.1:8765/v1/session`. Any other path is closed with 1008 "expected /v1/session". | `server/__init__.py` `Hub.websocket` |
| Listen address | Loopback by default (`serve --host 127.0.0.1 --port 8765`) | `cli.py` |
| Connection | One WebSocket per session; one session per client connection | `Session` |
| Message size | At most 8 MiB per message | `serve()` `max_size=8 << 20` |
| Origin | Only handshakes **without** an `Origin` header are accepted (`origins=[None]`), so web pages cannot connect | `serve()` |
| Text frames | One JSON envelope per frame | schema `$defs/Envelope` |
| Binary frames | Media with a 13-byte header | schema `x-media` |

### Envelope

```json
{"type": "computer.commands", "id": "evt_<hex>", "session": "s_<hex>", "ts": 12.345, "data": { }}
```

- `type` (required) is one of the event names below. `data` (required) is an object.
- Frames from the brain always carry `id` (`evt_` + uuid4 hex), `session` and `ts`. `ts` is seconds on the session's monotonic clock (`Session.emit`, `clock.SessionClock`).
- Client frames may leave out `id`, `session` and `ts`.
- Unknown fields are rejected by the schema (`additionalProperties: false`), and the tests enforce this. The brain itself handles unknown event types by answering `error bad_event`.

### Binary media frames

```text
header = struct ">BdI"   # kind:uint8, ts:float64 (client clock, finite, >= 0), seq:uint32 (big endian)
payload follows
```

| kind | Name | Direction | Payload | Brain handling |
|---|---|---|---|---|
| 1 | `screen_frame` | client to brain | JPEG | Decoded to check it; over 16 MP is refused. `seq` must exceed the ring's last sequence. Followed by `media.frame.meta` with the same `seq`. |
| 2 | `audio_in` | client to brain | PCM16 little endian, 24 kHz mono | Push-to-talk buffer, at most 120 s; beyond that the recording is dropped and `input.audio.end` reports it. While Live is on, goes straight to the Live backend. An odd byte count is invalid. |
| 3 | `voice_out` | brain to client | PCM16 24 kHz mono | Live model speech, only when `live.start.speak` is true. |

### Session handshake and owner proof

1. The client sends `session.create` as its first text frame, within 10 s. Anything else, invalid JSON, or a timeout closes the socket with 1008 "invalid session.create or missing consent".
2. **Owner proof** (optional). The app that started the brain sends:
   - `owner_nonce`: 32–128 alphanumeric characters, fresh for each session.
   - `owner_proof`: `hex(HMAC-SHA256(token, "freedive owner app\n" + owner_nonce))`.

   `token` is `FREEDIVE_OWNER_TOKEN`, a value of at least 32 characters that the app puts in the brain's environment. The brain reads it once and removes it from its environment (`take_owner_token`).

   The brain removes these fields from the data before anything else reads them. It compares the proof in constant time and accepts each nonce once. A legacy `owner_token` field is dropped and never accepted.
3. If the brain was started with a token and the proof fails, it closes with 1008 "this brain serves only the app that started it". A brain started without a token accepts any client as a **non-owner**.
4. The brain replies with `session.created`. For the owner it includes `owner_proof = hex(HMAC-SHA256(token, "freedive owner brain\n" + owner_nonce))`, so the app can check this is its own brain before it sends anything else. Then it sends `computer.label.updated {label: "Listening"}`.

What only the owner can do:

| Action | Non-owner behavior |
|---|---|
| Turn confirmations off (`confirmations:false`) | Can only turn them on |
| Get Drive consent | Needs config `drive_allowed = true` |
| Choose any Live provider | Must pass `safety/egress.check` |
| Use Live fallbacks freely | Fallbacks are filtered by `egress.check` |

### Modes and capabilities

- **Modes**: `dry-run` (default; always added to `modes`), `background`, `drive`, `guide`.
  - `mode` must be in `modes`.
  - `drive` needs consent.
  - Otherwise the brain raises "mode unavailable on this client" or "drive requires explicit app consent". During `session.create` this closes the socket; later it becomes `error bad_event`.
- **Capabilities**:

| Capability | Effect |
|---|---|
| `ax.query` | The brain may send `ax.query` |
| `ax.elements` | The client pushes element tables |
| `live` | Live mode |
| `voice.out` | Spoken audio out |
| `draw` | The full draw grammar is sent. Without it, only `point` and the v1 shapes. |
| `draw.visible` | The client's frames include its drawings |
| `routines` | Enables `routines.set` |

- **Capture**: `screen` (default) or `app` (Private mode, target app only). A client that names `target_app` but no `capture` gets `app`.
- **Platform**: `macos`, `windows` or `linux`. It decides which shortcuts the planner uses and which safety rules apply. If absent, the brain assumes its own OS.

### Client to brain events

| Event | Data fields (required in **bold**) | Brain behavior |
|---|---|---|
| `session.create` | `client`, `displays[]` (`id`, `width_pt`, `height_pt`, `scale`, `origin[2]`), **`modes[]`**, **`mode`**, `input_backend`, `target_app`, `capabilities[]`, `drive_consent`, `capture`, `confirmations`, `platform`, `app_notes`, `owner_nonce`, `owner_proof` | Handshake above. `app_notes:false` keeps per-app notes out of this session. |
| `input.text.append` | **`text`**, `routine_only`, `replay`, `spoken` | Starts a task. `replay:true` means a History replay: the task's origin is `model`. `spoken:true` is the app's own on-device transcript, handled like brain speech (a stop word stops); it cannot be combined with `replay`. `routine_only:true` requires an exact routine name. Otherwise `bad_event`. |
| `input.audio.end` | schema: empty | Ends a push-to-talk recording and starts transcription. Errors: `audio_busy` (still transcribing), `audio_empty` (no PCM), `audio` (too long or no speech). See the open questions about `pointer`. |
| `computer.command.results` | **`results[]`**: **`cmd_id`**, **`ok`**, **`at`** (client clock when posted), `error`, `observed` | Only the result for the command currently awaited is used; others are ignored. `observed.open` (`app`, `folder`, `url`, `draft`) and `observed.opened_app` are read for `open` lines. |
| `computer.input.nack` | **`scope`** (`user-input`, `escape` or `permission`), **`cmd_ids[]`**, **`released[]`** | `Session.stop()`. `escape` also stops Live. |
| `task.activate`, `task.dismiss`, `task.finish` | **`task_id`** (int or string) | Unknown ids are `bad_event`. On the running task: stop. `activate` restarts it (keeping its origin); `dismiss` marks it stopped and done; `finish` marks it done. |
| `confirm.reply` | **`confirm_id`**, **`approved`** | Resolves the pending `confirm.request`. Only `approved === true` counts as approval. |
| `client.state` | **`held[]`**, **`pointer`** `{x,y}`, `frontmost_app`, `frontmost_bundle`, `drive_consent`, `ax_focus` `{role,title,context,after_cmd}`, `frames_held`, `frames_held_since` | Replaces the session state. A missing `ax_focus` or `frontmost_bundle` clears it. `frames_held` pauses turns and actions. Withdrawing `drive_consent` in Drive stops the run and switches to dry-run. |
| `media.frame.meta` | **`seq`**, `width`, `height`, `display`, `scale`, `changed_rect`, `region`, `windows`, `captured` | Attached to the frame with the same `seq`. `captured` must be ≤ the frame's `ts`. |
| `live.start` | `provider`, `speak` | Answered with `live.state`. |
| `live.stop` | empty | Answered with `live.state {on:false}`. |
| `ax.result` | **`query_id`**, **`elements[]`**, `app`, `windows[]` (rects), `frame` `[w,h]` | Reply to `ax.query`, matched by `query_id`. Waits up to 2 s. |
| `ax.elements` | **`table`**, **`frame_seq`**, **`frame`**, `elements[]` (at most 150), `truncated`, `unchanged` | Accepted only from a client with a target app. Feeds `#N` element lines. |
| `memory.set` | **`text`** (at most 2,000 characters) | The user's memory for the planner, kept for this session only and never logged. Empty text clears it and the earlier-task history. |
| `routines.set` | **`routines[]`** (at most 32): `name` (at most 80 characters), `plan` `{request, target, steps[1..40]}` | Needs the `routines` capability. Replaces this session's routines; never starts a task. |
| `answer.insert` | **`text`** (1–2,000 characters) | Types the cleaned text as one gated `type` line. A run that does not end ok sends `error insert`. |
| `draw.event` | **`kind`** (`cleared`, `dismissed`, `moved`, `paused` or `resumed`), `ids[]`, `by` (`user` or `client`) | Becomes one feedback line for the planner. |

**Element (`AXElement`) fields**: `n`, **`role`**, `title`, `label`, `placeholder`, `id`, `value`, `enabled`, `help`, `ancestor`, `dialog`, `layer` (`menu`, `popover`, `sheet` or `dialog`), **`x`**, **`y`**, **`w`**, **`h`**. Secure fields are never listed.

**Routine step**: `action` is `press`, `focus`, `type` or `plan`, with `role` and `label`. A `type` step also needs `word`, the 1-based index of a word in the original request. A `plan` step has no other fields.

### Brain to client events

| Event | Data fields | When |
|---|---|---|
| `session.created` | **`session`**, **`brain`** (`"freedive/0.2"`), `provider`, `decider`, `stt`, `routines`, `voice_local`, `owner_proof` | After `session.create`. |
| `computer.label.updated` | **`label`**, `detail` | Status: `Listening`, `Thinking`, `Working`, `Paused`, `Waiting for you`, `Idle`. On `Listening` and `Paused`, clients drop pending commands and release held input. |
| `computer.safety.started` | **`cmd_id`**, `target` `{x,y,display}`, `frame_seq` | Before the gate decides. `target` is a preview for the overlay only. |
| `computer.safety.finished` | **`cmd_id`**, `outcome` (`allow`, `confirm` or `block`), `risk`, `reason`, `withdrawn` | After the gate. A second message with `withdrawn:true` comes when a previewed line was not sent. |
| `confirm.request` | **`confirm_id`**, `cmd_id`, **`summary`**, **`countdown_s`** (60) | The gate asks. No reply or a timeout counts as a denial. A client without UI must deny. |
| `computer.commands` | **`cmds[]`**, `turn`, `frame_seq` | One `WireCommand` per message in practice (`WireSink.execute`). The brain waits up to 30 s for the result. |
| `clock.report` | **`cmd_id`**, `obs`, `net`, `inf`, `line`, `disp`, `app`, `fb` (ms or null) | After each dispatched line, and again when late clocks fill in. |
| `say` | **`text`** | A `say` line, or the notice that the clipboard was replaced. |
| `ink.draw` | **`shape`** (`circle`, `rect`, `arrow`, `line`, `text` or `clear`), **`params`**, `color`, `ttl_ms` | Highlight for an `inspect` line (`rect`, 1.2 s). |
| `task.updated` | **`task_id`**, **`state`** (`active`, `queued`, `done` or `stopped`), **`title`**, `notes`, `routine`, `origin` (`user` or `model`) | Sent when a task's state, stopped flag, origin or notes change. `routine` is a candidate to save, only on successful user tasks in Private mode. |
| `error` | **`code`**, **`message`**, `speech_fallback` | See error codes below. |
| `live.state` | **`on`**, `provider`, `fps`, `audio_rate` (24000), `error` | Live started, stopped or failed. |
| `live.transcript` | **`role`** (`user` or `agent`), **`text`**, `final` | Live transcripts. |
| `live.activity` | **`who`**, **`active`**, `interrupted` | Live turn-taking. |
| `ax.query` | **`query_id`** (`ax_<hex>`), `app` | Only to clients that advertise `ax.query`. |

**`WireCommand`**:

| Field | Meaning |
|---|---|
| **`cmd_id`** | `c_` plus 12 digits, increasing per session |
| **`line`** | The command line, in the grammar of `src/freedive/commands.py` and `src/freedive/draw.py` |
| `seq`, `frame_seq` | The frame the line was planned on |
| `mode` | The session mode |
| `target` | `{x,y,display}` in frame pixels |
| `element` | `{table, n}` for `#N` lines |
| `ax_only` | The line took the gate's fast path: if AX focus fails, refuse with `ax_focus_failed` instead of clicking |
| `image` | `{png (base64), width, height}`, only for `copy X Y W H` |

### Command results and client errors

A result's `observed.via` is one of: `ax-press`, `ax-focus`, `ax-insert`, `ax-value`, `ax-confirm`, `pid-events`, `hid-events`, `dry-run`, `noop`, `overlay`.

Client `error` strings listed in the schema (`x-client-errors`):

- `stale_target`, `no_frame_mapping`, `no_target_app`, `off_target_window`, `off_target_element`
- `element_disabled`, `background_focus`, `bad_command`
- `draw_limit`, `draw_secure_field`, `draw_paused`

The brain also understands `ax_focus_failed`, `open_not_found`, `off_target_app`, `open_scheme_refused` and `open_invalid_url` (`server/dispatch.py` `RECOVERY_HINTS`, `server/session.py` `INSTANT_ERRORS`).

How the brain responds:

| Situation | Brain response |
|---|---|
| A refusal in `RECOVERY_HINTS`, in Background or dry-run | Feedback to the model; at most 2 in a row |
| `stale_target` | Wait for a newer frame |
| Any other refusal | The run is stopped |

### Error codes (`error.code`)

| Code | Cause | Source |
|---|---|---|
| `bad_event` | Any invalid event or busy session (`ValueError`, `TypeError`, `KeyError`, …). The message is always "Invalid event or busy session". | `Hub.websocket` |
| `missing_key` | The planner's key env var is not set | `dispatch.MissingKey` |
| `dry_run_only` | A scripted `fake:` model asked to act | `dispatch.DryRunOnly` |
| `audio`, `audio_busy`, `audio_empty` | Push-to-talk problems. `audio` may carry `speech_fallback: true`. | `Session.listen`, `Session.receive` |
| `timeout`, `task` | Time limit exceeded; unexpected task crash | `Session.plan`, `task_crashed` |
| `error`, `max_turns`, `stuck`, `stopped`, `unverified` | The run's `RunResult.status`, when not `done` or `asked` | `Session.plan` |
| `instant` | An instant command did not run, or its scroll was not seen | `Session.run_instant` |
| `insert` | `answer.insert` did not complete | `Session.insert_answer` |
| `agent_acting`, `acting_lock` | Another agent holds the acting lock, or the lock file cannot be opened | `safety/acting.py` |

Messages pass through `redact()` before they are sent. Close code 1008 is used for a wrong path, a bad first frame, or a failed owner check.

### Versioning

- The version is in the path (`/v1/session`) and in the schema's `x-version: 1`.
- Adding an optional field keeps v1. Removing or renaming a field, or changing its meaning, requires v2 at a new path (`protocol/README.md`).
- To change the protocol: edit the schema first, with an example; then update the brain, `app/Sources/FreediveCore/Protocol.swift`, and `clients/protocol/src/` (`lib.rs`, `brain.rs`); then run `make test-protocol`.
- `session.created.brain` is a free-form string (`"freedive/0.2"`); it is not used to negotiate versions.

### Rules every client keeps

These rules are from `protocol/README.md`; the brain does not enforce them:

- Dry-run is the default.
- Guide never acts; the client refuses input lines itself.
- Private mode binds to one process (pid plus start time) and fails closed.
- Accessibility reads only the target and never secure fields.
- Esc twice stops everything.
- Drawings never post input and are never drawn over password fields.
- A client without UI denies every `confirm.request`.

---

## 2. Control channel (brain-local)

This is used only by `freedive mcp` (`server/__init__.py` `Hub.control`, `mcp/__init__.py` `Bridge`).

- **Endpoint.**
  - POSIX: unix socket `~/.freedive/control-<port>.sock`, in a folder that must be 0700.
  - Windows: a loopback TCP port read from `~/.freedive/control-<port>.json` (`{port, token}`). Each request must include `"token"`.
- **Framing.** One JSON line in, one JSON line out, then the connection closes. 5 s read timeout.
- **Request.** `{"op": "<op>", ...args}`.
- **Response.**
  - `{"value": …}` on success.
  - `{"error": "<message>"}` on failure.
  - `{"offline": true}` when no app session is connected.
  - Error when more than one app session is connected: "connect only one app for MCP control".
- **Operations** (`Session.call`):

| Op | Arguments |
|---|---|
| `observe` | none |
| `tasks` | none |
| `task_status` | `id` |
| `set_mode` | `mode` |
| `stop` | none |
| `run_task` | `text`, `mode`, `provider`, `decider` |
| `act` | `lines` |
| `decide` | `questions` |

---

## 3. MCP tools

The MCP server is named `freedive`. It runs over stdio, or over streamable HTTP at `127.0.0.1:<port>/mcp` with `Authorization: Bearer $FREEDIVE_MCP_TOKEN`. Source: `src/freedive/mcp/__init__.py`.

| Tool | Parameters | Returns | Notes |
|---|---|---|---|
| `freedive_observe` | none | Text: JSON `{seq, label, mode, tasks}`; image: the newest frame as JPEG | Waits for a fresh frame. Refused while frames are held. |
| `freedive_run_task` | `text: str`, `mode: "dry-run"\|"background"\|"drive"\|"guide" \| null`, `provider: str \| null`, `decider: str \| null` | `{task_id, title, state, notes, origin}` | Starts the task and returns at once. The provider and decider must pass `egress.check`. Origin is always `model`. Drive needs consent from the app. |
| `freedive_task_status` | `id: int` | Task plus `outcome`: `completed`, `needs_input`, `stopped` or null | Unknown or old ids return the error "unknown task". |
| `freedive_tasks` | none | List of tasks, each with `outcome` | |
| `freedive_act` | `lines: list[str]` | List of confirmed or refused line descriptions | Each line goes through the gate in the current mode. Coordinates are JPEG pixels. Newlines inside a line are refused. |
| `freedive_point` | `instruction: str` (non-empty) | Same as `act` | Sends `point "<instruction>"`. Needs a pointer lane and a client in Private capture. |
| `freedive_decide` | `questions: list[{name, kind: "predicate"\|"choice"\|"score", instructions, options?, levels? (2–10)}]` | List of answers (`name`, `kind`, `probability`, `choice`, `probabilities`, `score`, `latency_ms`, `backend`, `confidence`) | Asks about the screen without acting. |
| `freedive_stop` | none | `{stopped: true}` | Cancels the current task and pending commands. |
| `freedive_set_mode` | `mode` | `{mode}` | Only while idle. Cannot grant Drive consent. |

If no brain is connected, the bridge uses a local `Session` that captures the screen itself and runs only in dry-run.

---

## 4. CLI as an API

Full flags are in [../architecture/backend-architecture.md](../architecture/backend-architecture.md#cli). These commands print output that other programs parse:

| Command | Output contract | Consumer |
|---|---|---|
| `freedive serve` | Startup lines on stdout: `brain python: …`, `note: …`, `brain listening on ws://HOST:PORT/v1/session (provider=… decider=…)`. Runtime log lines go to stderr. | The macOS app (brain log, readiness) |
| `freedive notes [list\|add\|remove\|clear] --json` | One ASCII JSON object `{ok, error, app, apps: {name: [notes]}, enabled}`. Exit 0 if `ok`, otherwise 1; 2 on a config error (still prints JSON). | App Settings > Privacy |
| `freedive models --provider openrouter\|vercel --json [--vision] [--tools] [--refresh]` | `{vendor, fetched_at, source, models: [{id, name, vision, tools, context, tested}]}` | The app's model picker |
| `freedive update check --json` | `{status: available\|up_to_date\|no_key\|no_build\|error, current, platform, releases_url, …}`. `available` adds `version`, `tag`, `published`, `notes_url`, `asset {name, size, sha256, team_id, publisher}`. Exit 0 for any answer, 1 for `error`. | The app's updater |
| `freedive update download --to DIR --json [--progress]` | As above with `status: downloaded` and `path`. With `--progress`, lines `{"progress": n, "total": m}` on stderr. | The app's updater |
| `freedive speech-model status` | `unavailable`, or `needs-runtime`, then `<spec> ready\|missing` per model | App Settings > Voice |
| `freedive speech-model install <spec>` | `progress 0.NN` lines, then `ready` or `error <why>`. SIGTERM cancels and cleans up. | App Settings > Voice |
| `freedive speech-model remove <spec>` | `missing` or `error <why>` | App Settings > Voice |
| `freedive replay [run.jsonl\|dir]` | Human-readable log and timing table. Exit 1 if the log ends mid-record. | People |
| `freedive doctor` | Human-readable report; always exits 0 | People, AI install agents |

## Unverified / open questions

- **Schema and code disagree on `pointer`.** The brain reads `pointer` `{x, y}` from both `input.audio.end` and `input.text.append` (`Session.receive`), and the macOS app sends `{"pointer": …}` in `input.audio.end` (`app/Sources/FreediveClient/ClientSession.swift`). But the schema defines `input.audio.end` data as `Empty` and `InputTextAppend` without `pointer`, both with `additionalProperties: false`. These docs did not check why `make test-protocol` does not catch this.
- **No shipped client sends `routines`.** The `routines` capability and `routines.set` are implemented in the brain and the protocol types (`Protocol.swift`, `clients/protocol`). No shipped client was found that advertises `routines`, so routine replay looks unused in practice.
- **`brain` version string.** `session.created.brain` stays `"freedive/0.2"` while the package is 0.3.0.
