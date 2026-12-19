# Data flow

These are step-by-step flows through the brain. Paths are under `src/freedive/` unless they start with another top-level folder. Event names come from `protocol/freedive-protocol.v1.json`. See [../api/protocol.md](../api/protocol.md) for the fields.

## 1. Session start

1. The client opens a WebSocket to `ws://127.0.0.1:8765/v1/session`.
   - The brain closes any other path with code 1008.
   - The server takes text frames of at most 8 MiB and accepts only requests without an `Origin` header (`origins=[None]`), which keeps browser pages out (`server/__init__.py` `serve`).
2. The first text frame must be `session.create`, and it must arrive within 10 s. Otherwise the brain closes with 1008 "invalid session.create or missing consent".
3. `Hub.owner_proof` takes `owner_nonce` and `owner_proof` out of the data. It checks `HMAC-SHA256(token, "freedive owner app\n" + nonce)`. Each nonce is accepted once.
   - A brain started with `FREEDIVE_OWNER_TOKEN` closes any session that fails the check.
   - A brain started by hand accepts any local client, but marks it non-owner.
4. `Session.create` (`server/session.py`) does the following:
   - validates and stores the session settings: `modes`, `mode`, `displays`, `capabilities`, `target_app`, `capture`, `confirmations`, `platform`, `app_notes`;
   - grants Drive consent only to the owner, or to any client when the config sets `drive_allowed`;
   - sends `session.created` (the `provider`, `decider`, `stt` and `voice_local` values the app shows in its disclosure, plus `owner_proof` for the owner);
   - sends `computer.label.updated` "Listening".
5. The client starts streaming JPEG frames (binary kind 1), each followed by `media.frame.meta`. It sends `client.state` whenever its state changes.
   - The brain decodes each JPEG to check it, rejecting frames over 16 megapixels.
   - Valid frames go into `FrameRing`. Sequence numbers must increase.

## 2. Request: voice or text to frames back

```mermaid
flowchart TD
    A[PTT audio: binary kind 2<br/>PCM16 24 kHz, max 120 s] --> B[input.audio.end]
    B --> C{speech heard?<br/>audio/utterance.heard_speech}
    C -- no --> E1[error audio: No speech heard]
    C -- yes --> D[early transcript or make_stt.transcribe<br/>fallback: downloaded on-device model]
    D -- fails --> E2[error audio + speech_fallback<br/>app may transcribe on device and send<br/>input.text.append spoken=true]
    D --> F[clean_transcript, is_stop?]
    F -- stop word --> STOP[Session.stop]
    F --> G[Session.start text, user=True]
    T[input.text.append] --> G
    G --> H{routine match?}
    H -- yes --> RR[routines.replay through gate]
    H -- no --> I{instant.match?}
    I -- yes --> IN[run_instant: fixed lines, no model]
    I -- no --> K[require_key, scripted check,<br/>build SessionBrain with hints]
    K --> L[TaskStore.add, task.updated, label Thinking]
    L --> M[Brain.run: turn loop]
```

### Steps in `Session.start` (`server/session.py`)

1. `idle()` checks that no other job, Live batch or stop holds the turn.
2. `validate_mode` checks that the mode is offered by the client and that Drive has consent.
3. **Routines**, for user requests only. If `routines.match()` finds a saved routine, the session must be in Private capture on the routine's target app and not in Guide.
4. **Instant commands** (`instant.py`). Phrases like "scroll down" or "next tab" become fixed lines. They run through the same gate and client acknowledgements without calling a model (`run_instant`).
5. `require_key` raises `MissingKey` when the provider's key env var is unset. The client gets error code `missing_key`.
6. A scripted provider (`fake:`) outside dry-run, Guide, or Background-with-target raises `DryRunOnly`. The client gets error code `dry_run_only`.
7. `Session.brain()` builds a `SessionBrain` with this context:
   - `WireGate` and `WireSink`;
   - the pointer lane, only in Private capture and never in Guide;
   - the element table, only with a target app;
   - per-app notes;
   - hints: the client state (without `ax_focus` and `drive_consent`), user memory, earlier tasks (within 30 min, same mode, only while memory is on), draw feedback, and `BACKGROUND_HINT`.
   - Memory and history are fenced and marked untrusted. They go in `private_hints`, which reach the prompt but never the run log.
