# ADR 0001: Freedive is an independent project based on Freefall v0.3.0

- **Status:** Accepted
- **Date:** 2026-12-19

## Context
Freefall (MIT, `walidboulanouar/freefall`) is a voice-and-screen computer-use agent. Freedive needs the same
capabilities under its own name, design and publishing, without changing the Freefall repository.

## Decision
- Import Freefall at commit `67d375713405aab12cea4bc5eadab121d822af71` (v0.3.0) with `git archive`, which takes tracked files only: no
  build output, virtualenvs, caches or local secrets. Commit the import unchanged as the first commit of a
  **fresh git history**, then rebrand and redesign in later commits. This keeps the baseline reproducible: the
  same tests run on both sides of the diff.
- Keep the MIT notice: `LICENSE` lists "Freedive contributors" and keeps "Freefall contributors". `NOTICE.md`
  records the provenance and what changed.
- `#NNN` and "public #NNN" in comments, tests and release notes refer to the **upstream Freefall** tracker.
- The upstream sponsor banner and upstream traction and origin claims (stars, forks, "built in 30 minutes")
  were removed from the README and the site, because they are facts about Freefall, not Freedive.

## Alternatives
- *Fork with full history:* allowed by the license, but it would mix two products' histories and make a later
  `git log` read as if Freedive's maintainers wrote Freefall's history. Rejected; the import commit names the
  upstream SHA instead.
- *Rewrite from scratch:* would put functional parity at risk. Rejected.

## Consequences
Pulling a later upstream change is a manual port: copy the files, run `scripts/rebrand/rebrand.py`, review,
run the tests. `scripts/check_brand.py` catches anything not rebranded.

## Security implications
The fresh history carries no upstream secrets (none were found in tracked files). The original repository was
read only. Its tracked tree is unchanged at the same commit.
