# Rust workspace: Windows and Linux clients, Rust brain crates

Freedive is a rebrand of Freefall (MIT). This file covers the Rust workspace in `clients/`. The Python brain (`src/freedive/`) and the macOS Swift client (`app/`) are covered elsewhere. All paths are relative to the repo root.

## 1. Workspace at a glance

Source: `clients/Cargo.toml`, `clients/MONOREPO.md`, `clients/README.md`.

| Item | Value | Source |
|---|---|---|
| Members | `protocol`, `core`, `windows`, `linux`, `brain/pycompat`, `brain/gate`, `brain/lines` | `clients/Cargo.toml` |
| Resolver / edition | resolver 3, edition 2024 | `clients/Cargo.toml` |
| Version | `0.3.0` (workspace-wide). `tests/test_version.py` ties it to `pyproject.toml` | `clients/Cargo.toml` |
| MSRV (`rust-version`) | 1.85 | `clients/Cargo.toml` |
| Pinned build toolchain | **1.98.1**, from rustup (there is no `rust-toolchain.toml`). Set as `RUST_TOOLCHAIN` in `Makefile` and in the `env:` of `ci.yml` and `release.yml` | `Makefile`, `.github/workflows/ci.yml` |
| Cross targets used | `x86_64-pc-windows-msvc` (clippy/check from any OS), `x86_64-unknown-linux-gnu` (`make check-linux`) | `Makefile` |
| License / publish | MIT, `publish = false` for every crate | `clients/Cargo.toml` |
| Release profile | `lto = true`, `codegen-units = 1`, `strip = true` | `clients/Cargo.toml` |
| Dev-profile overrides | `opt-level = 3` for `fancy-regex`, `regex-automata`, `regex-syntax`, because the gate parity test runs the deny patterns about a million times | `clients/Cargo.toml` |
| Formatting | `max_width = 120` (same as the Python code) | `clients/rustfmt.toml` |
| Dependency policy | Every direct dependency pinned `=x.y.z`. Every transitive one is fixed with its checksum in `Cargo.lock`. Every cargo call uses `--locked` | `clients/Cargo.toml`, `Makefile` |
| Supply-chain policy | `cargo-deny`: RustSec advisories, yanked and unmaintained crates denied, permissive licenses only, crates.io only (no git sources) | `clients/deny.toml` |

### Workspace dependencies (pinned)

| Crate | Pin | Why | Source |
|---|---|---|---|
| `serde` (derive) | `=1.0.230` | wire types | `clients/Cargo.toml` |
| `serde_json` | `=1.0.157` | JSON envelopes, fixtures | `clients/Cargo.toml` |
| `tungstenite` | `=0.30.0`, `default-features = false`, `handshake` | plain `ws://` to a loopback brain, no TLS stack | `clients/Cargo.toml` |
| `regex` | `=1.13.2` | linear-time parts of the deny patterns | `clients/Cargo.toml` |
| `fancy-regex` | `=0.20.2` | look-around and possessive groups from the Python patterns. Has a backtrack limit, and an exceeded limit counts as deny | `clients/Cargo.toml` |
| `getrandom` | `=0.4.4` | owner token and nonces (already in the lock via tungstenite) | `clients/Cargo.toml` |
| `windows` (Windows only) | `=0.62.2`, only the listed features | Microsoft's Win32/WinRT projection | `clients/windows/Cargo.toml` |
| `jpeg-encoder` | `=0.6.1` | pure-Rust JPEG for the Linux client, compiled on every OS so it is tested on macOS | `clients/linux/Cargo.toml` |
| `x11rb` (Linux only) | `=0.13.2`, features `composite damage randr xinput xtest` | X11, pure Rust | `clients/linux/Cargo.toml` |
| `zbus` (Linux only) | `=5.13.2`, `blocking-api async-io` | AT-SPI and xdg-desktop-portal over D-Bus | `clients/linux/Cargo.toml` |
| `pipewire` (Linux only, optional) | `=0.9.2` | Wayland frames; needs libpipewire-0.3 and clang | `clients/linux/Cargo.toml` |

`clients/deny.toml` ignores RUSTSEC-2026-0370/0371/0372 (zvariant, zbus_names, zvariant_derive flagged as "unmaintained as standalone crates"). They will be removed when the Linux client moves to zbus 6.

### Dependency graph between crates

