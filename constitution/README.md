# Freedive engineering constitution

These are the binding engineering rules for Freedive. They apply to every change, whoever or whatever writes it:
maintainers, outside contributors, and AI coding agents. [CLAUDE.md](../CLAUDE.md) and [AGENTS.md](../AGENTS.md)
are the short entry points; this folder is the full rule set behind them. When a rule here and an entry point
disagree, fix the disagreement. Do not pick one quietly.

Freedive injects real mouse and keyboard input on people's computers. **Safety and functional parity outrank
everything else, including speed and visual polish.** Every article is read in that light.

## Articles

| # | Article | Read it before you touch |
|---|---|---|
| 01 | [Core Principles](01-core-principles.md) | anything |
| 02 | [Architecture Principles](02-architecture-principles.md) | module boundaries, new files, dependencies, cross-language code |
| 03 | [Coding Standards](03-coding-standards.md) | Python, Swift, Rust, shell; naming, errors, logging |
| 04 | [Security Principles](04-security-principles.md) | `src/freedive/safety/`, `clients/brain/gate/`, input, keys, updater, installers, entitlements |
| 05 | [Testing Requirements](05-testing-requirements.md) | any behaviour change; before saying "done" |
| 06 | [UI/UX Principles](06-ui-ux-principles.md) | `app/Sources/**` views, `docs/*.html`, `docs/style.css` |
| 07 | [API and Data Principles](07-api-and-data-principles.md) | `protocol/`, CLI flags, MCP tools, config fields, local files |
| 08 | [Documentation Principles](08-documentation-principles.md) | `docs/`, `specs/`, `constitution/`, any `*.md` |
| 09 | [AI Agent Rules](09-ai-agent-rules.md) | any work done by an AI agent |
| 10 | [Release and Deployment](10-release-and-deployment.md) | `.github/workflows/`, `scripts/build_dmg.sh`, signing, the update feed |

## How to read a rule

- Rules are numbered per article (`4.3` is rule 3 of article 04) so reviews and commits can cite them.
- **MUST** / **MUST NOT**: mandatory. Breaking one blocks the merge. If it truly cannot be met, the change needs
  an ADR (see amendments below) before it lands.
- **SHOULD** / **SHOULD NOT**: the default. Deviating is allowed with a reason written in the PR or commit.
- Each article ends with **How this is checked**: the test, script, CI target or review step that enforces it.
  A rule that no tool checks is enforced by review: the `security-reviewer`, `qa-engineer` and `architect`
  subagents in `.claude/agents/`, and the maintainer listed in `.github/CODEOWNERS`.

## Enforcement summary

| Check | Command | Covers |
|---|---|---|
| Merge gate | `make ci` | lint, schema, Python tests and coverage floor, Rust clippy and tests, Swift build and tests, security scans |
| Quick local gate | `scripts/validate.sh` | brand check, docs links, Python byte-compile, ruff, protocol schema test |
| Brand | `python3 scripts/check_brand.py` | the upstream name only in attribution |
| Docs links | `python3 scripts/check_docs.py` | relative links in `*.md` under the governed roots |
| Protocol | `make test-protocol` | brain, Swift and Rust against `protocol/freedive-protocol.v1.json` |
| Gate parity | `make test-gate-parity`, `make test-lines-parity` | Python and Rust give the same verdicts and parses |
| Machine paths, emails | `make ci-leaks` | no home-folder paths or personal emails in tracked files |

## Amendments

The constitution changes only in the open:

1. Write an ADR in `docs/decisions/` (format: [08 Documentation Principles](08-documentation-principles.md), rule 8.7)
   that states the rule being added, changed or removed, why, and what it costs.
2. Change the article in the same commit, and update [CLAUDE.md](../CLAUDE.md), [AGENTS.md](../AGENTS.md) and the
   matching file in `.claude/rules/` if they repeat the rule.
3. Name the ADR in the commit message. The maintainer approves it like any other change.

A rule is never weakened silently: not by editing an article without an ADR, not by deleting the test that checks
it, and not by adding an exception in code. A rule that makes the safety gate, the kill switch, takeover or
Dry-run weaker cannot be amended by an AI agent on its own initiative ([09](09-ai-agent-rules.md), rule 9.10).