8. A task row is added and marked active, and `self.job = asyncio.create_task(self.plan(...))` starts the run.

### Steps in `Brain.run` (`brain/loop.py`)

1. Take the acting lock, except in dry-run and Guide (`safety/acting.py`).
2. Wait for the first frame (5 s). Optionally resolve "this" or "that" with the decider's `target` question (`ground_target`).
3. **Per turn**, up to `max_turns` and within `max_seconds`:
   1. Take the newest frame and the element table for it (`ElementStore.wait_for`).
   2. Build the system prompt (`prompt.system_prompt`) and the context (`prompt.build_context`). The context holds the task, transcript, task list, notes, app notes, element table, held keys, confirmed lines, feedback, cursor and hints.
   3. Call `provider.stream(...)` with the frame(s). Each text delta passes through `StreamGuard` (de-duplication) into `LineParser`. Every complete line goes onto a dispatch queue right away.
   4. A single dispatcher handles each line in order:
      - refusals: Guide, Background global shortcuts, draw limits;
      - `point` lines go to the pointer lane;
      - every other line is sent through `SessionBrain._dispatch`.
   5. In `_dispatch`:
      1. Assign `cmd_id = c_<12 digits>`.
      2. Send `computer.safety.started`, with a `target` for point-acting lines.
      3. Gate: `assess` (started while the model is still writing), then `finalize`. `finalize` may send `confirm.request` and wait for `confirm.reply`. It sends `computer.safety.finished`.
      4. `WireSink.execute`:
         - refuses a stale target;
         - for `copy` lines, cuts the PNG from the frame;
         - sends `computer.commands` with one `WireCommand`;
         - waits up to 30 s for `computer.command.results`.
      5. Send `clock.report` with the six clocks. It is sent again when the app-response and feedback clocks fill in.
   6. A client refusal from `RECOVERY_HINTS` in Background or dry-run becomes feedback to the model, at most 2 in a row. A denial or any other error triggers the kill switch for the run.
   7. Wait for the screen to react (`_settle`, `app_response_timeout_s`). The next turn uses the newest frame plus feedback.
4. **Done.** When the model writes `done "summary"`, the decider's `step_done` judges the newest frame. A value of 0.5 or more is `done`; below that, the run continues or ends `unverified`. In live modes, after a turn that acted, `step_done` also runs alongside the next turn and can end the run early (p ≥ 0.8).
5. **End.** Held input is released however the run ends (`_let_go_bounded`, `release_all`).
   - Statuses: `done`, `asked`, `unverified`, `max_turns`, `timeout`, `stopped`, `stuck`, `error`.
   - `Session.plan` notes the result on the task, sends `error` with the status code for any failure, sends `task.updated` (with a `routine` candidate on a successful recorded user task), and sets the label to "Listening".

## 3. Modes

| Mode | What the client does | Brain behavior | Source |
|---|---|---|---|
| `dry-run` (default) | Plans each event, posts nothing (`observed.via: "dry-run"`) | `WireGate.live=False`: confirms are reported, never asked. `risk_check=off` is honored. No acting lock. Turn limit 6. | `server/dispatch.py`, `brain/loop.py` |
| `background` | Posts input to the target app's process. The user's pointer stays put. | Acting lock. Risk check always on. Global and system shortcuts are refused (`BrainConfig.background`). `BACKGROUND_HINT` is added on macOS. Recoverable client refusals become feedback. | `server/session.py` `brain()`, `brain/loop.py` |
| `drive` | Real mouse and keyboard | Needs `drive_consent` (from the owner, or `drive_allowed` in config). Turn limit 10. In Private capture, system shortcuts are refused (`private_drive`). If a `client.state` withdraws consent, the run stops and the session falls back to dry-run. | `server/session.py` `drive_consent`, `validate_mode` |
| `guide` | Draws and points only; refuses every input line itself | Uses the Guide prompt. Only `GUIDE_VERBS` (`say`, `done`, `note`, `task`, `wait`, `inspect`, show and draw verbs). No pointer lane, no acting lock. Keeps the last 6 question-and-answer pairs. | `brain/loop.py` `refuses`, `WireSink.execute` |

**Private capture** (`capture: "app"` with a `target_app`) is set separately from the mode. Frames show only the target app's windows, and the client fails closed. Only in Private capture does the brain accept `ax.elements` tables and enable the pointer lane (`Session.private_capture`, `Session.pointer`).

