# 07 API and Data Principles

Freedive's APIs are the WebSocket protocol, the CLI, the MCP tools, the config fields and environment variables, and
the local files other components read. Reference: [docs/api/protocol.md](../docs/api/protocol.md),
[protocol/README.md](../protocol/README.md), [docs/features/cli-reference.md](../docs/features/cli-reference.md),
[docs/deployment/environment.md](../docs/deployment/environment.md),
[docs/architecture/database-design.md](../docs/architecture/database-design.md).

## Wire protocol

7.1 `protocol/freedive-protocol.v1.json` (JSON Schema draft 2020-12, `x-version: 1`, path `/v1/session`) is the contract.
    Change it first, with an example for every new payload; then the brain, `app/Sources/FreediveCore/Protocol.swift`
    and `clients/protocol/src/` (`lib.rs`, `brain.rs`); then run `make test-protocol`.

7.2 Payloads are `additionalProperties: false`. A new **optional** field keeps v1. Removing or renaming a field, or
    changing what a field or enum value means, MUST go to v2 at a new path, keeping v1 working. A wire field MUST NOT
    change silently.

7.3 Safety outcomes on the wire are `allow | confirm | block`; the brain's internal `deny` maps to `block`. Modes are
    `dry-run | background | drive | guide` with `dry-run` the default. These enums MUST NOT be reordered, renamed or
    reinterpreted.

7.4 The "Rules every client keeps" in `protocol/README.md` (Dry-run default, Guide never acts, Private mode fails
    closed, secure fields never read, Esc twice stops, a client without UI denies every `confirm.request`) are part
    of the contract for every client, current and future.

## CLI as an API

7.5 `freedive` subcommands, flags and exit codes are a public API (scripts and the macOS app call them, for example
    `freedive notes --json`, `freedive speech-model`, `freedive update check --json`). A flag MUST NOT be removed or
    renamed, and machine-readable output (`--json`, `progress 0.42`, `ready`) MUST NOT change shape, without an ADR.

7.6 Flags MUST stay exact (`allow_abbrev=False`, `_ExactArgs`): `--yes` is never `--yes-live`.

## MCP tools

7.7 The MCP tools (`freedive_observe`, `freedive_run_task`, `freedive_task_status`, `freedive_tasks`, `freedive_act`,
    `freedive_point`, `freedive_decide`, `freedive_stop`, `freedive_set_mode`) are an API. `freedive_act` lines go
    through the gate in the current mode; `freedive_set_mode` MUST NOT grant Drive; providers named in
    `freedive_run_task` MUST pass `egress.check`. New tools need the same treatment and tests in `tests/test_mcp_*.py`.

## Config and environment

7.8 Every `Config` field in `src/freedive/config.py` is readable from TOML and from `FREEDIVE_<FIELD>` (upper case;
    dict and internal fields excepted). Renaming or removing a field, or changing its default or type coercion,
    breaks users' configs and MUST be treated as an API change. Safety fields (`dry_run`, `risk_threshold`,
    `risk_timeout_s`, `risk_check`, `confirmations`, `drive_allowed`) MUST NOT get laxer defaults.

7.9 New environment variables MUST use the `FREEDIVE_` prefix (vendor keys keep their vendor names) and be listed in
    `docs/deployment/environment.md`. Key variables go in `DEFAULT_KEY_ENVS` so `redact()` scrubs them.

## Local data

7.10 Persisted stores (`~/.freedive/`, `~/Library/Application Support/Freedive/`, `~/Library/Logs/Freedive/`, the
     Keychain service `ai.freedive.app`, UserDefaults domain `ai.freedive.app`, `runs/`) are listed with owners and
     formats in `database-design.md`. A new store, file or field MUST be added there in the same change.

7.11 Versioned files (`app-notes.json`, `readiness.json`, `update_keys.json`: `version`/`schema` = 1) MUST keep
     reading older files. A format change MUST bump the version and read the previous one, or fail with a clear message;
     it MUST NOT silently drop user data.

7.12 Files that may hold private data MUST be created with owner-only permissions (0700 dirs, 0600 files), as
     `telemetry.py` and the data folder do.

7.13 Keys, UserDefaults keys and file paths that encode the bundle ID or brand are user-visible state; changing them
     loses users' settings and permission grants. They MUST NOT change without a migration and an ADR.

## How this is checked

`make test-protocol` (`tests/test_protocol_spec.py`, `ProtocolSpecTests.swift`, `clients/core/tests/spec.rs`,
`clients/protocol/tests/spec.rs`); `make ci-schema`; `tests/test_cli_exact_flags.py`, `tests/test_serve_args.py`;
`tests/test_mcp_tool_errors.py`, `tests/test_mcp_task_outcome.py`; `tests/test_config_validation.py`,
`tests/test_config_path.py`, `tests/test_storage_paths.py`, `tests/test_app_notes.py`; the `api-development` skill and
the `architect` subagent.
