# Freedive feature specifications

Freedive is based on Freefall v0.3.0 (MIT; see `NOTICE.md`) and keeps the same functionality. This folder holds one specification per significant feature area. Each spec states what the feature must do, how to accept it, and which automated tests prove it.

## Purpose

- Record the required behaviour of each feature area, grounded in the code as it is (`src/freedive/`, `app/Sources/`, `clients/`, `protocol/`).
- Make every acceptance criterion testable and map it to a real test file and, where one exists, a test function.
- Show honestly what is verified, what still needs real hardware, credentials or manual checks, and what is missing.
- Place every row of [the feature inventory](../docs/features/feature-inventory.md) (261 IDs) in at least one spec.

## Folder structure

| Folder | Holds | Rule |
|---|---|---|
| `completed/` | Shipped features | Every acceptance criterion is verified by a named, passing automated test (Python `tests/`, Swift `app/Tests/`, Rust `clients/`). |
| `in-progress/` | Shipped features that are partly verified | At least one acceptance criterion has no automated test, needs real hardware or real credentials, needs a manual check, or relies on a test that is skipped by default (env-gated or OS-specific). Section 12 lists each unverified criterion and the reason. |
| `planned/` | Real gaps the docs list as missing | Not implemented. Acceptance criteria are proposals; the tests named are "to be written". |

### Moving a spec

- A spec moves to `completed/` only when **all** of its acceptance criteria are verified by named passing tests. A shell script outside the normal suites (`app/scripts/e2e_*.sh`, `scripts/check_dmg.sh`, `app/scripts/test.sh` itself) or a manual check does not count.
- A test that skips by default (for example `clients/windows/tests/e2e_windows.rs` without `FREEDIVE_WINDOWS_E2E=1`, `clients/linux/tests/xvfb_e2e.rs` without `FREEDIVE_LINUX_E2E=1`, `clients/core/tests/brain_e2e.rs` without `FREEDIVE_PYTHON`, Swift tests gated on `.venv` or keys) counts only when the recorded suite run enabled it.
- A planned spec moves to `in-progress/` when its first code lands, and on to `completed/` under the rule above.
- When a spec moves, update its `Status` row, section 12 and the index below in the same change.

## Naming

- `NNN-kebab-name.md`: a three-digit number unique across all three folders, then a short kebab-case name. Example: `006-safety-gate-and-confirmations.md`.
- Numbers are never reused. A spec keeps its number when it moves between folders.
- Refer to another spec by its file name without `.md` (for example `012-brain-server-protocol-and-owner-token`).

## Template

Every spec uses exactly these sections, in this order:

```markdown
# NNN: Title

| Field | Value |
|---|---|
| Status | Completed | In progress | Planned |
| Platforms | macOS, Windows, Linux, Web, CI |
| Inventory IDs | Primary feature-inventory IDs this spec covers (planned specs: "Gap. Related: ...") |
| Related specs | NNN-name, ... |
| Last reviewed | YYYY-MM-DD |

## 1. Feature overview
## 2. Business requirements          BR-1, BR-2, ...
## 3. Functional requirements        table: FR-x | Requirement | Source (file, symbol) | Inventory ID
## 4. Non-functional requirements    limits, timeouts, sizes, platforms
## 5. User journeys
## 6. UI requirements                exact strings; "None" when there is no UI
## 7. API requirements               CLI flags, wire events, MCP tools, `FREEDIVE_*` env, exit codes
## 8. Data requirements              files, paths and modes, UserDefaults keys, schemas
## 9. Security requirements          SEC-1, SEC-2, ...
## 10. Acceptance criteria           table: AC-x | Criterion (one testable behaviour) | Covers FR
## 11. Test scenarios                table: AC | Test file | Test function(s) | Suite
## 12. Implementation status         status, inventory IDs covered, date; unverified ACs and why (in progress)
```

Writing rules:

- Use exact names from the code: message types (`session.create`, `computer.commands`), gate verdicts `allow`/`confirm`/`deny` (`block` on the wire), config fields and `FREEDIVE_*` env vars, UserDefaults keys, CLI flags.
- Never invent a test name. If no single function fits, cite the file.
- Verification wording: "verified by the automated suite run of 2026-12-19". A spec does not claim individual pass or fail results.
- Product name exactly `Freedive`. Tables and lists, no marketing.

## Index

Status as of 2026-12-19. Verified ACs refer to the automated suite run of 2026-12-19 (Python, Swift and Rust).

