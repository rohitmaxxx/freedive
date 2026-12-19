# ADR 0005: Parity first. Inherited behaviour, including known weaknesses, is kept and fixed through the backlog

- **Status:** Accepted
- **Date:** 2026-12-19

## Context
The documentation pass found upstream behaviours that are questionable but deliberate or harmless at the
defaults: `freedive serve --host 0.0.0.0` is accepted without a warning, the local control socket relies on
folder permissions, `runs_dir` is relative to the working directory, a Settings "Speed" value is saved but never
read, and others. Silently "fixing" them during replication would change behaviour, which the parity requirement forbids.

## Decision
The replication keeps behaviour identical. Every finding is recorded in [tasks/backlog.md](../../tasks/backlog.md)
with a severity. Each fix is a normal change of its own: spec, test, ADR if significant.

## Alternatives
Fixing the issues during the copy. Rejected: it would mix parity work with behaviour changes and make the
before/after test comparison meaningless.

## Consequences
Freedive starts exactly as safe as Freefall v0.3.0, no more and no less. The backlog's security items are first in line.

## Security implications
Known weaknesses are documented in `docs/security/threat-model.md` and the backlog instead of being hidden.
