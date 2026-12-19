# 01 Core Principles

## Product vision

Freedive is an open-source, model-agnostic **voice-and-screen computer-use agent**. The user talks or types; the
client streams the screen to a model the user chose; the model plans one command per line; every line passes the
safety gate; an executor clicks, types and scrolls on the user's real machine. It runs on macOS (the Swift app in
`app/`), with Windows and Linux clients in preview (`clients/`). It has no account, no server of its own and no
telemetry. Freedive is based on Freefall v0.3.0 (MIT, see [NOTICE.md](../NOTICE.md)) and keeps its functionality
while having its own brand, design and publishing (`rohitmaxxx/freedive`).

## Priorities, in order

1. **Safety of the user's machine.** The gate, the kill switch, takeover-on-input and Dry-run by default.
2. **Functional parity.** Every feature, control, setting, flag and wire field that exists keeps working.
3. **Privacy.** Only the providers the user picked receive data; keys and password fields never leak.
4. **Reliability.** Fail closed, recover visibly, never act on stale state.
5. **Maintainability.** Small modules, one source of truth per fact, tests that explain the why.
6. **Speed and visual polish.**

When two priorities conflict, the higher one wins. Name the trade-off in the PR.

## Rules

1.1 Every change MUST keep the four safety guarantees intact: the safety gate (`src/freedive/safety/`), Esc twice
    within 1 s as the kill switch, takeover on real user input, and Dry-run as the default mode. Details: [04](04-security-principles.md).

1.2 A change MUST NOT remove, hide or disable a feature, control, setting, CLI flag, MCP tool, config field or wire
    field without explicit authorization from the maintainer and an ADR. "Unused" is not a reason by itself.

1.3 Behaviour that users can observe (what is sent, what asks first, what a control does) MUST stay the same across
    a redesign or refactor unless the change is the point of the PR and is documented.

1.4 Code MUST fail closed: an unknown focus, an unusable risk score, a missing confirmation answer, an unreadable
    password-field state or an engine error asks or refuses. It never allows.

1.5 The smallest change that solves the problem SHOULD be preferred over a broader rewrite. A rewrite needs a spec
    in `specs/` and an architect review.

1.6 Each fact (a token value, a protocol field, a config default, a key env var) MUST have one source of truth in
    code. Docs describe it and name the file; they do not redefine it.

1.7 New dependencies MUST be justified, pinned exactly, and recorded in an ADR ([02](02-architecture-principles.md),
    rule 2.8). Prefer the standard library and the existing pins.

1.8 Work MUST NOT be reported as done, tested or verified unless it was. Unverified items are listed as unverified
    ([05](05-testing-requirements.md), rule 5.10).

1.9 Quality is measured, not asserted: `make ci` passes, the coverage floor holds, every bug fix carries a
    regression test, and the docs and specs match the code.

1.10 Freedive MUST NOT send any data anywhere except the model, decision and speech providers the user configured
     and the GitHub update check. No analytics, crash reporting or usage tracking, ever.

## How this is checked

`make ci` (the merge gate, see [CONTRIBUTING.md](../CONTRIBUTING.md)); the PR checklist in
`.github/pull_request_template.md`; the `security-reviewer` and `architect` subagents; maintainer review
(`.github/CODEOWNERS`). Parity is tracked in `docs/features/` and checked by the tests each entry names.
