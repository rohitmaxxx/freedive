---
paths:
  - "src/**/*.py"
  - "protocol/**"
  - "clients/**/*.rs"
  - "clients/**/Cargo.toml"
---

# Backend rules (brain, protocol, Rust clients)

Full text: [02](../../constitution/02-architecture-principles.md), [03](../../constitution/03-coding-standards.md),
[07](../../constitution/07-api-and-data-principles.md). Procedures: `feature-development`, `api-development`, `bug-fixing`.

1. Python 3.11+, type hints, ruff config from `pyproject.toml` (120 columns, `E4,E7,E9,F,B,PLE`). (3.1-3.3)
2. Network code uses `httpx` with timeouts and an injectable transport; provider errors go through
   `redact.error_text()`. No vendor SDKs. (2.5, 3.5)
3. Platform-only imports (pyobjc, Win32, onnx) are lazy or behind platform checks. (3.6, 2.10)
4. Protocol first; a new optional field keeps v1, anything else is v2 at a new path. Payloads stay
   `additionalProperties: false`. Run `make test-protocol`. (7.1, 7.2)
5. Wire outcomes are `allow | confirm | block`; modes `dry-run | background | drive | guide`, `dry-run` default. (7.3)
6. CLI flags stay exact (`allow_abbrev=False`); flags, exit codes and `--json` output are an API. (7.5, 7.6)
7. MCP tools act through the gate, never grant Drive, and check egress for caller-named providers. (7.7)
8. `Config` fields map to `FREEDIVE_<FIELD>`; safety fields never get laxer defaults; keys, endpoints, providers and
   safety settings belong in `CWD_CONFIG_UNTRUSTED`. New key env vars go in `DEFAULT_KEY_ENVS`. (7.8, 7.9, 2.12)
9. New stores are versioned, owner-only (0700/0600) and documented in `database-design.md`. (7.10-7.12)
10. Rust: toolchain 1.98.1, `--locked`, `cargo fmt` (120), `clippy -D warnings` (host and Windows target);
    no `unwrap()` on network or OS data; fail closed. (3.11-3.13)
11. Gate or parser change: `make test-gate-parity` / `make test-lines-parity`; newly stricter Python cases go in
    `clients/brain/gate/tests/pending_rust.json`. (2.7)
12. Tests offline with fakes and `httpx.MockTransport`; run the touched test file, then `.venv/bin/python -m pytest -q`. (5.1)
