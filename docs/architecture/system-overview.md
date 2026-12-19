# System overview

Freedive is a voice-and-screen computer-use agent. It is a rebranded copy of the MIT-licensed project Freefall; the code and behavior are the same. A user says or types a request. A planner model looks at the screen and writes one command per line (`click 412 230`, `type "hello"`, `press cmd+t`). Each line goes through a safety gate, and the OS client runs it. New frames come back, and the loop repeats until the model writes `done`.

This page shows the parts and how they connect. The other pages go deeper:

| Page | Covers |
|---|---|
| [backend-architecture.md](backend-architecture.md) | The Python brain: packages, CLI, config, safety gate, MCP, updates |
| [data-flow.md](data-flow.md) | Step-by-step flows, modes, what leaves the machine, stop paths |
| [database-design.md](database-design.md) | Every file, Keychain item and cache that is persisted |
| [integrations.md](integrations.md) | Model providers, speech-to-text, pointer lane, GitHub, MCP |
| [../api/protocol.md](../api/protocol.md) | The WebSocket protocol, MCP tools, the CLI as an API |

## Components

| Component | Language | Location | Role |
|---|---|---|---|
| Brain | Python 3.11+ | `src/freedive/` | Plans with a model, runs the safety gate, keeps the session state, and serves clients over WebSocket. It can also run alone from the CLI (`freedive run`), where it captures the screen and posts input itself. |
| macOS client | Swift | `app/Sources/FreediveApp`, `FreediveCore`, `FreediveClient`, `freedive-client` | The menu bar app (`Freedive.app`, bundle ID `ai.freedive.app`). It captures the screen, reads accessibility, posts input, shows the overlay and confirmations, stores keys in the Keychain, and starts its own brain. `freedive-client` is a headless client used by tests and benches. |
| Windows client | Rust | `clients/windows/` (`freedive-windows` binary) | The same job as the macOS client: capture, UI Automation, SendInput. Preview. |
| Linux client | Rust | `clients/linux/` (`freedive-linux` binary, AppImage) | Capture (X11 or the ScreenCast portal), AT-SPI, input. Preview. |
| Shared Rust crates | Rust | `clients/protocol`, `clients/core` | The wire types and the client-side session, safety and privacy logic. |
| Partial Rust brain | Rust | `clients/brain/{gate,lines,pycompat}` | Ports of the safety gate's rules and the line grammar, checked for parity against Python (`make test-gate-parity`, `make test-lines-parity`). It does not run as a brain. |
| Protocol | JSON Schema | `protocol/freedive-protocol.v1.json`, `protocol/README.md` | The contract between the brain and every client. Tests check all implementations against it. |
| Website | Static HTML | `docs/` (`index.html`, `install.sh`, landing pages) | The project site and the `curl … \| sh` installer script. |

Sources: `clients/MONOREPO.md`, `app/Sources/`, `clients/Cargo.toml`, `Makefile`.

## How the parts connect

```mermaid
flowchart LR
    subgraph Client["OS client (macOS app / Windows / Linux)"]
      CAP[Screen capture<br/>JPEG frames]
      MIC[Push-to-talk audio<br/>PCM16 24 kHz]
      AX[Accessibility reader<br/>target app only]
      EXEC[Input executor<br/>+ overlay, confirmations]
    end
    subgraph Brain["Python brain (freedive serve)"]
      HUB[server.Hub<br/>ws://127.0.0.1:8765/v1/session]
      SES[server.Session<br/>one per connection]
      PLAN[brain.Brain loop<br/>streamed line parser]
      GATE[safety.SafetyGate<br/>rules + decider risk]
      STT[audio.stt<br/>speech-to-text]
      LIVE[live.LiveAgent]
      CTRL[Control socket<br/>~/.freedive/control-8765.sock]
    end
    MCP[freedive mcp<br/>stdio or HTTP 127.0.0.1:8766] --> CTRL
    CAP -- binary kind 1 --> HUB
    MIC -- binary kind 2 --> HUB
    AX -- ax.elements / ax.result --> HUB
    HUB --> SES --> PLAN --> GATE
    SES --> STT
    SES --> LIVE
    GATE -- computer.commands --> EXEC
    EXEC -- computer.command.results --> HUB
    PLAN <--> PROV[(Model provider<br/>planner)]
    GATE <--> DEC[(Decider<br/>risk / done checks)]
    STT <--> SPEECH[(Speech-to-text<br/>hosted or local)]
    LIVE <--> LM[(Live realtime model)]
    CTRL --> SES
```

## Process model