```
freedive-protocol         (serde, serde_json)
   ^
freedive-client-core      (protocol, tungstenite, getrandom)   re-exports protocol as core::protocol
   ^              ^
freedive-windows  freedive-linux

freedive-pycompat         (fancy-regex)
   ^          ^
freedive-lines (pycompat, serde_json)
   ^
freedive-gate  (lines, pycompat, regex, fancy-regex)
```

The `brain/*` crates are not linked into the client binaries, and the Python brain does not call them (there are no FFI or pyo3 bindings). Today they are parity-tested ports, early phases of a future Rust brain (`clients/brain/gate/src/lib.rs`, `clients/brain/lines/src/lib.rs`).

## 2. Crates

### 2.1 `freedive-protocol` (`clients/protocol/`)

The client-brain wire contract, v1, shared by the Rust clients and the Rust brain. The source of truth is `protocol/freedive-protocol.v1.json` (JSON Schema 2020-12).

| Public item | What it is | Source |
|---|---|---|
| `SESSION_PATH = "/v1/session"`, `DEFAULT_BRAIN_URL = "ws://127.0.0.1:8765/v1/session"` | where the brain listens | `clients/protocol/src/lib.rs` |
| `ev::*` | event names in both directions (`session.create`, `input.text.append`, `computer.command.results`, `confirm.reply`, `ax.elements`, `media.frame.meta` ... / `session.created`, `computer.commands`, `confirm.request`, `ink.draw`, `say`, `ax.query`, `error` ...) | `clients/protocol/src/lib.rs` |
| `CLIENT_TO_BRAIN: [&str; 19]` and the brain-to-client list | the full event sets, checked against the schema | `clients/protocol/src/lib.rs` |
| Client payload types | what Windows/Linux clients send (a subset of each schema) | `clients/protocol/src/lib.rs` |
| `brain` module, `ClientEvent::decode` | the brain's side: every client-to-brain payload with every field. Unknown fields are rejected, as the schema's `additionalProperties: false` requires | `clients/protocol/src/brain.rs` |

`memory.set`, `routines.set` and `answer.insert` (macOS companion events) and `draw.event` exist as constants, but the Rust clients do not send them. The `draw` capability is a TODO for Windows and Linux (`clients/protocol/src/lib.rs`, `protocol/README.md`).

### 2.2 `freedive-client-core` (`clients/core/`)

OS-neutral client logic. It runs on any machine. The platform crates add real backends behind the traits in `backend`.

| Module | Role | Source |
|---|---|---|
| `backend` | The OS seams: traits `Capture` (`refresh`, `displays`, `display_bounds`, `windows`, `grab`), `Accessibility` (`tree`, `act` with `AxAction::{Press, Focus, Insert}`), `Input` (`name`, `post`, ...), plus process identity. Also `Frame { jpeg, width, height, owner }` | `clients/core/src/backend.rs` |
| `fakes` | Fixture frame (`clients/core/fixtures/frame.jpg`), scripted accessibility tree, input recorder. Never touches the real screen, pointer or keyboard | `clients/core/src/fakes.rs` |
| `session` | `Client<T: Transport>` and `ClientConfig`. Starts the session (`start`), sends text and frames (`send_text`, `capture_once`), runs brain commands through the mode gate (`pump`), handles user events, kill switch and release of held input | `clients/core/src/session.rs` |
| `transport` | `Transport` trait. `WsTransport::connect` speaks plain `ws://` and only to loopback (`127.0.0.1`, `::1`, `localhost`, checked by `loopback_addr`). `mem_pair()` is an in-memory pair for tests | `clients/core/src/transport.rs` |
| `lines` | Parses the command lines the brain sends in `computer.commands` (`move`, `click`, `drag`, `scroll`, `type`, `press`, `hold`/`release`, `wait`, element lines `press #N`, `type #N`, `focus #N` ...). Same grammar as the Python and Swift parsers | `clients/core/src/lines.rs` |
| `plan` | Frame pixels to global points, and a parsed line to OS-neutral `PlannedEvent`s. Dry-run reports these as `observed.planned` | `clients/core/src/plan.rs` |
| `privacy` | Capture scopes. Full screen is the default. Private mode binds to one app instance (pid plus process start time) and fails closed. `CapturePlan`, `TargetBinding`, `WindowInfo`, `AxNode`, `ProcessProbe` | `clients/core/src/privacy.rs` |
| `safety` | Esc twice stops everything. User input interrupts the agent. Mode gates every command. Confirmations default to deny. `EVENT_TAG` marks agent-posted input (same value as Python and Swift). Mirrors Swift `KillSwitch`/`InputArbiter` | `clients/core/src/safety.rs` |
| `owner` | Owner-proof handshake (section 4) | `clients/core/src/owner.rs` |
| `consent` | Asks before the first frame of a real run. Answers kept per recipient set in `~/.freedive/client-consent.json` (`%USERPROFILE%\.freedive` on Windows) | `clients/core/src/consent.rs` |
| `disclosure` | Reads which hosted services the brain uses (provider, decider, stt) from `session.created` and prints them at the start of every run | `clients/core/src/disclosure.rs` |
| `media` | Binary media frame header `[1 byte kind][8 bytes f64 ts][4 bytes u32 seq]`, big endian, 13 bytes (`>BdI`) | `clients/core/src/media.rs` |
| `runner` | The CLI both binaries share: `parse_args`, `main(client_name, real_backends_fn)`, `run`/`run_with`, `RunHooks` (user events from the OS monitor), `exit_code` | `clients/core/src/runner.rs` |