## 4. Live mode

`live.start` leads to `Session.live_start` (`server/session.py`):

1. Live is refused when voice is configured to stay on this Mac (`voice_stays_local`). The session answers `live.state {on:false, error}`.
2. The provider is chosen: the owner's choice, or `egress.check` for other clients. On a connection failure, same-company fallbacks are tried (`live.fallbacks`).
3. `LiveAgent` connects the realtime backend and the `Resolver` (accessibility query, then grounding model). The session answers `live.state {on:true, provider, fps, audio_rate: 24000}`.
4. While Live is on:
   - Audio binary frames (kind 2) go straight to the Live backend.
   - Frames go out at about 1 fps.
   - The model's tool calls run as follows: `act` and `draw` through `Session.live_act` (same gate and client path), `find` through the Resolver, `check` through the decider, `task delegate` through the planner as a background task.
   - Transcripts arrive as `live.transcript` and turns as `live.activity`. Spoken audio (opt-in, `speak:true`) comes back as binary kind 3.
5. `live.stop`, or `computer.input.nack` with scope `escape`, ends it.

## 5. Direct paths

| Path | Flow |
|---|---|
| MCP `freedive_act` | Control socket, then `Session.call("act")`, then `SessionBrain.raw(lines)`. Each line is parsed against the current frame and element table and goes through the same `_dispatch`. |
| MCP `freedive_run_task` | `egress.check` on the provider and decider, then `Session.start(..., user=False)`. Returns at once; poll with `freedive_task_status`. |
| MCP `freedive_decide` | The decider answers about the newest frames. The label shows "Thinking" while it waits. |
| `answer.insert` | `Session.insert_answer`: control characters are stripped and whitespace collapsed, then one `type "…"` line goes through the gate. In Private Drive, the target must be in front. A run that does not end ok sends `error insert`. |
| CLI `freedive run` | `Capturer` (local screen capture), then `Brain`, then the local `Executor` (`DryRunBackend`, or Quartz/SendInput with `--live`). Confirmations go through `terminal_confirm`. The run is logged to `runs/<session>.jsonl`. |

## 6. Stop, pause and interrupt paths

| Trigger | Path | Effect |
|---|---|---|
| Esc twice (app) | Client sends `computer.input.nack {scope:"escape"}` | `Session.stop()` and `live_stop()` |
| User takes over, or a permission is lost (app) | `computer.input.nack {scope:"user-input"\|"permission"}` | `Session.stop()` |
| Spoken stop word ("stop", "arrête", …) | `audio/utterance.is_stop`, then `Session.stop()` | Stops even during a running task |
| Task list action | `task.activate`/`task.dismiss`/`task.finish` on the current task | `stop()`, then restart, mark stopped, or mark done |
| Drive consent withdrawn | `client.state.drive_consent=false` in Drive | `stop()`; mode becomes `dry-run` |
| MCP `freedive_stop` or Live `task stop` | `Session.call("stop")` | `stop()` |
| Frames held | `client.state.frames_held` | No turn starts. Live and MCP refuse to act. A run gives up after `frames_held_max_s` (30 s). |
| Time and turn limits | `max_seconds` (asyncio timeout), `max_turns`, repeat guard, three refused turns | Status `timeout`, `max_turns` or `stuck` |
| Disconnect | `Hub.websocket` `finally`, then `Session.close()` | Stops jobs, closes Live and the task store |
| CLI Esc twice | `UserInputMonitor`, then `KillSwitch.trigger` | Run status `stopped` |
| CLI user input | `Brain.interrupt` | Held input is released. The run waits until the user has been idle for 1.5 s, then continues with feedback ("The user interrupted"). `--live` refuses to start without the monitor. |
| Ctrl+C | `KeyboardInterrupt` | Kill switch, held keys released, exit 130 |

What `Session.stop()` does:

1. Drops pending audio.
2. Cancels Live tools and waits for them for at most 2 s.
3. Sets `fresh_after`, so the next action waits for a frame newer than the stop.
4. Cancels the transcription and the job.
5. Marks the current task stopped and done.
6. Sends the label "Paused" and `task.updated`.

Clients drop pending commands and release held input on "Paused" and on "Listening".

