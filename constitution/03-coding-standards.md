# 03 Coding Standards

Match the code around you first; these rules are the floor. Tooling: `make fmt` formats Python and Rust and applies
the safe ruff fixes; `make ci-lint` checks them.

## Python (brain, `src/freedive/`, `tests/`, `scripts/`)

3.1 Python MUST target 3.11+ (`requires-python = ">=3.11"`). Local speech code paths also run on 3.12/3.13.

3.2 Code MUST pass ruff with the config in `pyproject.toml`: `line-length = 120`, `target-version = "py311"`,
    `select = ["E4", "E7", "E9", "F", "B", "PLE"]`, `ignore = ["B905", "E741"]`, and `ruff format` with
    `line-ending = "lf"`. Do not add per-file ignores or `# noqa` without a comment saying why.

3.3 New and changed functions MUST have type hints on parameters and return values, and modules SHOULD start with
    `from __future__ import annotations` like their neighbours. mypy (`[tool.mypy]`, `files = ["src/freedive"]`) is
    report-only today (`make ci-types` prints the count); a change SHOULD NOT raise the count.

3.4 Docstrings and comments SHOULD say **why**, in plain words (see the module docstrings in `safety/gate.py` and
    `telemetry.py`). Do not restate the code.

3.5 Network code MUST use `httpx` with explicit timeouts and take its transport from the caller so tests can pass
    `httpx.MockTransport`. Provider errors MUST go through `redact.error_text()` before being shown or logged.

3.6 Optional or platform-only imports (pyobjc, Win32, `onnx_asr`) MUST be imported lazily inside the function or
    behind a platform check, so `tests/test_sources_compile.py` and other-OS test runs pass.

## Swift (`app/`)

3.7 Swift MUST build with the Command Line Tools only (no Xcode-only features): swift-tools-version 6.0, Swift
    language mode 5, macOS 14 minimum (`app/Package.swift`).

3.8 Views MUST use `@ViewState`, never a bare `@State`, `@SwiftUI.State` or `@State<...>`
    (`app/Sources/*/ViewState.swift`; enforced by `make ci-swift-lint`).

3.9 Tests MUST use swift-testing (`import Testing`, `@Test`, `@Suite`, `#expect`) and run through
    `app/scripts/test.sh`, never plain `swift test` (it runs zero tests under the Command Line Tools).

3.10 Pure logic SHOULD go in `FreediveCore` where it can be unit-tested without AppKit; macOS calls go in
     `FreediveClient` ([02](02-architecture-principles.md), rule 2.3).

## Rust (`clients/`)

3.11 Rust MUST build with the pinned toolchain 1.98.1 from rustup (`RUST_TOOLCHAIN` in the `Makefile`), never a
     Homebrew `cargo` on `PATH`, and always with `--locked`.

3.12 Code MUST pass `cargo fmt --check` (`clients/rustfmt.toml`, `max_width = 120`) and
     `cargo clippy --workspace --all-targets -- -D warnings`, for the host and for `x86_64-pc-windows-msvc`
     (`make ci-rust`, `make check-windows`).

3.13 Safety-relevant Rust (the gate port, `clients/core/src/{safety,privacy,consent,owner,transport}.rs`) MUST fail
     closed: a regex backtrack-limit error denies; an unreadable state refuses. Production paths SHOULD return
     `Result` instead of calling `unwrap()`/`expect()` on data from the network or the OS.

## Shell (`scripts/`, `docs/install.sh`, `app/scripts/`)

3.14 Scripts MUST start with `set -eu` (as `app/scripts/test.sh` and `scripts/validate.sh` do), quote expansions, and
     never use `sudo`. Network fetches in installers MUST be HTTPS-only (`curl --proto '=https'`).

## Naming

3.15 The product is written **`Freedive`** in prose and UI, `freedive` in code identifiers, module, crate, binary and
     path names, and `FREEDIVE_` for environment variables (`FREEDIVE_<FIELD>`, see [07](07-api-and-data-principles.md)).
     The bundle ID is `ai.freedive.app`; Rust crates are `freedive-*`; Swift modules are `Freedive*`.

3.16 The upstream project name MUST NOT appear outside `LICENSE`, `NOTICE.md`, `scripts/rebrand/`, `docs/decisions/`
     and plain attribution lines. Code imported from upstream MUST go through `scripts/rebrand/rebrand.py` first.

3.17 Names SHOULD say what a thing is for (`take_owner_token`, `keep_unnamed_local`, `refuses_long_type`), and test
     names SHOULD read as the behaviour they prove (`test_brain_rejects_browser_origins_and_bad_handshakes`).

## Errors

3.18 Errors shown to users MUST be one plain sentence that says what happened and what to do, with no stack trace
     and no secret. Exceptions MUST NOT be swallowed silently in safety, input or capture paths; log (redacted) and
     fail closed.

3.19 CLI exit codes are an API ([07](07-api-and-data-principles.md)): 0 done/asked/max_turns, 1 other failure,
     2 usage or `ConfigError`, 3 speech-to-text or voice-decision failure, 130 Ctrl+C. Do not change their meaning.

## Logging

3.20 Logs are local only: the brain's stderr (written by the app to `~/Library/Logs/Freedive/brain.log`, mode 0600)
     and `runs/*.jsonl` via `src/freedive/telemetry.py`. Nothing is logged to a remote service.

3.21 Anything that may contain a key, token, URL credential or provider-echoed text MUST pass through
     `src/freedive/redact.py` (`redact`, `error_text`, `redact_provider_text`) before it is printed, logged or sent on
     the wire. A new key env var MUST be added to `DEFAULT_KEY_ENVS` or match a redacted suffix
     (`_API_KEY`, `_KEY`, `_TOKEN`, `_SECRET`).

3.22 Logs MUST NOT contain frames, password-field values, or key values. Typed text in `runs/` is expected and
     documented as private; do not add it anywhere else.

## Review expectations

3.23 Every change is reviewed by the maintainer (`.github/CODEOWNERS`). Outside pull requests are ported into the
     tree with their tests, not merged as-is ([CONTRIBUTING.md](../CONTRIBUTING.md)).

3.24 A reviewer checks, in order: safety ([04](04-security-principles.md)), parity and contracts
     ([07](07-api-and-data-principles.md)), tests ([05](05-testing-requirements.md)), then style. The `code-review`
     skill in `.claude/skills/code-review/` is the procedure.

## How this is checked

`make ci-lint` (ruff check, ruff format --check, cargo fmt --check, mypy count); `make ci-rust` (clippy `-D warnings`);
`make ci-swift-lint`; `python3 scripts/check_brand.py` (via `scripts/validate.sh`); `tests/test_redact.py`;
`tests/test_cli_exact_flags.py`; maintainer and `code-review` skill review for the rest.