Shared CLI (`clients/core/src/runner.rs`, `clients/README.md`):

```
freedive-windows|freedive-linux [--fake] [--brain URL] [--text TEXT]
    [--mode dry-run|background|guide|drive] [--private NAME|pid:N] [--seconds N] [--yes]
freedive-linux adds: [--max-width N]   (320..7680; default cap 1920 px)
```

| Mode | Behaviour | Source |
|---|---|---|
| `dry-run` (default) | plans every event, posts nothing | `clients/MONOREPO.md` |
| `background` | needs `--private`. Acts only on the bound app, never moves the pointer | `clients/README.md` |
| `guide` | explains, points, draws. The client itself refuses every acting line | `clients/README.md` |
| `drive` | needs the app's consent flow, so the headless binaries refuse it | `clients/README.md` |

Without `--text`, a run connects, prints "connected, no screen sent" and exits. It builds no screen or input backend. A run with `--text` asks for consent unless `--yes` is given. `--fake` runs skip consent (`clients/README.md`).

### 2.3 `freedive-windows` (`clients/windows/`)

Two binaries: `freedive-windows` (`src/main.rs`) and `freedive-fixture` (`src/bin/fixture.rs`, the Win32 end-to-end target: a borderless window with a Name field, a Password field and a button). Everything that makes a decision is pure and tested on any OS. Only `src/win/` calls Windows APIs, and it is `#[cfg(windows)]` (`clients/windows/src/lib.rs`).

| Concern | Pure module (any OS) | Windows-only module | API used |
|---|---|---|---|
| Window list, process identity | `winlist.rs` | `win/probe.rs` | EnumWindows, GetWindowThreadProcessId, DwmGetWindowAttribute (cloaked, frame bounds), OpenProcess + GetProcessTimes. A process counts as alive only while a zero-timeout wait on its handle times out |
| Capture | `frame.rs` (BGRA readback, crop, Private-mode composite on black, downscale) | `win/capture.rs`, `win/jpeg.rs` | Windows.Graphics.Capture: one monitor item for full screen, one item per target window in Private mode. D3D11 staging readback. JPEG through WIC |
| Accessibility | `uia.rs` (`to_ax`, privacy rules) | `win/ax.rs` | UI Automation, `ElementFromHandleBuildCache` with one cache request per target top-level window. Password fields and their subtrees are never read. Store apps are read from the CoreWindow |
| Background input | `background.rs` | `win/input.rs` | UIA patterns (Invoke, Toggle, Select, Value, SetFocus) for element lines. Posted window messages to the target's own windows for raw lines. The pointer never moves |
| Drive input | `keys.rs` (VK table, SendInput records, ported from the aievolutionpl/Voice-control-agent fork, MIT) | `win/input.rs` | SendInput tagged with `EVENT_TAG` in `dwExtraInfo`. Refused while the user holds a modifier |
| User monitor | `hooks.rs` | `win/monitor.rs` | WH_KEYBOARD_LL + WH_MOUSE_LL on their own thread. Always CallNextHookEx (never swallows input) |
| Bundled brain | `brain.rs` | | When nothing listens at `--brain` and the MSI's `brain\python\` exists, the client starts the brain (on the next free port if a non-Freedive program holds the asked one), waits for it, and stops it at the end |
| Client name | `CLIENT_NAME = "freedive-windows/<major>.<minor>"`. Core derives `platform: "windows"` from it | `clients/windows/src/lib.rs` |

`make check-windows` type-checks the `win` module from macOS or Linux with the pinned toolchain and the msvc target (no linker needed). `make ci-rust` runs clippy for that target too.

