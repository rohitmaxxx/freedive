---
name: api-development
description: Procedure for changing a Freedive contract - the WebSocket protocol (protocol/freedive-protocol.v1.json), CLI flags and exit codes, MCP tools, config fields and FREEDIVE_ environment variables, or local data files - in protocol-first order with v1 compatibility and make test-protocol. Use when adding or changing a wire event or field, a CLI flag, an MCP tool, a config field or a persisted file format.
---

# API development

Rules: `constitution/07-api-and-data-principles.md`, `02-architecture-principles.md` (2.2 protocol first).
Reference: `docs/api/protocol.md`, `protocol/README.md`, `docs/features/cli-reference.md`,
`docs/deployment/environment.md`, `docs/architecture/database-design.md`.

## Procedure

1. **Classify the change.**
   | Change | Compatible? | Needs |
   |---|---|---|
   | new optional wire field / new event a client may ignore | yes, stays v1 | schema + example, all implementations |
   | remove/rename a field, change meaning or enum value | no | v2 at a new path, keep v1, ADR, explicit authorization |
   | new CLI flag or subcommand | yes | `cli.py`, `docs/features/cli-reference.md`, test |
   | remove/rename a flag, change `--json` shape or exit codes | no | ADR, explicit authorization |
   | new MCP tool | yes | gate/egress rules, `tests/test_mcp_*.py` |
   | new config field | yes | `Config` in `config.py` (gives `FREEDIVE_<FIELD>`), `environment.md`, validation test |
   | rename field, change default or coercion | no | ADR; safety fields never get laxer defaults |
   | file format change | depends | bump `version`, read the old one, `database-design.md` |
2. **Wire changes, in this order:**
   1. `protocol/freedive-protocol.v1.json`: add the property to the right `$defs` payload (with `x-events`,
      `x-direction`, `x-swift`) and an example. Keep `additionalProperties: false`.
   2. Brain: emit/accept it in `src/freedive/server/` (session, dispatch).
   3. Swift: `app/Sources/FreediveCore/Protocol.swift` (types, `EventType`), then the client code using it.
   4. Rust: `clients/protocol/src/lib.rs` (client side) and `brain.rs` (what the brain receives), then `clients/core`.
   5. Run:
      ```bash
      make test-protocol
      .venv/bin/python -m pytest tests/test_protocol_spec.py -q
      app/scripts/test.sh --filter ProtocolSpecTests
      cargo test --locked --manifest-path clients/Cargo.toml -p freedive-protocol --test spec
      cargo test --locked --manifest-path clients/Cargo.toml -p freedive-client-core --test spec
      ```
3. **CLI changes:** keep `allow_abbrev=False` / `_ExactArgs`; add tests near `tests/test_cli_exact_flags.py` or
   `tests/test_serve_args.py`; keep exit codes (0, 1, 2, 3, 130).
4. **MCP tools** (`src/freedive/mcp/__init__.py`): acting goes through the gate in the current mode, Drive is never
   granted, providers pass `egress.check`; errors are redacted. Test in `tests/test_mcp_tool_errors.py` style.
5. **Config fields** (`src/freedive/config.py`): type-coerced from `FREEDIVE_<FIELD>`; decide whether `./freedive.toml`
   may set it (anything about keys, endpoints, providers, logging dirs or safety goes in `CWD_CONFIG_UNTRUSTED`); add
   validation and a test (`tests/test_config_validation.py`). New key variables go in `DEFAULT_KEY_ENVS`.
6. **Stores:** owner-only permissions (0700/0600), versioned JSON, read old versions, document in `database-design.md`.
7. **Security check** for anything that widens what a caller can do: run the `security-audit` skill.
8. **Docs:** `docs/api/protocol.md`, `protocol/README.md` rules if client obligations change, CLI reference,
   `environment.md`, `database-design.md`.

## Checklist

- [ ] Schema edited first, with an example
- [ ] Brain, Swift and Rust updated; `make test-protocol` passed
- [ ] No silent field change; v1 kept compatible
- [ ] CLI flags exact; exit codes and `--json` shapes unchanged
- [ ] Safety fields not laxer; caller-chosen providers pass egress
- [ ] Docs updated

## Definition of done

`make test-protocol` passes in all four implementations (for wire changes); the relevant Python tests pass with counts
quoted; docs describe the new contract; incompatible changes have an ADR and explicit authorization.
