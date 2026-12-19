# Build, CI/CD, packaging and release

Freedive is a rebrand of Freefall (MIT). This file describes the build and release machinery that came with that code: `Makefile`, `.github/`, `scripts/`, `packaging/homebrew/`, `clients/windows/packaging/`, `clients/linux/packaging/`, `docs/install.sh` and the updater feed. Paths are relative to the repo root.

## 1. Makefile targets

Variables: `PY := .venv/bin/python`, `CLI := $(PY) -m freedive.cli`, `RUST_TOOLCHAIN := 1.98.1`, `WINDOWS_TARGET := x86_64-pc-windows-msvc`, `LINUX_TARGET := x86_64-unknown-linux-gnu`, `COV_FLOOR := 80.11` (enforced only on Darwin), `TOOLS_BIN := .tools/bin`, `TPY := .tools/venv/bin` (`Makefile`).

### App and brain

| Target | Does |
|---|---|
| `help` | prints the target list |
| `app` | `FREEDIVE_SIGNING=stable scripts/install.sh`: brain in `.venv`, plus `app/build/Freedive.app` signed with a stable local identity so macOS keeps permissions across rebuilds |
| `app-debug` | same with `--debug` (debug Swift build) |
| `app-stable` | alias of `app` |
| `app-adhoc` | `FREEDIVE_SIGNING=adhoc scripts/install.sh` (permissions drop on each rebuild) |
| `forget-signing` | deletes `~/Library/Keychains/freedive-signing.keychain-db` and `~/Library/Application Support/Freedive/signing-keychain.pass` |
| `brain-only` | `scripts/install.sh --brain` (no Swift build) |
| `open` | `open app/build/Freedive.app` |
| `brain` | `$(CLI) serve` on `ws://127.0.0.1:8765` |
| `doctor` | `$(CLI) doctor` |
| `demo` | `$(CLI) run --provider fake:demo --decider local --text "show me a dry run"` (no key) |
| `dmg` | `scripts/build_dmg.sh` produces `dist/Freedive.dmg` |
| `dmg-check` | `scripts/check_dmg.sh` |
| `clean` | `rm -rf .venv app/build app/.build build/dmg dist` |
| `.venv/bin/python` (file target) | `scripts/install.sh --brain` |

### Tests

| Target | Does |
|---|---|
| `test` | `test-python` + `test-swift` |
| `test-python` | installs `-e '.[dev]'` (pip, falls back to uv), then `pytest -p no:cacheprovider` |
| `test-swift` / `test-macos` | `app/scripts/test.sh` |
| `venv` | creates `.venv` (uv if present, else `python3 -m venv`) and installs `-e '.[dev]'`. Never writes the installed app's brain path |
| `test-all` | `test-brain` + `test-macos` + `test-clients` |
| `test-brain` | full pytest |
| `test-protocol` | `tests/test_protocol_spec.py`; Swift `--filter ProtocolSpecTests`; cargo `--test spec` for `freedive-client-core` and `freedive-protocol` |
| `test-gate-parity` | `tests/test_gate_parity_fixture.py`; `cargo test -p freedive-gate`; release-mode `--test backtracking` |
| `test-lines-parity` | `tests/test_lines_parity_fixture.py`; `cargo test -p freedive-pycompat -p freedive-lines` |
| `test-clients` | `FREEDIVE_PYTHON=<abs .venv python> cargo test --locked` (whole workspace) |
| `test-windows` / `test-linux` | `cargo test -p freedive-windows` / `-p freedive-linux` |
| `check-windows` | `cargo check --workspace --all-targets --target x86_64-pc-windows-msvc` with `RUSTFLAGS=-D warnings`, using the pinned toolchain's cargo and rustc |
| `check-linux` | `rustup toolchain install 1.98.1 --target x86_64-unknown-linux-gnu`, then check `freedive-linux` + `freedive-client-core` with `--tests` |
| `e2e-linux` | Linux only: `clients/linux/scripts/e2e.sh` with `FREEDIVE_PYTHON` |
| `appimage-linux` | Linux x86_64 only: `clients/linux/packaging/build-appimage.sh`. Never publishes |
| `build-clients` | `cargo build --locked --release` (workspace) |
| `bench-speed` | `scripts/bench_speed.py $(ARGS)` (offline latency benchmark) |
| `bench-report` | `scripts/bench_report.py` renders `BENCHMARKS.md` from `benchmarks/*.json` |