### 2.4 `freedive-linux` (`clients/linux/`)

Binary `freedive-linux`. OS-specific code is behind `cfg(target_os = "linux")`. Pure rules are tested on any OS (`clients/linux/src/lib.rs`).

| Module | Linux-only? | Role |
|---|---|---|
| `display.rs` | no | Picks X11 or Wayland from the session environment (`WAYLAND_DISPLAY`/`DISPLAY`). Wayland wins when both are set |
| `x11.rs` | yes | Window list, root-window full-screen capture (RandR monitors), Private-mode capture from the target's own window pixmaps (Composite, shown only after Damage reports a full redraw), XTest drive input, XInput2 monitor |
| `windows.rs` | no | Which X11 top-level windows (`_NET_CLIENT_LIST_STACKING`, `_NET_WM_PID`) a Private-mode frame may use |
| `proc.rs` | no | pid plus `/proc/<pid>/stat` start time (field 22, parsed after the last `)`) |
| `target.rs` | no | `--private NAME` matches `/proc` comm, executable name, WM_CLASS or AT-SPI app name. `pid:N` selects one process. Two matching instances are refused |
| `pixels.rs` | no | ZPixmap or PipeWire BGRx/RGBx to RGB, black canvas, downscale, JPEG (`jpeg-encoder`) |
| `atspi.rs` | no | Pure walk over a `Source`: only the connection whose pid (and start time) is the target, re-checked for every bus name. Password text is never read |
| `atspi_dbus.rs` | yes | AT-SPI over zbus: registry, connection pid, Accessible/Component/Text/Action/EditableText |
| `ax.rs` | no | Core `Accessibility` over AT-SPI. Background mode uses Action (a press-like action only), EditableText and Component.GrabFocus. Coordinate input is refused in background mode |
| `portal.rs` | no | xdg-desktop-portal rules: ScreenCast (monitor source for full screen, window source for Private mode), RemoteDesktop for drive, GlobalShortcuts |
| `portal_dbus.rs` | yes | The portal calls. Timeouts: 10 s per call, 120 s for a dialog answer. App id from `FREEDIVE_APP_ID` (default `ai.freedive.app`) |
| `pw.rs` | yes + `pipewire` feature | PipeWire stream thread. Links only to the portal's own node (`pipewire-serial`, or the returned node id when the remote lists it). Accepts SHM or linear DMA-BUF. Waits up to 5 s for the first frame |
| `input.rs`, `keysyms.rs` | no | Planned events to XTest/RemoteDesktop operations, key names to keysyms and evdev buttons |
| `monitor.rs` | no | XInput2 raw events (XTest-device events count as the agent's), or the GlobalShortcuts stop shortcut (default Super+Esc). Without a working stop monitor, only dry-run and guide modes run |

| Feature | Default | Effect | Source |
|---|---|---|---|
| `pipewire` | off | Wayland capture frames via PipeWire. Needs libpipewire-0.3 and clang. Enabled in the `linux-e2e` CI job and in the AppImage build | `clients/linux/Cargo.toml`, `clients/linux/packaging/build-appimage.sh` |

The upstream README records what has been verified (`clients/README.md`): the X11 + AT-SPI path passes on Ubuntu 24.04 under Xvfb (`clients/linux/scripts/e2e.sh`). The Wayland portals have not been run at runtime. `make check-linux` cross-checks everything except `pw.rs` from macOS.

### 2.5 `freedive-pycompat` (`clients/brain/pycompat/`)

Python's `str`/`re` character semantics for Rust (whitespace, `\w`, digits of other scripts, printable characters, case folding, `$`, rounding).

| Module | Role |
|---|---|
| `pyclass.rs` | Generated character tables (header: "Generated by the dev repo's parity generator from Python 3.13 (Unicode 15.1.0). Do not edit.") |
| `pattern.rs` | Translates Python `re` patterns into `fancy-regex` syntax (`translate`, `Flags`) |
| `re.rs`, `text.rs` | Python-like matching helpers and `str` predicates (`is_space`, ...) |

### 2.6 `freedive-gate` (`clients/brain/gate/`): Rust brain phase 1

The pure-rule part of `src/freedive/safety/gate.py`.

| Public item | Role | Source |
|---|---|---|
| `deny_text`, `normalize_for_deny`, `windows_deny_text` | hard deny rules on typed text | `clients/brain/gate/src/deny.rs` |
| `Rules`, `Command`, `Action`, `Platform`, `Verdict` | always-confirm key combinations and which commands get a risk check | `clients/brain/gate/src/rules.rs` |
| `agent::starts_freedive_agent` | denies typed commands that start another Freedive agent with its checks off (e.g. `freedive run --live --yes-live`) | `clients/brain/gate/src/agent.rs` |
| `pypatterns.rs` | the Python regexes, copied verbatim (generated, "Do not edit") | `clients/brain/gate/src/pypatterns.rs` |

### 2.7 `freedive-lines` (`clients/brain/lines/`): Rust brain phase 2a/2b

The planner's line grammar on the brain side: parsing, validation, canonical line, element lines against the turn's table, the 0-1000 grid, key names, draw lines, element store, input event plans, screenshot mapping.

| Module | Role |
|---|---|
| `commands.rs` | `parse_line`, `LineParser`, `Command`, `Parsed`, `Rejected`, `Elements` |
| `draw.rs`, `elements.rs`, `events.rs`, `keys.rs`, `links.rs`, `mapping.rs` | draw lines, element tables, input event plans, key names, links, coordinate mapping |

## 3. How the Rust code mirrors the Python (and Swift) code

| Mirror | Reference | Rust side | Fixture | Python check | Rust check |
|---|---|---|---|---|---|
| Safety gate verdicts | `src/freedive/safety/gate.py` | `freedive-gate` | `clients/brain/gate/tests/fixtures/gate_cases.json` (~11 MB; about 1,129 texts and 1,308 rule inputs, Python 3.13, Unicode 15.1.0) | `tests/test_gate_parity_fixture.py` re-runs every case through Python and checks that `pypatterns.rs` still matches the Python patterns | `clients/brain/gate/tests/parity.rs` |
| Known Python-stricter gaps | | | `clients/brain/gate/tests/pending_rust.json` (empty today) | | `parity.rs` passes a listed case only while Python is still stricter. Rust being laxer on an unlisted case fails |
| Deny-pattern performance | `tests/test_gate_backtracking.py` | | `clients/brain/gate/tests/fixtures/backtracking.json` | same list and rules | `clients/brain/gate/tests/backtracking.rs` (linear growth, no backtrack-limit hit; timing guard only in `--release`) |
| Decoy texts | | `deny.rs` unit test | `clients/brain/gate/tests/fixtures/decoys.json` | | `deny.rs` |
| Line parser | `src/freedive/commands.py`, `draw.py`, `act/keys.py`, `elements.py` | `freedive-lines` | `clients/brain/lines/tests/fixtures/lines_cases.json` (~6.4 MB; 2,670 lines, 332 sessions, 96 keys, 137 combos) | `tests/test_lines_parity_fixture.py` | `clients/brain/lines/tests/parity.rs`, `act_parity.rs` (floats parsed with `serde_json` `float_roundtrip`) |
| Protocol | `protocol/freedive-protocol.v1.json` | `freedive-protocol`, `freedive-client-core` | the schema and its `examples` | `tests/test_protocol_spec.py` (also reads Swift `Protocol.swift`) | `clients/core/tests/spec.rs` (client side), `clients/protocol/tests/spec.rs` (brain side); Swift `app/Tests/FreediveCoreTests/ProtocolSpecTests.swift` |
| Dialog element table | Python brain tests' dialog screen | core mapping | `clients/core/fixtures/dialog_elements.json` | | `clients/core/tests/spec.rs::dialog_elements_match_the_shared_fixture` |
| Client line grammar | Python and Swift parsers | `clients/core/src/lines.rs` | | | unit tests in `lines.rs` (no shared fixture) |

The fixtures and `pypatterns.rs`/`pyclass.rs` are **generated in the upstream private "dev repo"** (`make parity-fixtures` there; `scripts/parity/lines_recorder.py`, `scripts/parity/act_cases.py`). None of these exist in this tree (`clients/brain/gate/src/lib.rs`, `clients/brain/lines/tests/act_parity.rs`). The documented workflow for a Python gate change (`Makefile` comment above `test-gate-parity`):

1. Change the Python gate (safety fixes land in Python first).
2. Regenerate the fixture (needs the generator, which is not in this repo).
3. Run `make test-gate-parity`. Add each case it prints where Python is now stricter to `pending_rust.json` with the PR number.
4. Remove the entries when the Rust gate is ported.

The fixtures contain the brand word inside test texts (e.g. `freedive run --live --yes-live`), and the gate patterns match it. Python patterns, `pypatterns.rs` and both fixtures must be renamed together, or parity fails. The upstream and Freedive brand words have the same length, so offsets do not shift ([ADR 0002](../decisions/0002-rebrand-by-deterministic-rename.md)).

## 4. How clients talk to the brain

| Step | Detail | Source |
|---|---|---|
| Transport | One WebSocket per session at `ws://127.0.0.1:8765/v1/session`. Loopback only, no TLS. Text frames are JSON envelopes `{type, id, session, ts, data}`. Binary frames carry media with the 13-byte header | `clients/core/src/transport.rs`, `protocol/README.md` |
| Handshake | Client sends `session.create` with `platform` (`windows`/`linux`, derived from the client name), capabilities, `input_backend`. Brain answers `session.created`, which lists its provider/decider/stt for disclosure | `clients/core/src/session.rs`, `clients/core/src/disclosure.rs` |
| Owner proof | The launcher (AppImage `AppRun`, `freedive.cmd`, or `freedive-windows` itself) generates a 32-byte token, passes it to the brain as `FREEDIVE_OWNER_TOKEN`, and passes the same token to the client along with `FREEDIVE_OWNER_BRAIN` (the brain URL). Client sends a nonce and `HMAC-SHA256(token, "freedive owner app\n" + nonce)`. Brain answers with `HMAC-SHA256(token, "freedive owner brain\n" + nonce)`. If the proof does not match, the client stops ("brain not verified") before any frame. A brain the launch did not start is used but named as unverified. A second launch against a token-bound brain exits 3 | `clients/core/src/owner.rs`, `clients/README.md` |
| Loop | Client sends frames + `media.frame.meta`, `ax.elements` tables. Brain sends `computer.commands` (lines), `confirm.request`, `ax.query`, `say`, `ink.draw`. Client runs each line through the mode gate, then the backends, and reports `computer.command.results` with `observed.via` | `clients/core/src/session.rs`, `clients/core/src/backend.rs` |
| Confirmations | A client without UI denies every confirmation | `clients/core/src/safety.rs` |
| Hosted-service restriction | A brain started by the AppImage or the Windows client runs `serve --only-named-hosted` | `clients/README.md` |
| Test brain | `clients/scripts/fake_brain.py` runs the real `Hub` with the scripted fake model on a free loopback port and prints `PORT <n>`. Used by end-to-end tests when `FREEDIVE_PYTHON` is set | `clients/scripts/fake_brain.py`, `clients/core/tests/brain_e2e.rs` |

Try it locally (`clients/MONOREPO.md`):

```
make brain                                                                   # terminal 1
cargo run --manifest-path clients/Cargo.toml -p freedive-linux -- --fake --text "show me a dry run"
```

## 5. Build commands

| Command | What | Source |
|---|---|---|
| `make build-clients` | `cargo build --locked --release` for the whole workspace | `Makefile` |
| `make test-clients` | all Rust tests, with `FREEDIVE_PYTHON=.venv/bin/python` for the end-to-end runs against the real brain | `Makefile` |
| `make test-windows` / `make test-linux` | one crate | `Makefile` |
| `make check-windows` | `cargo check --workspace --all-targets --target x86_64-pc-windows-msvc`, `RUSTFLAGS=-D warnings`, using the pinned toolchain's own cargo/rustc | `Makefile` |
| `make check-linux` | installs the 1.98.1 toolchain with the Linux target, then checks `freedive-linux` and `freedive-client-core` with `--tests` into `clients/target/linux-check` | `Makefile` |
| `make e2e-linux` | Linux only: `clients/linux/scripts/e2e.sh` | `Makefile` |
| `make appimage-linux` | Linux x86_64 only: `.scratch/appimage/Freedive-x86_64.AppImage`. Never publishes | `Makefile` |
| `make test-protocol`, `make test-gate-parity`, `make test-lines-parity` | cross-language checks (section 3) | `Makefile` |

Packaging for these clients (MSI, AppImage) is in `docs/deployment/build-and-release.md`.

## Unverified / open questions

- Whether `clients/core/src/lines.rs` (client parser) and `clients/brain/lines` (brain parser) are meant to converge. They are separate implementations, and the client one has no shared fixture.
- No generator exists in this tree for the parity fixtures, `pypatterns.rs` or `pyclass.rs`. A Freedive maintainer who changes the Python gate or grammar cannot regenerate them without writing one.
- `RUSTSEC-2026-037x` ignore IDs are taken from `clients/deny.toml` as written. I did not check them against the RustSec database.
- Windows and Wayland runtime behaviour is described from source comments and upstream README claims. I did not run it.