## 7. What data leaves the machine, and to whom

The brain has no telemetry or analytics endpoint. Run logs are local (`telemetry.py`). Data leaves only to the services in the table below. Each one is configured by the user or chosen by the app.

| Destination | Data sent | When | Source |
|---|---|---|---|
| Planner provider (`provider`) | System prompt; task text; transcript; JPEG frame(s); element table of up to 150 elements, including element values cut to 60 characters (`elements.py` `MAX_ELEMENTS`, `PROMPT_VALUE_CHARS`); per-app notes for the target or front app; user memory and earlier tasks (when the app sends memory); client state hint | Every planner turn | `brain/prompt.py`, `elements.py`, `server/session.py` |
| Decider (`decider`) | The proposed line, the target element description, task context, the newest frame. A `nemotron` decider gets text only. | Each mutating line not on the fast path; `done` checks; replan and target questions | `safety/gate.py` `risk()`, `brain/loop.py` |
| Speech-to-text (`stt`) | The push-to-talk recording as WAV, plus the language code | Each push-to-talk with speech. Silence is never sent. | `audio/stt.py`, `audio/utterance.py` |
| Live model (`live_provider`) | Microphone audio, frames at about 1 fps, tool results | While Live is on | `live/*.py` |
| Grounder (`grounder`) | Newest frame and the target description | When Live `find` or `act @"…"` misses in the accessibility tree | `live/resolve.py` `ProviderGrounder` |
| Dexter pointer server | Target-app frames only (Private capture), a virtual cursor, the instruction | Per `point` line | `point/dexter.py` |
| Codex CLI (ChatGPT plan) | The local Codex process gets the prompt and frames and sends them to OpenAI under the user's ChatGPT sign-in | Every planner turn with `chatgpt:` | `providers/chatgpt.py` |
| OpenRouter, Vercel catalog | A plain GET with no key, cookie or prompt | `freedive models` (24 h cache) | `catalog.py` |
| GitHub | A GET for releases; manifest, signature and installer downloads | Only when the user asks for an update check or download | `update.py` |
| Hugging Face | GET of pinned model files | `freedive speech-model install` | `audio/local_speech.py` |

### Controls on egress

- **`keep_local`** (`safety/egress.py`). A local planner keeps the default decider and speech-to-text local unless the user named hosted ones.
- **`--only-named-hosted`**. Every decider and speech-to-text must be named explicitly.
- **`egress.check`**. Callers cannot redirect frames to an unconfigured provider.
- **The app's key handling.** The app passes only the keys saved in it and strips inherited `*_API_KEY` variables (`BrainLaunch.childEnvironment`).
- **Base URL rules.** Base URLs may not embed credentials or use cleartext to remote hosts (`config.check_base_url`).
- **Local Whisper.** It must be loopback (`audio/stt.loopback_url`).
- **Dexter.** Cleartext `ws://` to a remote Dexter host is refused unless `dexter_allow_cleartext` is set (`point/__init__.py`).
- **Proxies.** Loopback HTTP and WebSocket connections bypass system proxies (`config.ws_proxy`, `providers/_http.py`).

### Redaction (`redact.py`)

Before any error is shown, logged or sent to a client, `redact()` replaces:

- the value of every configured key env var, plus names ending in `_API_KEY`, `_KEY`, `_TOKEN` or `_SECRET`, at least 8 characters long;
- `Bearer` and `Basic` tokens and other `Authorization` schemes;
- `user:pass@` in URLs;
- system proxy passwords.

`redact_provider_text` also removes long key-like tokens from provider error bodies. It keeps request ids such as `req_…` and `gen-…`. Only the first 64 KiB of a text is scanned.

### Privacy guard (`privacy.py`)

`FrameGuard` drops frames that show lit pixels outside the target's window rectangles. Only `bench_live.py` installs it; production sessions do not. Private-mode isolation is enforced by the client's per-frame window mask.

### Local logs (`telemetry.py`)

Logs are JSONL with `t`, `type` and fields. They record sizes and timestamps of frames, never the pixels. **Typed text is stored**, so `runs/` is private: the folder is created with mode 0700 and files with 0600.

## Unverified / open questions

- These docs did not check how the Windows and Linux clients map their own Esc and user-input handling onto `computer.input.nack` scopes. The protocol requires it.
