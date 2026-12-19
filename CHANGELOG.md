# Changelog

All notable changes to Freedive. Dates are UTC. Freedive is based on Freefall v0.3.0 (MIT); upstream history is
in [docs/release-notes/](docs/release-notes/) and [NOTICE.md](NOTICE.md).

## [Unreleased]: 2026-12-19, the first Freedive tree

### Added
- The Freedive brand: the name across the code, the CLI `freedive`, env `FREEDIVE_*`, bundle ID `ai.freedive.app`,
  data dirs `~/Library/Application Support/Freedive` and `~/.freedive`, new MSI GUIDs, and the repository `rohitmaxxx/freedive`.
- The "Depth" visual identity: new tokens (`lagoon`, `buoy`, `coral`, `surfaced`, `abyss` …), rounded typography,
  capsule controls, a depth-band illustration with light and bubbles, a pearl companion, and a new app icon, logo,
  favicon, social card and website styling ([docs/design/design-system.md](docs/design/design-system.md)).
- AI-native governance: `CLAUDE.md`, `AGENTS.md`, `constitution/`, `.claude/` agents, skills and rules, `docs/`
  (architecture, security, API, features, ADRs), `specs/`, `tasks/`.
- Developer scripts: `scripts/setup.sh`, `dev.sh`, `test.sh`, `validate.sh`, `check_brand.py`, `check_docs.py`,
  `scripts/rebrand/rebrand.py`, `scripts/brand/make_brand.swift`.

### Changed
- `SECURITY.md`: a concrete private reporting link; "No keys on disk" corrected to "No keys in files".
- Website and README: upstream traction and origin claims and the sponsor banner removed; screenshots replaced
  with renders of the redesigned app.

### Unchanged on purpose
- All functionality, protocols, CLI flags and safety behaviour of Freefall v0.3.0 (ADR 0005). Known inherited
  issues are listed in [tasks/backlog.md](tasks/backlog.md).
