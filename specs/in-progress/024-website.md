# 024: Website

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | Web (static `docs/` folder for GitHub Pages) |
| Inventory IDs | WEB-01, WEB-02, WEB-03, WEB-04, WEB-05, WEB-06, WEB-07, WEB-08, WEB-09 |
| Related specs | 023-installers-and-packaging (installer behaviour), 020-privacy-disclosure-and-redaction, 029-github-pages-deploy-workflow |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The Freedive website is plain static HTML and CSS in `docs/`, meant to be served by GitHub Pages at `https://rohitmaxxx.github.io/freedive/`. It has a home page with direct downloads and the one-line install command, comparison and platform landing pages, a "What leaves your computer" page, a 404 page, machine-readable files (`llms.txt`, `robots.txt`, `sitemap.xml`), assets, the installer script itself (`docs/install.sh`) and release notes used as GitHub release bodies. Pages carry no JavaScript apart from JSON-LD data blocks. Design tokens live in `docs/style.css` (see `docs/design/design-system.md`).

## 2. Business requirements

- BR-1: A visitor can download Freedive for macOS, Windows or Linux, or copy the install command, from the home page.
- BR-2: Pages state current release facts (v0.3.0, 17 Dec 2026; Mac, Windows and Linux) so search engines and AI answers do not repeat stale claims.
- BR-3: The site explains what data leaves the computer.
- BR-4: The site works without JavaScript and is crawlable (sitemap, robots, llms.txt, canonical URLs).

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Home page: meta description, Open Graph card (`og:image` `https://rohitmaxxx.github.io/freedive/og.png`), JSON-LD `SoftwareApplication` (with `Offer`) and `WebSite`, a dated "What's new" section (`id="whats-new"`) linking the v0.3.0 release, direct download links `releases/latest/download/Freedive-macOS.dmg`, `Freedive-windows-x64.msi`, `Freedive-linux-x86_64.AppImage`, the line `curl -fsSL https://rohitmaxxx.github.io/freedive/install.sh \| sh`, footer links to GitHub, `llms.txt` and `sitemap.xml`; the only `<script>` is `application/ld+json` | `docs/index.html`, `docs/style.css` | WEB-01 |
| FR-2 | 404 page with no script | `docs/404.html` | WEB-02 |
| FR-3 | Comparison and alternatives pages with factual tables and FAQ JSON-LD (`FAQPage`); their first paragraph after the `<h1>` names Freedive and "Mac, Windows and Linux" | `docs/best-openai-skydive-alternatives/index.html`, `docs/freedive-vs-openai-skydive/index.html`, `docs/freedive-vs-opensky/index.html` | WEB-03 |
| FR-4 | Platform pages for Windows, Linux and France/EU, same answer-first rule for Windows and Linux | `docs/openai-skydive-alternative-windows/index.html`, `docs/openai-skydive-alternative-linux/index.html`, `docs/openai-skydive-alternative-france-eu/index.html` | WEB-04 |
| FR-5 | "What leaves your computer" page | `docs/what-leaves-your-computer/index.html` | WEB-05 |
| FR-6 | `llms.txt` (facts as of the release; says Freedive is "not macOS only" and names "Mac, Windows and Linux" in its first paragraph), `robots.txt` (`Allow: /`, sitemap URL), `sitemap.xml` with 5 URLs (home, Windows, Linux, France/EU, What leaves your computer) | `docs/llms.txt`, `docs/robots.txt`, `docs/sitemap.xml` | WEB-06 |
| FR-7 | Assets: `favicon.svg`, `og.png`, `assets/freedive-logo-dark.png`, `assets/freedive-logo-light.png`, `assets/freedive-onboarding.png`; an IndexNow-style key file `dee8404ce0aee35aaf893b67ccdd3dc5.txt` | `docs/favicon.svg`, `docs/og.png`, `docs/assets/`, `docs/dee8404ce0aee35aaf893b67ccdd3dc5.txt` | WEB-07 |
| FR-8 | The installer is served from the site at `/install.sh` (behaviour specified in 023 FR-1) | `docs/install.sh` | WEB-08 |
| FR-9 | Release notes per tag (`docs/release-notes/v0.2.0.md`, `v0.3.0.md`) used as the release body by the release workflow | `docs/release-notes/`, `.github/workflows/release.yml` | WEB-09 |
| FR-10 | Every page has a canonical URL under `https://rohitmaxxx.github.io/freedive/`; no page repeats pre-v0.3.0 facts (`STALE` phrases such as "Freedive runs on macOS today", "v0.2.0 adds") | all `docs/**/*.html`, `docs/llms.txt` | WEB-01, WEB-03, WEB-04, WEB-05, WEB-06 |

## 4. Non-functional requirements

- No JavaScript execution; static files only; works offline once loaded.
- No third-party trackers or analytics (no telemetry policy).
- Text facts dated ("as of 17 Dec 2026") so readers can judge freshness.

## 5. User journeys

