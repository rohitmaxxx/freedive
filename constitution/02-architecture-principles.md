# 02 Architecture Principles

Background: [docs/architecture/system-overview.md](../docs/architecture/system-overview.md),
[backend-architecture.md](../docs/architecture/backend-architecture.md),
[frontend-architecture.md](../docs/architecture/frontend-architecture.md),
[clients-architecture.md](../docs/architecture/clients-architecture.md), `clients/MONOREPO.md`.

## The parts and their jobs

| Part | Path | Owns | Must not |
|---|---|---|---|
| Brain | `src/freedive/` | planning, the line grammar, the safety gate (enforcer), sessions, providers, MCP, updates, CLI | depend on a UI toolkit or a vendor SDK |
| macOS client | `app/` (SwiftPM) | capture, password masking, input posting, Accessibility, overlay, confirmations, Keychain, brain launch | plan, or decide safety verdicts on its own beyond the client rules in `protocol/README.md` |
| Windows/Linux clients | `clients/core`, `clients/windows`, `clients/linux` | the same client job in Rust | reach a non-loopback brain |
| Protocol | `protocol/freedive-protocol.v1.json` | the brain-client contract | be changed after the code it describes |
| Rust brain ports | `clients/brain/{gate,lines,pycompat}` | parity ports of the gate rule layer and the line parser | be linked into shipping clients as the enforcer (the Python gate enforces) |
| Website | `docs/*.html`, `docs/style.css`, `docs/install.sh` | the public site and the one-line installer | load scripts, web fonts or trackers |

## Rules

2.1 The brain, the clients and the protocol MUST stay separate: clients talk to the brain only over the WebSocket
    protocol at `/v1/session` (and MCP talks to the brain only through `src/freedive/mcp/` and the control channel).
    No client imports brain code or vice versa.

2.2 **Protocol first.** A change that crosses the brain-client boundary MUST change
    `protocol/freedive-protocol.v1.json` first, then the brain, then `app/Sources/FreediveCore/Protocol.swift`, then
    `clients/protocol/src/` (`lib.rs`, `brain.rs`), then run `make test-protocol` ([07](07-api-and-data-principles.md)).

2.3 SwiftPM target boundaries MUST hold (`app/Package.swift`):
    - `FreediveCore` is pure Foundation (plus CryptoKit for HMAC): no AppKit, no SwiftUI, no UI.
    - `FreediveClient` holds all macOS integration and depends only on `FreediveCore`.
    - `FreediveApp` and `freedive-client` depend on `FreediveCore` and `FreediveClient`; nothing depends on them.
    - `FixtureApp` stands alone.

2.4 Brain dependency direction MUST follow `backend-architecture.md` ("Dependency direction"): `cli` and `mcp` on top,
    `server` over `brain`, `brain` over `providers`/`decide`/`safety`/`act`/`commands`, `config` at the bottom.
    Lower layers MUST NOT import higher ones. `safety` MUST NOT import `server`.

2.5 Providers (`src/freedive/providers/`) and deciders (`src/freedive/decide/`) MUST use `httpx` (or `websockets`)
    directly and follow `providers/base.py` / `decide/base.py`. Vendor SDKs MUST NOT be added.

2.6 All input injection MUST go through the gate: in the CLI through `act/executor.py`; for clients through
    `server/dispatch.py` (`WireGate`, `WireSink`). No new code path may post input around them.

2.7 **Python is the reference.** The Python gate (`src/freedive/safety/gate.py`) and parser (`src/freedive/commands.py`)
    define behaviour. The Rust ports MUST match the parity fixtures (`clients/brain/gate/tests/fixtures/*.json`,
    `clients/brain/lines/tests/fixtures/*.json`). A Python safety fix MAY land before its Rust port only if each case
    where Python is now stricter is listed in `clients/brain/gate/tests/pending_rust.json` with the PR number.
    Rust MUST NOT be laxer than Python on any unlisted case.

2.8 Dependencies MUST be pinned exactly: `==` in `pyproject.toml` (and hash-locked in `scripts/brain-lock*.txt` for
    the bundled brain), `=x.y.z` in `clients/Cargo.toml` with `Cargo.lock` and `--locked` builds. A new dependency
    MUST come with a reason in the PR and an ADR in `docs/decisions/`, and pass `make ci-deps`.

2.9 A new module SHOULD have one job, be named for it, and live next to its peers (for example a new provider is
    `src/freedive/providers/<vendor>.py` registered in `VENDORS`). Read [CONTRIBUTING.md](../CONTRIBUTING.md)
    "Adding a provider" / "Adding a decider" before adding one.

2.10 Platform-specific code MUST sit behind platform checks (`platforms.py`, `sys.platform`, `#[cfg(...)]`), so every
     test runs on any OS with fakes.

2.11 State MUST stay local (files, UserDefaults, Keychain; see [database-design.md](../docs/architecture/database-design.md)).
     A database server, cloud backend or user account MUST NOT be introduced.

2.12 Configuration from the working directory (`./freedive.toml`) MUST NOT be able to set keys, endpoints, providers,
     logging dirs or safety settings (`CWD_CONFIG_UNTRUSTED` in `src/freedive/config.py`).

## How this is checked

`make test-protocol`; `make test-gate-parity`; `make test-lines-parity`; `swift build --package-path app` (target
graph); `make ci-deps` (pip-audit, cargo-deny); `tests/test_providers.py`, `tests/test_config_validation.py`;
the `architect` subagent for boundary and dependency review; an ADR for any new dependency.
