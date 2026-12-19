# 029: GitHub Pages deploy workflow

| Field | Value |
|---|---|
| Status | Planned |
| Platforms | CI (GitHub Actions), Web |
| Inventory IDs | Gap. Related: WEB-01 to WEB-09, PKG-01 |
| Related specs | 024-website, 023-installers-and-packaging |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The website is the static `docs/` folder: `index.html`, `install.sh`, `sitemap.xml`, `robots.txt`, `llms.txt`, comparison and platform pages, `release-notes/`. No workflow deploys it, and there is no `CNAME`. The one-line installer `curl -fsSL https://rohitmaxxx.github.io/freedive/install.sh | sh` only works once Pages serves `docs/`, which today depends on a manual repository setting. This spec adds a pinned, least-privilege Pages workflow that publishes only the site files, runs the site checks first, and never publishes the engineering Markdown under `docs/`.

Listed as missing in: `docs/deployment/build-and-release.md` §3.7 ("No workflow deploys Pages"), §5 item 7, and its open questions ("Pages source: no workflow or `CNAME` exists").

## 2. Business requirements

- BR-1: The install line and download links on the site resolve for every user, with no manual repository setting.
- BR-2: The site that is served matches the reviewed `main` branch.
- BR-3: Engineering documents (`docs/architecture/`, `docs/security/`, `docs/features/`, and the rest) are not published as part of the product site unless chosen on purpose.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Add `.github/workflows/pages.yml`, triggered on push to `main` when site files change, plus `workflow_dispatch`. | `docs/deployment/build-and-release.md` §3.7 | WEB-01 |
| FR-2 | Stage an explicit allowlist of site files: `index.html`, `404.html`, `style.css`, `favicon.svg`, `og.png`, `install.sh`, `llms.txt`, `robots.txt`, `sitemap.xml`, the IndexNow key file, `assets/`, `release-notes/` and each page folder's `index.html`. Every other file is excluded. | `docs/` contents; feature inventory §18 | WEB-01 to WEB-09 |
| FR-3 | Before deploying, run `tests/test_site_facts.py` and `tests/test_install_script.py`. A failure stops the deploy. | existing tests | WEB-01, WEB-08, PKG-01 |
| FR-4 | Check that every URL in `sitemap.xml` maps to a staged file, and that no staged file contains a `{{` template placeholder (`install.sh` already refuses an unrendered `REPO`). | `docs/install.sh`; `docs/sitemap.xml` (5 URLs) | WEB-06, PKG-01 |
| FR-5 | Deploy with `actions/upload-pages-artifact` and `actions/deploy-pages`, both pinned by commit SHA. | `scripts/ci/gate.py workflows` policy | — |
| FR-6 | Permissions: top-level `contents: read`. Only the deploy job gets `pages: write` and `id-token: write`. Checkout uses `persist-credentials: false`. No secrets. | `.github/workflows/ci.yml` conventions | — |
| FR-7 | Document the switch of the repository Pages source to "GitHub Actions" in `docs/deployment/build-and-release.md` §3.7 and §5 item 7. | — | — |

## 4. Non-functional requirements

- Deploy finishes in under 5 minutes. `timeout-minutes` is set on every job.
- `concurrency` group `pages` with `cancel-in-progress: false`, so two deploys never interleave.
- Site stays JavaScript-free (WEB-01). The workflow adds no build step that changes page content.

## 5. User journeys

1. A contributor edits `docs/index.html` and the change merges to `main`.
2. `pages.yml` runs the site tests, stages the allowlist and deploys.
3. A user runs the install line from the README. `https://rohitmaxxx.github.io/freedive/install.sh` returns the reviewed script.

## 6. UI requirements

None (CI only). The served pages are those in spec 024.

## 7. API requirements

- Served base URL: `https://rohitmaxxx.github.io/freedive/`.
- Served installer path: `/freedive/install.sh` (WEB-08).
- No `CNAME` unless a custom domain is chosen; that is a separate decision.

## 8. Data requirements

- The Pages artifact holds only the FR-2 allowlist. No `.md` file from `docs/` subfolders is included (release notes may be published as Markdown, or excluded; decide when implementing).

## 9. Security requirements

- SEC-1: `install.sh` is served only from reviewed `main` content. No deploy runs from pull requests or forks.
- SEC-2: Least-privilege tokens as in FR-6. The workflow passes `scripts/ci/gate.py workflows`, actionlint and zizmor.
- SEC-3: No engineering or security document is published by accident (allowlist, not denylist).

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | `.github/workflows/pages.yml` exists, triggers only on `main` pushes and `workflow_dispatch`, and passes the workflow policy checks (pinned actions, permissions as in FR-6). | FR-1, FR-5, FR-6 |
| AC-2 | The staged artifact contains exactly the allowlisted files, and no file from `docs/architecture/`, `docs/security/`, `docs/features/`, `docs/api/`, `docs/development/`, `docs/deployment/` or `docs/design/`. | FR-2, SEC-3 |
| AC-3 | A deliberately failing site test stops the workflow before the deploy job. | FR-3 |
| AC-4 | Every `<loc>` in `sitemap.xml` maps to a staged file. | FR-4 |
| AC-5 | After a deploy, `https://rohitmaxxx.github.io/freedive/install.sh` returns the same bytes as `docs/install.sh` on `main`. | FR-1, SEC-1 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | `tests/test_ci_gate.py` (extend; to be written) | to be written | Python |
| AC-2, AC-4 | `tests/test_pages_artifact.py` (to be written) | to be written | Python |
| AC-3 | workflow dry run on a branch | n/a | manual / CI |
| AC-5 | post-deploy check with `curl` | n/a | manual |
| Regression (exists) | `tests/test_site_facts.py` | `test_home_page_has_a_dated_whats_new_linking_the_release`, `test_llms_txt_says_freedive_is_not_macos_only` | Python |

## 12. Implementation status

- Status: Planned. Not implemented.
- Exists today: the static site in `docs/` and the site and installer tests. Workflows in the tree: `ci.yml`, `codeql.yml`, `release.yml` and `scorecard.yml`; none deploys Pages.
- Missing: a Pages workflow, an artifact allowlist, and the repository Pages source setting.
- Inventory IDs referenced: WEB-01 to WEB-09, PKG-01.
- Date: 2026-12-19.