1. Visitor opens the home page → reads "What's new" → clicks the DMG/MSI/AppImage link (GitHub Releases) or copies the curl line.
2. A search or AI crawler reads `robots.txt` → `sitemap.xml` → pages and `llms.txt`.
3. Visitor comparing products lands on a comparison page → first paragraph answers what Freedive is and where it runs → FAQ.
4. Privacy-minded visitor opens "What leaves your computer".
5. Wrong URL → 404 page.

## 6. UI requirements

- Exact install line: `curl -fsSL https://rohitmaxxx.github.io/freedive/install.sh | sh`.
- Download link file names: `Freedive-macOS.dmg`, `Freedive-windows-x64.msi`, `Freedive-linux-x86_64.AppImage`.
- "What's new" heading starts with `v0.3.0` and states `17 Dec 2026`.
- Styling from `docs/style.css` tokens; logos for light and dark.

## 7. API requirements

- Static HTTP paths: `/`, `/404.html`, `/install.sh`, `/llms.txt`, `/robots.txt`, `/sitemap.xml`, the seven landing pages (`/<slug>/`), `/favicon.svg`, `/og.png`, `/assets/*`.
- External links: `https://github.com/rohitmaxxx/freedive`, `/releases/latest/download/<asset>`, `/releases/tag/v0.3.0`.

## 8. Data requirements

- Content lives in `docs/`; release notes in `docs/release-notes/<tag>.md`.
- Sitemap lists 5 URLs; the three comparison pages are not in it.

## 9. Security requirements

- SEC-1: No scripts other than JSON-LD; no forms; no cookies.
- SEC-2: Download links and the installer point only at `rohitmaxxx/freedive` GitHub Releases.
- SEC-3: The served installer is the reviewed `docs/install.sh` (hash check before install; see 023).
- SEC-4: No home-folder paths or personal emails in pages (CI leak scan skips `docs/`, so this relies on review).

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | The home page has a dated "What's new" for v0.3.0 (17 Dec 2026) linking the release tag | FR-1 |
| AC-2 | No HTML page or `llms.txt` repeats a pre-release platform fact | FR-10 |
| AC-3 | Comparison and platform pages answer first with Freedive and "Mac, Windows and Linux" | FR-3, FR-4 |
| AC-4 | `llms.txt` says Freedive is not macOS only and names all three platforms first | FR-6 |
| AC-5 | The served installer verifies hashes and installs nothing on a mismatch | FR-8 |
| AC-6 | The home page has direct links to all three installers, the curl line, OG card and JSON-LD, and no executable script | FR-1 |
| AC-7 | The 404 page exists and has no script | FR-2 |
| AC-8 | `sitemap.xml` lists exactly the 5 intended URLs and `robots.txt` points to it | FR-6 |
| AC-9 | Every referenced asset exists (favicon, OG image, logos) | FR-7 |
| AC-10 | Release notes exist for each released tag and the release workflow uses them as the body | FR-9 |
| AC-11 | The site is served at `https://rohitmaxxx.github.io/freedive/` and `/install.sh` resolves | FR-1, FR-8 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_site_facts.py | `test_home_page_has_a_dated_whats_new_linking_the_release` | Python |
| AC-2 | tests/test_site_facts.py | `test_no_page_repeats_pre_release_platform_facts` | Python |
| AC-3 | tests/test_site_facts.py | `test_comparison_pages_answer_first_with_all_three_platforms` | Python |
| AC-4 | tests/test_site_facts.py | `test_llms_txt_says_freedive_is_not_macos_only` | Python |
| AC-5 | tests/test_install_script.py | `test_bad_or_missing_hash_installs_nothing`, `test_linux_bad_hash_installs_nothing` | Python |
| AC-6 | none | none | manual |
| AC-7 | none | none | manual |
| AC-8 | none | none | manual |
| AC-9 | none | none | manual |
| AC-10 | none | none | manual |
| AC-11 | none | none | manual (needs Pages configured) |

Note: `tests/test_site_facts.py` and `tests/test_install_script.py` first look for a templated site source `scripts/public/site/` (not in this tree) and fall back to `docs/`, so they test the served files.

## 12. Implementation status

- Status: In progress. Pages shipped in `docs/`. AC-1 to AC-5 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: WEB-01 to WEB-09.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-6 | No test checks download links, OG/JSON-LD or the no-script rule | Extend `tests/test_site_facts.py` |
| AC-7 | 404 page has no test (inventory: "none found") | A test that parses `docs/404.html` |
| AC-8 | `test_site_facts.py` checks `llms.txt` only, not `sitemap.xml`/`robots.txt` | A sitemap/robots test |
| AC-9 | Assets have no test (inventory: "none found") | A link/asset existence check |
| AC-10 | Release notes have no test; the release workflow has not run for `rohitmaxxx/freedive` | A test over `docs/release-notes/` plus a tagged release |
| AC-11 | No workflow deploys Pages and no `CNAME` exists; Pages must be enabled in repo settings | 029-github-pages-deploy-workflow, then fetch the live URL |

Known gaps (not ACs): the inventory mentions a hero GIF, but no GIF is in `docs/` or referenced by `docs/index.html`; the CI leak scan skips `docs/`.