### CI gate (`make ci`)

| Target | Does |
|---|---|
| `ci` | `ci-lint ci-schema ci-python ci-rust ci-swift ci-security`, in that order, stopping at the first failure |
| `tools` | `tools-python tools-gitleaks tools-actionlint tools-cargo-deny` |
| `tools-<name>` | `scripts/ci/tools.sh <name>`: pinned, SHA-256-checked tools into `.tools/` |
| `fmt` | `ruff check --fix .`, `ruff format .`, `cargo fmt --all` |
| `ci-lint` | `ci-style` + `ci-types` |
| `ci-style` | `ruff check .`, `ruff format --check .`, `cargo fmt --all --check` |
| `ci-types` | mypy over `src/freedive`. **Report only**: prints the error count and never fails |
| `ci-schema` | `pytest tests/test_protocol_spec.py` |
| `ci-python` | `coverage run -m pytest`, then `coverage report --fail-under=$(COV_FAIL_UNDER)` (80.11 on macOS, 0 elsewhere) |
| `ci-rust` | clippy `-D warnings` (host), then clippy `-D warnings` for the msvc target (fails if that target is not installed), then `cargo test` with `FREEDIVE_PYTHON`, then release-mode `freedive-gate --test backtracking` |
| `ci-swift-lint` | fails on a bare `@State` in `app/Sources` or `app/Tests` (views must use `@ViewState`; upstream #386) |
| `ci-swift` | `ci-swift-lint`, then on Darwin `swift build --package-path app && app/scripts/test.sh` |
| `ci-security` | `ci-secrets ci-deps ci-workflows ci-leaks ci-conflicts` |
| `ci-secrets` | `gitleaks detect --redact` over the full git history (`.gitleaksignore` lists reviewed false positives) |
| `ci-deps` | `gate.py pins` → `pip-audit --strict` on every exact pin; `pip-audit --require-hashes` on `scripts/brain-lock.txt` and `scripts/ci/requirements-tools.txt`; `cargo-deny check` |
| `ci-workflows` | `scripts/ci/test_tools.sh`, `actionlint`, `zizmor --min-severity low .github`, `gate.py workflows` |
| `ci-leaks` | `gate.py leaks`: no home-folder paths (`/Users/<name>`, `/home/<name>`, `C:\Users\<name>`) or non-placeholder emails in tracked text files. `docs/` is skipped |
| `ci-conflicts` | `gate.py conflicts`: no merge-conflict markers in any tracked text file, `docs/` included |

## 2. CI workflows

All workflows use `permissions: contents: read` at the top level (Scorecard uses `{}`), `persist-credentials: false` on checkout, actions pinned by commit SHA, and a `timeout-minutes` on every job. `scripts/ci/gate.py workflows` enforces this policy (no `pull_request_target`, no `continue-on-error`).

### 2.1 `.github/workflows/ci.yml` ("CI")

Triggers: `push` to `main`, `pull_request`, `workflow_dispatch`. Concurrency cancels superseded PR runs. Env: `RUST_TOOLCHAIN=1.98.1`, `PYTHONDONTWRITEBYTECODE=1`, `CARGO_TERM_COLOR=never`. **No secrets.**

| Job | Runner | Runs |
|---|---|---|
| `lint` | ubuntu | Python 3.12, rustfmt from the pinned toolchain, `make ci-lint` |
| `schema` | ubuntu | `make ci-schema` |
| `python-{macos,ubuntu,windows}` | matrix | `make ci-python` (macOS/Linux). On Windows: `pip install -e ".[dev]"` + `pytest` (known Windows failures are skipped by name in `tests/conftest.py`) |
| `rust-{macos,ubuntu,windows}` | matrix | toolchain + clippy + msvc target. `make ci-rust` on macOS/Linux. On Windows: clippy + `cargo test` with `FREEDIVE_PYTHON`, then each `freedive-windows --test e2e_windows` test in its own process with `FREEDIVE_WINDOWS_E2E=1` (fixture app, UIA, capture, hooks on the runner desktop) |
| `linux-e2e` | ubuntu | apt: `xvfb at-spi2-core dbus dbus-x11 python3-gi gir1.2-gtk-3.0 libpipewire-0.3-dev clang`; `clients/linux/scripts/e2e.sh`; `cargo build -p freedive-linux --features pipewire`; `build-appimage.sh` (built, never uploaded) |
| `swift` | macos | `make ci-swift` |
| `install` | macos | `scripts/install.sh --debug` then `make doctor` (CI only: writes app settings) |
| `gitleaks` | ubuntu | `fetch-depth: 0`, `make ci-secrets` |
| `audit` | ubuntu | `make ci-deps` |
| `workflows` | ubuntu | `make ci-workflows` |
| `leak-scan` | ubuntu | `make ci-leaks` |
| `dependency-review` | ubuntu, PRs only | `actions/dependency-review-action`: fail on high severity, license allow-list (MIT, Apache-2.0, BSD-2/3, ISC, MPL-2.0, PSF-2.0, Python-2.0, Unicode-3.0, Unlicense, 0BSD, Zlib, CC0-1.0, IJG) |
| `msi` | windows | Python 3.13, `build-msi.ps1 -HostPython python`, `scripts/ci/check_msi.py tables`, `check-msi.ps1` (installs, checks, uninstalls). Build only |

The required check names are listed in the header comment of `ci.yml`.

### 2.2 `.github/workflows/codeql.yml` ("CodeQL")

Triggers: push to `main`, `pull_request`, weekly cron `17 4 * * 1`, `workflow_dispatch`. Job `codeql-{python,rust,actions,swift}` (Swift on macOS with `swift build --package-path app`), `queries: security-and-quality`. Job permission: `security-events: write`. No secrets.

### 2.3 `.github/workflows/scorecard.yml` ("Scorecard")

Triggers: push to `main`, weekly cron `41 5 * * 2`, `branch_protection_rule`, `workflow_dispatch`. Never on PRs. `ossf/scorecard-action` with `publish_results: true` (needs `id-token: write`), uploads SARIF to code scanning. No secrets.

### 2.4 `.github/workflows/release.yml` ("Release")

Trigger: `push` of tags `v*`. Concurrency `release-<ref>`, never cancelled. Env: `RUST_TOOLCHAIN=1.98.1`.

| Job | Needs | Runner | Does |
|---|---|---|---|
| `version` | | ubuntu | Fails unless `$GITHUB_REF_NAME == "v" + pyproject.toml [project].version` |
| `dmg` | version | macos, **environment `release`** | Refuses partial signing config. Imports the `.p12` into a temporary keychain and sets `FREEDIVE_SIGN_ID`. Writes the notary `.p8` and sets `FREEDIVE_NOTARY_KEY`. Runs `scripts/build_dmg.sh` and `scripts/check_dmg.sh`. Uploads `Freedive-macOS.dmg` (artifact `release-dmg`, 7 days). Always deletes the keychain and key |
| `appimage` | version | ubuntu | apt `libpipewire-0.3-dev clang file`, `build-appimage.sh`, uploads `Freedive-linux-x86_64.AppImage` |
| `msi` | version | windows | Parses `vMAJOR.MINOR.PATCH`, `build-msi.ps1 -Version`, `check_msi.py tables`, `check-msi.ps1`, uploads `Freedive-windows-x64.msi` |
| `draft-release` | all four | ubuntu, `contents: write`, `id-token: write`, `attestations: write` | Downloads `release-*` into `dist/`. Fills the Homebrew cask (`scripts/ci/fill_cask.py`) into `dist/freedive.rb`. Writes the SBOM via `gh api repos/$GITHUB_REPOSITORY/dependency-graph/sbom` to `dist/freedive-sbom.spdx.json`. Writes `SHA256SUMS`. Runs `scripts/ci/release_files.py dist`. Runs `actions/attest-build-provenance` on `dist/*`. Then `gh release create --draft --verify-tag` (notes from `docs/release-notes/<tag>.md` if present, else `--generate-notes`), or uploads into an existing draft. Refuses if the release is already published |

Secrets referenced (names only, all in the GitHub Environment `release`, read only by the `dmg` job):

| Secret | Purpose | Required |
|---|---|---|
| `MACOS_CERT_P12` | base64 of the Developer ID Application `.p12` | all-or-none with the four below |
| `MACOS_CERT_PASSWORD` | `.p12` password | all-or-none |
| `NOTARY_KEY` | App Store Connect API key `.p8` text | all-or-none |
| `NOTARY_KEY_ID` | its key id | all-or-none |
| `NOTARY_ISSUER` | its issuer id | all-or-none |
| `MACOS_SIGN_ID` | identity name. Optional when the `.p12` holds exactly one Developer ID Application identity | optional |
| `github.token` (automatic) | `GH_TOKEN` for the SBOM API and `gh release` | automatic |

Zero of the five secrets set: the DMG is ad-hoc signed and not notarized (a `::notice::`). Some set: the job fails.

### 2.5 Other `.github/` files

| File | Content |
|---|---|
| `.github/CODEOWNERS` | `* @rohitmaxxx` |
| `.github/dependabot.yml` | weekly (Monday) grouped updates for `github-actions`, `pip` (`/` and `/scripts/ci`), `cargo` (`/clients`), with a 14-day cooldown |
| `.github/pull_request_template.md` | checklist: `make ci` passes, offline tests, exact pins, no new endpoints/telemetry, safety rules hold |

## 3. Release pipeline end to end

```
bump version files ──> tag vX.Y.Z ──> release.yml
   version ─┬─> dmg      (macOS: build_dmg.sh → check_dmg.sh)       ─┐
            ├─> appimage (Linux: build-appimage.sh)                  ├─> draft-release: cask, SBOM, SHA256SUMS,
            └─> msi      (Windows: build-msi.ps1 → check-msi.ps1)   ─┘    release_files.py, provenance, DRAFT
maintainer: review draft ──> publish ──> (manual) signed update manifest, Homebrew tap, Pages
```

### 3.1 macOS DMG (`scripts/build_dmg.sh`, `scripts/dmg_brain.py`, `scripts/check_dmg.sh`)

| Step | Detail |
|---|---|
| Preconditions | macOS on arm64, Swift 6, host Python 3.11+ |
| Plan | `dmg_brain.py plan` picks a mode: `adhoc` (no `FREEDIVE_SIGN_ID`), `signed` (identity, no notary credentials), `notarize` (identity + `FREEDIVE_NOTARY_PROFILE`, or all of `FREEDIVE_NOTARY_KEY`/`_KEY_ID`/`_ISSUER`), or `error` (notary key only partly set) |
| App | `FREEDIVE_CONFIG=release FREEDIVE_SIGNING=adhoc FREEDIVE_LOCAL_SIGN=0 app/scripts/bundle.sh`. Copied to `build/dmg/stage`, `strip -S` |
| Brain | `dmg_brain.py stage`: python-build-standalone CPython **3.13.18** (release `20261124`, aarch64, SHA-256 pinned in `RUNTIME`) into `Freedive.app/Contents/Resources/brain`. Dependencies from `scripts/brain-lock.txt` with `--require-hashes --no-deps`, PyPI only. Fails if lock and `pyproject.toml` pins differ. Unused stdlib parts are pruned |
| Sign | `dmg_brain.py sign`: signs inside out (brain Mach-O files, then the app). Hardened runtime with a Developer ID |
| Leak check | `dmg_brain.py leaks`: fails if the build root or home folder appears in the app |
| Notarize | when mode is `notarize`: `xcrun notarytool submit --wait` and `stapler staple`, for the app and then the DMG |
| DMG | `hdiutil create -fs APFS -format ULMO`, codesigned when there is an identity, `hdiutil verify`, writes `dist/SHA256SUMS` |
| Check | `check_dmg.sh` mounts read-only, verifies the signature, runs the app's self-test with `PATH=/bin:/sbin` (no outside Python), checks that the bundled brain ran a dry run. Output goes to `build/dmg/check/` (`FREEDIVE_CHECK_OUT`) |

### 3.2 Windows MSI (`clients/windows/packaging/`)

| File | Role |
|---|---|
| `build-msi.ps1` | (1) `cargo build --locked --release -p freedive-windows` with `RUSTFLAGS=-C target-feature=+crt-static --remap-path-prefix=<root>=freedive --remap-path-prefix=<cargo home>=cargo`, then `check_msi.py imports` (no VC++ runtime DLL). (2) python.org embeddable **3.13.17** (`$PythonSha256` pinned). Fails unless each PSF/Microsoft binary is signed by its expected signer. (3) Brain dependencies from `scripts/brain-lock-windows.txt` (`--require-hashes --only-binary :all:`, PyPI only), installed by a host Python of the same minor version. (4) WiX Toolset **5.0.2** via `dotnet tool install`, producing `out/Freedive-<version>-x64.msi`. Default `-Version 0.3.0`. Does not sign or upload |
| `Freedive.wxs` | per-machine install into Program Files\Freedive. `bin\` added to system PATH. Start menu shortcut to `freedive.cmd`. `WixUI_Minimal`. Fixed `UpgradeCode` GUID. ARP links point at the GitHub repo |
| `freedive.cmd` | Start menu launcher: starts the brain unless one answers, sets up the owner token, asks for tasks, runs the client in dry-run |
| `freedive-brain.cmd`, `bin/freedive-brain.cmd` | runs `brain\python\python.exe -I -B -m freedive.cli serve` (the `bin\` copy forwards to it) |
| `check-msi.ps1` | silent install, checks Apps and features entry, Start menu entry, PATH and imports of the installed brain, then uninstalls and checks removal |
| `scripts/ci/check_msi.py` | `tables` (MSI ships launchers, Start menu entry, PATH, setup pages) and `imports` |

### 3.3 Linux AppImage (`clients/linux/packaging/`)

| Step | Detail |
|---|---|
| Build client | `build-appimage.sh [--no-pipewire]`, Linux x86_64 only. `cargo build --locked --release -p freedive-linux --features pipewire` with `--remap-path-prefix` for `$HOME`, `CARGO_HOME` and the repo, `CARGO_TARGET_DIR=.scratch/appimage/target` |
| Pinned downloads (SHA-256 checked) | python-build-standalone CPython **3.12.16** (`20261124`, x86_64 linux-gnu), `appimagetool` 1.9.1, type2 runtime `20251108` |
| Brain | `pip install --only-binary :all: --no-binary freedive <repo>` into the bundled Python. Note: this does **not** use a hash lock. `__pycache__` and `direct_url.json` are removed |
| Leak check | greps the client, AppRun, desktop file and the `freedive` package for `$HOME` and the repo path |
| Output | `.scratch/appimage/Freedive-x86_64.AppImage`, not published |
| `AppRun` | `Freedive.AppImage [client flags]` starts the brain on 127.0.0.1:8765 if none is running, then the client. `brain` or `client` subcommands run one only. Checks for host libpipewire (`FREEDIVE_OS_RELEASE` overrides `/etc/os-release` for the hint) |
| `freedive.desktop`, `freedive.svg` | desktop entry and icon |

### 3.4 Checksums, SBOM, provenance

- `SHA256SUMS` lists every file in `dist/`. `scripts/ci/release_files.py` allows only `Freedive-macOS.dmg`, `Freedive-linux-x86_64.AppImage`, `Freedive-windows-x64.msi`, `freedive.rb`, `freedive-sbom.spdx.json` and `SHA256SUMS`. It requires at least one installer and checks every hash.
- Provenance: `actions/attest-build-provenance` over `dist/*`.
- `docs/install.sh` downloads `SHA256SUMS` and the installer from `https://github.com/<REPO>/releases/latest/download/` and refuses on any mismatch.

### 3.5 Update manifest and signing (`src/freedive/update.py`, `src/freedive/update_keys.json`)

| Aspect | Behaviour |
|---|---|
| Feed | `FEED_REPO = "rohitmaxxx/freedive"` (after the rename). GitHub releases API `https://api.github.com/repos/<repo>/releases?per_page=20`. Every request and redirect must be HTTPS to `github.com`, `api.github.com`, `objects.githubusercontent.com` or `release-assets.githubusercontent.com`. User-Agent `Freedive-update-check`, no auth |
| Assets | `freedive-update.json` (manifest, at most 64 KiB) and `freedive-update.json.sig` (base64 Ed25519 signature, at most 4 KiB) on the release |
| Manifest schema 1 | exact top-level keys `schema, version, tag, published, notes_url, assets`. `tag == "v" + version`. `assets` keyed by `macos-arm64` (`name, sha256, size, team_id`), `windows-x64` (`name, sha256, size, publisher`), `linux-x86_64` (`name, sha256, size`). `team_id` must match `[A-Z0-9]{10}`. Size at most 2 GiB |
| Trust | signature verified against public keys in `update_keys.json` (`{"schema": 1, "keys": [{"id": "...", "ed25519": "<base64 32 bytes>"}]}`). Version strictly newer. Size capped while streaming. SHA-256 must match. The Swift installer also compares the candidate's code signature Team ID with the running app and with `team_id` (`app/Sources/FreediveCore/UpdateInstall.swift`) |
| Shipped keys | `update_keys.json` has `"keys": []`. **No key in the build means no verified updates** |
| Who signs | the private key is meant to live off GitHub. **No script, Makefile target or workflow step in this tree creates or signs `freedive-update.json`**, and `release_files.py` would reject it in `dist/`. The only signer is the test helper `tests/fake_github.py` (`keygen`, `sign`, `manifest_for`), used by `tests/test_update.py` and `app/scripts/e2e_update.sh` |
| Test overrides | `FREEDIVE_UPDATE_TEST_FEED` (loopback only) and `FREEDIVE_UPDATE_TEST_KEYS` |

### 3.6 Homebrew cask (`packaging/homebrew/freedive.rb`)

Template with `version "0.0.0"` and an all-zero `sha256` (fails closed). `draft-release` fills both from the tag and the DMG hash into `dist/freedive.rb`. The step summary says "copy it to the tap". **Nothing pushes to a tap.** The URL is `https://github.com/rohitmaxxx/freedive/releases/download/v#{version}/Freedive-macOS.dmg` with `verified: "github.com/rohitmaxxx/freedive/"`. `homepage` is the upstream product domain renamed (`https://freedive.run/`). Requirements: arm64, macOS Sonoma or later. Zap paths are `~/.config/freedive`, `~/.freedive`, `~/Library/Application Support/Freedive`, `~/Library/Logs/Freedive` and `~/Library/Preferences/ai.freedive.app.plist`. A caveat says the app is not notarized.

### 3.7 Website (GitHub Pages) and the one-line installer

- The site is the static `docs/` folder (`index.html`, `install.sh`, `sitemap.xml`, `robots.txt`, `llms.txt`, comparison pages, `release-notes/`). **No workflow deploys Pages.** Pages must be configured in repo settings, presumably "Deploy from a branch: `main` / `docs`" (see open questions).
- `docs/install.sh` is served at `https://rohitmaxxx.github.io/freedive/install.sh` and run with `curl -fsSL … | sh`. It hardcodes `REPO='rohitmaxxx/freedive'` (after rename). On macOS 14+ it verifies the DMG against `SHA256SUMS`, copies `Freedive.app` to `/Applications` (or `~/Applications`), clears quarantine on that app only, and opens it. On Linux it installs the AppImage to `~/.local/bin/freedive`. On Windows it prints the MSI link. It never uses sudo. Overrides: `FREEDIVE_INSTALL_DIR`, `FREEDIVE_NO_OPEN`, `FREEDIVE_RELEASE_URL`, `FREEDIVE_OS`, `FREEDIVE_ARCH`. It refuses to run if `REPO` still contains a `{{` template placeholder.
- Release notes for a tag come from `docs/release-notes/<tag>.md` (`v0.2.0.md` and `v0.3.0.md` are in the tree).

## 4. Dependency pinning and hash-lock policy

| Ecosystem | Pin | Lock / hashes | Enforced by |
|---|---|---|---|
| Python brain | every requirement in `pyproject.toml` (runtime, build, extras) is `name==version` | `scripts/brain-lock.txt` (DMG, macOS arm64, Python 3.13, base + `local-stt`) and `scripts/brain-lock-windows.txt` (MSI, win32, 3.13, base only), both with `--hash=sha256`. Regenerate with `python3 scripts/dmg_brain.py lock` (needs uv; `uv pip compile --generate-hashes --no-deps`, PyPI only) | `scripts/ci/gate.py pins`; `pip-audit`; `dmg_brain.py stage` and `check-lock`/`check-report` in `build-msi.ps1` |
| CI tools | `scripts/ci/requirements-tools.in` (`ruff==0.17.6`, `mypy==2.4.1`, `pip-audit==2.10.1`, `zizmor==1.33.1`) | `scripts/ci/requirements-tools.txt` hashed (`uv pip compile --universal --generate-hashes --python-version 3.11`) | `scripts/ci/tools.sh` (`--require-hashes`) |
| CI binaries | gitleaks 8.30.1, actionlint 1.7.12, cargo-deny 0.22.1 | SHA-256 per platform (macOS arm64, Linux x86_64 only) in `scripts/ci/tools.sh` | `tools.sh` |
| Rust | `=x.y.z` in `Cargo.toml` | `clients/Cargo.lock` checksums, `--locked` everywhere | `cargo-deny` (`clients/deny.toml`) |
| Bundled runtimes | CPython 3.13.18 (DMG), 3.13.17 embeddable (MSI), 3.12.16 (AppImage), WiX 5.0.2, appimagetool 1.9.1 | SHA-256 in `scripts/dmg_brain.py`, `build-msi.ps1`, `build-appimage.sh` (WiX is pinned by version only) | the build scripts |
| GitHub Actions | full commit SHA, with the version in a comment | | `gate.py workflows`, zizmor |
| Updates | Dependabot weekly, 14-day cooldown, each bump must pass `make ci` | | `.github/dependabot.yml` |

## 5. What a maintainer must configure to publish Freedive

| # | Item | Where |
|---|---|---|
| 1 | GitHub repo `rohitmaxxx/freedive`, Actions enabled. Required checks match the job names in `ci.yml` and `codeql.yml` | repo settings, branch protection |
| 2 | Done: `CODEOWNERS` is `* @rohitmaxxx` | `.github/CODEOWNERS` |
| 3 | GitHub Environment named `release` with the five signing/notary secrets (+ optional `MACOS_SIGN_ID`), or none for ad-hoc builds | Settings → Environments |
| 4 | Apple Developer ID Application certificate (`.p12`) and App Store Connect API key (`.p8`, key id, issuer). Bundle id `ai.freedive.app` | Apple Developer account |
| 5 | Ed25519 update key pair. Put the public key (base64 raw 32 bytes) in `src/freedive/update_keys.json` **before** building the releases that should accept updates. Keep the private key off GitHub. Write and sign `freedive-update.json` yourself for each release and upload it with its `.sig` to the published release (no tooling exists for this) | `src/freedive/update.py` |
| 6 | Dependency graph enabled (the SBOM step calls the dependency-graph SBOM API) | Settings → Security |
| 7 | GitHub Pages serving `docs/` so `https://rohitmaxxx.github.io/freedive/install.sh` resolves | Settings → Pages |
| 8 | Homebrew tap repo (if wanted). Copy `dist/freedive.rb` there by hand. Decide on `homepage` | external |
| 9 | Windows code signing: not implemented. The MSI and `freedive-windows.exe` ship unsigned (Smart App Control judges them by reputation) | `build-msi.ps1` |
| 10 | Done 2026-12-19: `Freedive.wxs` has new `UpgradeCode` and component GUIDs (ADR 0002), so Windows treats Freedive as its own product | `clients/windows/packaging/Freedive.wxs` |
| 11 | Release procedure: bump the version in every copy `tests/test_version.py` checks (`pyproject.toml`, `clients/Cargo.toml` + `Cargo.lock`, `app/Resources/Freedive-Info.plist`, `app/Sources/FreediveCore/Protocol.swift`, `build-msi.ps1` default `-Version`, `check-msi.ps1`), optionally add `docs/release-notes/vX.Y.Z.md`, push tag `vX.Y.Z`, review the draft, publish | `release.yml` |

## Unverified / open questions

- **Pages source**: no workflow or `CNAME` exists. The branch/folder setting is inferred from `docs/` contents.
- **Manifest production**: `parse_manifest` says the schema is "shared with the release workflow", but `release.yml` does not produce it. Upstream presumably signs it outside this repo (possibly in the private dev repo, which `update.py` and `CODEOWNERS` mention via `scripts/export_public.py`; that script is not in this tree).
- Resolved: the cask `homepage` and every former upstream-domain URL now point at `https://rohitmaxxx.github.io/freedive/` (ADR 0002). Freedive has no custom domain.
- Whether the AppImage's unhashed `pip install` is intentional: the DMG and MSI use hash locks, the AppImage does not.