| Process | Started by | Listens on | Notes |
|---|---|---|---|
| Brain (`python -m freedive.cli serve`) | The macOS app, per launch | `ws://127.0.0.1:8765/v1/session` (WebSocket) and a control socket at `~/.freedive/control-8765.sock` (POSIX) or a loopback TCP port named in `~/.freedive/control-8765.json` (Windows) | The app passes `--host 127.0.0.1 --port 8765 --app-provider <spec>` (`app/Sources/FreediveCore/BrainLaunch.swift`). `make brain` or `freedive serve` starts one by hand. |
| macOS app | The user | none | It starts the brain with a child environment: Keychain keys as env vars, `FREEDIVE_APP_KEYS` (the key names only), `FREEDIVE_OWNER_TOKEN` (a fresh random 32-byte hex value), `FREEDIVE_EXIT_WITH_APP=1` and `PYTHONUNBUFFERED=1`. It also strips any inherited `*_API_KEY` variables (`BrainLaunch.childEnvironment`). |
| MCP server (`freedive mcp`) | An MCP host (Claude Code, Cursor, …) | stdio, or `http://127.0.0.1:8766/mcp` with `--http` | It connects to the running brain's control socket. With no brain running, it starts an in-process session that captures the screen itself and runs only in dry-run (`src/freedive/mcp/__init__.py`). |
| CLI run (`freedive run`) | The user | none | A standalone brain. It captures the screen (`capture/`), posts input (`act/`) only with `--live`, and asks for confirmations in the terminal. |

Lifetime rules:

- **The brain exits with the app.** With `FREEDIVE_EXIT_WITH_APP=1`, a thread reads stdin. When the app closes the pipe, or crashes, the brain sends itself SIGTERM (`cli.exit_with_app`).
- **Only the owner can connect.** A brain started with `FREEDIVE_OWNER_TOKEN` accepts only WebSocket sessions whose `session.create` proves the token with HMAC. It closes every other session with code 1008 (`server/__init__.py` `Hub.websocket`).
- **One agent acts at a time.** Any run that posts real input holds an exclusive file lock on `~/.freedive/acting.lock` (`safety/acting.py`).
- **The brain log is the stderr stream.** The app writes the brain's stderr to `~/Library/Logs/Freedive/brain.log` and rotates it to `brain.1.log` … `brain.3.log` (`app/Sources/FreediveCore/BrainLogs.swift`).

## Request lifecycle

```mermaid
sequenceDiagram
    autonumber
    participant U as User
    participant C as Client (app)
    participant S as Session (brain)
    participant P as Planner model
    participant G as SafetyGate + Decider
    U->>C: hold talk key / type
    C->>S: binary audio frames, input.audio.end (or input.text.append)
    S->>S: speech-to-text, instant-command match
    S-->>C: task.updated (active), computer.label.updated "Thinking"
    loop each turn (max_turns, max_seconds)
        S->>P: system prompt + context + newest JPEG frame
        P-->>S: streamed text
        loop each complete line
            S-->>C: computer.safety.started {cmd_id, target?}
            S->>G: rules, then risk score (concurrent with streaming)
            alt confirm
                S-->>C: confirm.request
                C->>S: confirm.reply
            end
            S-->>C: computer.safety.finished {outcome}
            S-->>C: computer.commands {cmd_id, line, mode}
            C->>S: computer.command.results {ok, at, observed}
            S-->>C: clock.report
        end
        C->>S: new frames (binary kind 1 + media.frame.meta)
    end
    S->>G: step_done check on "done"
    S-->>C: task.updated (done), label "Listening"
```

## Tech stack