| NNN | Spec | Status | Primary inventory IDs |
|---|---|---|---|
| 001 | [Voice push-to-talk and speech-to-text](completed/001-voice-push-to-talk-and-speech-to-text.md) | Completed | VOI-01 to VOI-13, CLI-04, CLI-13, MAC-23, MAC-38, MAC-39, MAC-40 |
| 002 | [Live full-duplex voice](in-progress/002-live-full-duplex-voice.md) | In progress | BRN-19, BRN-20, BRN-21, PRV-03, PRV-06, MAC-05 |
| 003 | [Screen capture and frame gating](in-progress/003-screen-capture-and-frame-gating.md) | In progress | CAP-01 to CAP-06, MAC-27, MAC-28, CLI-06 |
| 004 | [Planner line protocol, command vocabulary and execution](completed/004-planner-line-protocol-and-command-vocabulary.md) | Completed | BRN-01 to BRN-08, BRN-10 to BRN-13, BRN-25, ACT-01 to ACT-10, CLI-02, CLI-03, MAC-29, MAC-30, MAC-32, MAC-33 |
| 005 | [Decider (fast decision model)](completed/005-decider-fast-decision-model.md) | Completed | PRV-15, PRV-16 |
| 006 | [Safety gate and confirmations](completed/006-safety-gate-and-confirmations.md) | Completed | SAF-01 to SAF-07, SAF-14, SAF-15, CLI-05, MAC-25 |
| 007 | [Kill switch and user takeover](in-progress/007-kill-switch-and-user-takeover.md) | In progress | SAF-08, SAF-09, SAF-10, MAC-31 |
| 008 | [Input modes (Dry-run, Background, Drive, Guide) and Private mode](in-progress/008-input-modes.md) | In progress | MOD-01, MOD-02, MOD-03, MOD-05, MOD-06, MAC-04 |
| 009 | [Guide mode, drawing and pointing](completed/009-guide-drawing-and-pointing.md) | Completed | BRN-09, BRN-22, MOD-04, MAC-26 |
| 010 | [Providers and model selection](in-progress/010-providers-and-model-selection.md) | In progress | PRV-01, PRV-02, PRV-04, PRV-05, PRV-07 to PRV-11, PRV-13, PRV-14, PRV-17, PRV-18, BRN-23, CLI-08, MAC-42 |
| 011 | [ChatGPT plan through Codex sign-in](in-progress/011-chatgpt-codex-sign-in.md) | In progress | PRV-12, MAC-41, DOC-11 |
| 012 | [Brain server, WebSocket protocol and owner-token handshake](completed/012-brain-server-protocol-and-owner-token.md) | Completed | BRN-14 to BRN-18, BRN-24, CLI-01, CLI-12, CLI-17, CLI-18, SAF-11, SAF-12, MAC-35, MAC-36, MAC-37 |
| 013 | [MCP server](completed/013-mcp-server.md) | Completed | MCP-01 to MCP-09, CLI-14 |
| 014 | [Background tasks, routines and history](in-progress/014-background-tasks-and-history.md) | In progress | TSK-01 to TSK-05, SAF-13, MAC-22 |
| 015 | [macOS onboarding](in-progress/015-macos-onboarding.md) | In progress | MAC-07 to MAC-13 |
| 016 | [macOS settings, menu bar and popover](in-progress/016-macos-settings-and-popover.md) | In progress | MAC-01, MAC-02, MAC-03, MAC-06, MAC-14 to MAC-21, MAC-34, MAC-45 |
| 017 | [Companion overlay](in-progress/017-companion-overlay.md) | In progress | MAC-24 |
| 018 | [Updates (check, download, verify, install, rollback)](in-progress/018-updates.md) | In progress | UPD-01 to UPD-04, CLI-15 |
| 019 | [Diagnostics (doctor, readiness.json, self-test, replay and clocks)](in-progress/019-diagnostics-doctor-readiness-self-test.md) | In progress | DOC-01 to DOC-10, CLI-07, CLI-09, MAC-43, MAC-44, PRI-02 |
| 020 | [Privacy disclosure, redaction and local-only logs](completed/020-privacy-disclosure-and-redaction.md) | Completed | PRI-01, PRI-03 to PRI-08, CLI-16 |
| 021 | [Windows client](in-progress/021-windows-client.md) | In progress | WIN-01 to WIN-23 |
| 022 | [Linux client](in-progress/022-linux-client.md) | In progress | LNX-01 to LNX-10 |
| 023 | [Installers and packaging](in-progress/023-installers-and-packaging.md) | In progress | PKG-01 to PKG-15 |
| 024 | [Website](in-progress/024-website.md) | In progress | WEB-01 to WEB-09 |
| 025 | [Benchmarks and end-to-end harness](in-progress/025-benchmarks-and-e2e-harness.md) | In progress | BEN-01 to BEN-07, CLI-10, CLI-11, MAC-46 to MAC-49 |
| 026 | [Update-manifest signing tooling](planned/026-update-manifest-signing-tooling.md) | Planned | Gap (related: UPD-02, PKG-12); depends on 027 and, for `publisher`, 028 |
| 027 | [Freedive's own Ed25519 update key](planned/027-freedive-ed25519-update-key.md) | Planned | Gap (related: UPD-02) |
| 028 | [Windows code signing](planned/028-windows-code-signing.md) | Planned | Gap (related: PKG-06, WIN-19) |
| 029 | [GitHub Pages deploy workflow](planned/029-github-pages-deploy-workflow.md) | Planned | Gap (related: WEB-01 to WEB-09, PKG-01) |
| 030 | [Remote-brain consent path](planned/030-remote-brain-consent-path.md) | Planned | Gap (related: WIN-05, WIN-06) |
| 031 | [Homebrew tap publishing](planned/031-homebrew-tap-publishing.md) | Planned | Gap (related: PKG-11) |
| 032 | [Parity fixture generator](planned/032-parity-fixture-generator.md) | Planned | Gap (related: SAF-14, BRN-25) |

Totals: 8 completed, 17 in progress, 7 planned. All 261 inventory IDs are placed in specs 001 to 025.
