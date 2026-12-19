# Notice

Freedive is based on **Freefall**, an open-source voice-and-screen computer-use
agent published under the MIT License by the Freefall contributors.

- Upstream project: https://github.com/walidboulanouar/freefall
- Upstream commit imported: `67d375713405aab12cea4bc5eadab121d822af71` (Freefall v0.3.0, 17 Dec 2026)
- Upstream license: MIT, copyright (c) 2026 Freefall contributors. The original
  notice is kept in [LICENSE](LICENSE), as the MIT License requires.

## What changed

Freedive keeps Freefall's functionality and changes its identity:

- The product name, module, crate, target, environment-variable, bundle-ID and
  path names (`freefall` → `freedive`, letter case kept), done by
  [scripts/rebrand/rebrand.py](scripts/rebrand/rebrand.py).
- The visual design: palette, typography, shapes, onboarding art, app icon,
  logo and website.
- Publishing: releases, the installer and the update feed come from
  `rohitmaxxx/freedive`, never from the upstream repository.
- Engineering governance: `CLAUDE.md`, `AGENTS.md`, `constitution/`, `.claude/`,
  `docs/`, `specs/` and `tasks/`.

The complete record is in [docs/decisions/](docs/decisions/) and
[docs/features/feature-parity-report.md](docs/features/feature-parity-report.md).

## References to upstream issues

Comments, tests and release notes carried over from Freefall cite issues and pull requests
as `#NNN` or `public #NNN`. Those numbers refer to the **upstream Freefall**
tracker (https://github.com/walidboulanouar/freefall/issues), not to Freedive's.

## Third-party software

Third-party dependencies keep their own licenses. The Python dependencies are pinned in
[pyproject.toml](pyproject.toml) and hash-locked in `scripts/brain-lock*.txt`. The Rust ones are
locked in `clients/Cargo.lock` and license-checked by `clients/deny.toml`.