| Area | Technology | Version (pinned in `pyproject.toml`) |
|---|---|---|
| Brain language | Python | `>=3.11`. Local speech needs 3.12 or 3.13. |
| Package | `freedive` 0.3.0, setuptools build | `setuptools==84.2.1` |
| WebSocket server and clients | `websockets` | 15.0.1 |
| SOCKS proxy for WebSockets | `python-socks` | 3.2.2 |
| HTTP to providers | `httpx` (no vendor SDKs) | 0.29.0 (`httpcore` 1.0.9, `h11` 0.16.0, `anyio` 4.16.0) |
| MCP server | `mcp` (FastMCP), `starlette`, `uvicorn`, `sse-starlette` | 1.30.0, 1.10.0, 0.57.0, 3.8.0 |
| Validation | `pydantic`, `pydantic-settings`, `jsonschema` | 2.14.4, 2.16.4, 4.26.0 |
| Images | `pillow` | 13.0.0 |
| Screen capture (portable) | `mss` | 10.2.0 |
| macOS bindings | `pyobjc-*` (Cocoa, Quartz, ScreenCaptureKit, ApplicationServices, AVFoundation, CoreMedia, CoreAudio, CoreText) | 13.1 |
| Update signatures | `cryptography` (Ed25519) | 51.0.1 |
| Pointer-lane wire format | `msgpack` | 1.2.4 |
| Windows MCP dependency | `pywin32` | 312 |
| Microphone (optional `voice` extra) | `sounddevice` | 0.5.6 |
| On-device speech (optional `local-stt` extra) | `onnx-asr`, `onnxruntime`, `numpy` | 0.13.0, 1.23.2, 2.5.5 |
| Tests (optional `dev` extra) | `pytest`, `coverage` | 9.2.0, 7.18.0 |
| Lint and types | ruff (line length 120, py311), mypy (report only) | configured in `pyproject.toml` |
| macOS client | Swift, Swift Package Manager | `app/Package.swift` |
| Windows and Linux clients | Rust, toolchain 1.98.1 (`Makefile` `RUST_TOOLCHAIN`) | exact pins in `clients/Cargo.toml` and `Cargo.lock` |

All dependencies are pinned exactly, on purpose: the tool injects input into the user's computer (comment in `pyproject.toml`).

## Where state lives

There is no database server and no cloud backend. State is local:

- **The brain's data folder, `~/.freedive/`** (`Config.data_dir`): per-app notes (`app-notes.json`), the model catalog cache (`catalog/`), the acting lock, the control socket, on-device speech models on Windows and Linux (`models/`), and `tasks.sqlite`. Only the CLI `run` command writes `tasks.sqlite`; the server keeps its task store in memory.
- **The app's folder, `~/Library/Application Support/Freedive/`**: `readiness.json`, `history.json`, `brain.json`, `update-state.json`, and the speech models on macOS (`models/`).
- **Logs**: `~/Library/Logs/Freedive/brain.log*` (from the app) and `runs/*.jsonl` timing logs.
- **Keychain**: the generic-password service `ai.freedive.app`. Each item's account is the env var name (for example `OPENROUTER_API_KEY`).
- **UserDefaults**: domain `ai.freedive.app`, for example the key `provider`.
- **Config**: `~/.config/freedive/config.toml` and `./freedive.toml`.

[database-design.md](database-design.md) gives the schemas, owners and retention for each.

## Repository map

| Path | Contents |
|---|---|
| `src/freedive/` | The Python brain, the CLI, and the MCP server |
| `tests/` | Brain tests (pytest), including `test_protocol_spec.py` and the parity fixtures |
| `protocol/` | The wire protocol as JSON Schema, and its rules (`README.md`) |
| `app/` | The macOS client: `Package.swift`, `Sources/` (FreediveApp, FreediveCore, FreediveClient, freedive-client, FixtureApp), `Tests/`, `Resources/` (Info.plists, entitlements), `scripts/` (bundle, e2e, bench) |
| `clients/` | The Rust workspace: `protocol/`, `core/`, `windows/`, `linux/`, `brain/` (partial Rust brain), `scripts/fake_brain.py` |
| `scripts/` | `install.sh`, DMG build and check, brain lock files (`brain-lock*.txt`), the benchmark report, and `ci/` tooling |
| `benchmarks/` | Raw benchmark JSON. `make bench-report` builds `BENCHMARKS.md` from it. |
| `docs/` | The website (static HTML and `install.sh`) and these architecture docs |
| `packaging/homebrew/` | The Homebrew cask template |
| `assets/` | README images |
| `.github/` | CI workflows (`ci.yml`, `release.yml`, `codeql.yml`, `scorecard.yml`), CODEOWNERS, Dependabot |
| `Makefile` | One target per part: `app`, `brain`, `doctor`, `demo`, `test-*`, `ci-*`, `bench-*` |
| `pyproject.toml` | The brain package, pins, ruff, mypy, coverage |
| `.env.example` | The provider key variables the brain reads |

## Unverified / open questions

- `protocol/README.md` says a remote brain can be reached over `wss://`. `server.serve` (`src/freedive/server/__init__.py`) listens with plain `websockets.serve` and no TLS context. A remote `wss://` setup would therefore need a TLS proxy in front of the brain. This page did not check how the clients reach a remote brain.
- These docs did not read in detail how the Windows and Linux clients start or find their brain. `cli.interpreter_line` recognizes an AppImage-bundled brain. The doctor message on Windows tells users to start `freedive serve`. `safety/egress.keep_unnamed_local` mentions a "Windows client's bundled brain" started with `--only-named-hosted`.
