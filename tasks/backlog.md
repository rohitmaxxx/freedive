# Backlog

Findings come from the 2026-12-19 discovery pass (docs/architecture, docs/security, docs/features). Behaviour
inherited from Freefall v0.3.0 is unchanged on purpose ([ADR 0005](../docs/decisions/0005-parity-first-keep-upstream-behaviour.md)).
Each fix needs its own spec, a test and, for anything that changes security, an ADR.

Severity: **High** = blocks a safe public release or weakens safety at a reachable setting; **Medium** = a real
risk or a broken promise with a workaround; **Low** = polish, docs or dead code.

## Release blockers (maintainer action)

| ID | Item | Severity | Status |
|---|---|---|---|
| REL-01 | Create `github.com/rohitmaxxx/freedive`, push, protect `main`, enable 2FA; enable Pages from `docs/` (no deploy workflow exists) | High | Open |
| SEC-01 | Create Freedive's Ed25519 update key **offline**, put the public key in `src/freedive/update_keys.json`, and write manifest-signing tooling (none exists; only `tests/fake_github.py` signs). Until then the updater answers `no_key` | High | Open |
| REL-02 | Release signing: set `MACOS_CERT_P12`, `MACOS_CERT_PASSWORD`, `MACOS_SIGN_ID`, `NOTARY_KEY`, `NOTARY_KEY_ID`, `NOTARY_ISSUER` in the `release` environment, or ship ad-hoc signed and say so | Medium | Open |
| REL-03 | Windows binaries and MSI are not code-signed (SmartScreen warns) | Medium | Open |
| REL-04 | Homebrew cask is filled and attached to the release but no tap is pushed | Low | Open |
| REL-05 | The Python↔Rust parity fixture generator lives in upstream's private repo. Write our own `make parity-fixtures` (today fixtures are patched with the same-length rule, ADR 0002) | Medium | Open |

## Security (inherited)

| ID | Item | Where | Severity |
|---|---|---|---|
| SEC-02 | `freedive serve --host 0.0.0.0` is accepted without a warning. A hand-started brain has no owner token, so anyone who can reach the port gets a session over cleartext `ws://` and can plan with the user's keys | `src/freedive/cli.py` (`cmd_serve`) | High |
| SEC-03 | An empty boolean env var (e.g. `FREEDIVE_CONFIRMATIONS=`) counts as false and turns confirmations off; `FREEDIVE_RISK_CHECK=off` also disables risk scoring for `run --live` | `src/freedive/config.py` | Medium |
| SEC-04 | `freedive run --live --no-tap` is refused only on Windows; on macOS a live run can have no Esc kill switch or takeover | `src/freedive/cli.py` | Medium |
| SEC-05 | The local control channel has no token on macOS/Linux (folder 0700 only); any same-user process can `act`, `run_task` and `observe` | `src/freedive/server/__init__.py` | Medium |
| SEC-06 | The Mac app accepts any `ws://` Brain URL; with auto-start off, frames go in cleartext to that host | `app/Sources/FreediveCore/BrainLaunch.swift` | Medium |
| SEC-07 | The one-line installer proves integrity, not authenticity (SHA256SUMS comes from the same release), then clears quarantine; `FREEDIVE_RELEASE_URL` accepts `file://` | `docs/install.sh` | Medium |
| SEC-08 | `runs_dir` defaults to the relative `runs`: logs with typed text land in whatever folder the CLI was started in; `doctor` reports `<data_dir>/runs` instead | `src/freedive/config.py`, doctor | Medium |
| SEC-09 | Updater test hooks `FREEDIVE_UPDATE_TEST_FEED/KEYS` are honoured by shipped builds (loopback only) | `src/freedive/update.py` | Low |
| SEC-10 | Source installs (`scripts/install.sh`) and the AppImage brain install without hash checking; only DMG/MSI use `--require-hashes` | `scripts/install.sh`, `clients/linux/packaging` | Low |
| SEC-11 | `freedive-client --confirm yes` / `--interrupt-on-input no` can switch safety off in the headless client | `app/Sources/freedive-client/Connect.swift` | Low |
| SEC-12 | Windows control token file relies on default profile ACLs | `src/freedive/server/__init__.py` | Low |
| SEC-13 | The local signing keychain password is in a 0600 file readable by same-user processes (documented by the script) | `app/scripts/local-identity.sh` | Low |
| SEC-14 | ~~`SECURITY.md` said "No keys on disk"~~: reworded to "No keys in files" (Done 2026-12-19) | `SECURITY.md` | Low |
| SEC-15 | `Makefile` refers to a `.gitleaksignore` that is not in the tree | `Makefile` | Low |
| SEC-16 | The Rust safety gate is a parity port that no client links; the Python gate is the only enforcer. Document or link it | `clients/brain/gate/` | Low |

## Product and correctness (inherited)

| ID | Item | Where | Severity |
|---|---|---|---|
| FUN-01 | Protocol schema disagrees with code: `pointer` is sent in `input.audio.end` (schema says empty) and read in `input.text.append` (not in schema) | `protocol/freedive-protocol.v1.json` | Medium |
| FUN-02 | History "Replay in Dry-run" switches the saved global mode to Dry-run permanently | `app/Sources/FreediveApp/HistoryView.swift` | Medium |
| FUN-03 | Settings > Shortcuts says "Confirm / cancel: Return / Esc", but the confirmation pill deliberately has no Return shortcut | `SettingsView.swift` | Low |
| FUN-04 | Settings > General "Speed" (`speed`) is saved but never read | `SettingsView.swift` | Low |
| FUN-05 | There is no control to delete a saved API key, no control for `liveProvider`, and Input Monitoring is not shown in permission rows although Drive requires it | Mac app | Medium |
| FUN-06 | Stale version strings: `session.created` says `freedive/0.2`, the HTTP User-Agent `freedive/0.1`, while the package is 0.3.0 | `src/freedive/server`, providers | Low |
| FUN-07 | `doctor` lists `DEEPGRAM_API_KEY` but there is no Deepgram adapter; `groq` speech-to-text has no default URL or key variable | `src/freedive/audio`, doctor | Low |
| FUN-08 | Routines (`routines.set`) exist in the brain and the protocol but no client uses them | brain, protocol | Low |
| FUN-09 | The README mentions a remote brain over `wss://`; the server has no TLS and the clients accept only loopback brains | README, server | Low |
| FUN-10 | Windows/Linux READMEs describe Drive mode; the CLI refuses `--mode drive` there. Usage lines omit `--yes`, `--seconds`, `--fake` | `clients/*/README.md` | Low |
| FUN-11 | Duplicated Safety and Brain sections on Settings > General and on the Safety and Models panes | `SettingsView.swift` | Low |
| FUN-12 | Unused code: `OBChoiceCard`, `VisualEffect`, `ClientSession.taskAction`, several `Theme` tokens, `first_model.py` (tests only), the privacy frame guard (bench only), the undocumented `freedive-client hit` | various | Low |

## Docs, tooling and UI

| ID | Item | Severity |
|---|---|---|
| DOC-01 | Comments reference files not in this tree: `scripts/export_public.py`, `scripts/public/site/`, `docs/bench-everyday.md`, `app/scripts/bench_pointer.sh`, `clients/macos/`, the upstream "dev repo" | Low |
| DOC-02 | `docs/release-notes/v0.2.0.md` and `v0.3.0.md` describe the upstream releases Freedive is based on (Freefall v0.3.0 and earlier); keep them as history, and start Freedive's own notes at the first Freedive release | Low |
| DOC-03 | `docs/sitemap.xml` omits the three comparison pages; specs/in-progress/024-website.md lists untested site parts | Low |
| UI-01 | README screenshots of the popover, settings and overlay: `app/scripts/ui-shots.sh` needs Screen Recording; add an offscreen PNG path like `--render-onboarding` | Low |
| TEST-01 | Real-machine checks that automated tests can't cover: Wayland portal/PipeWire capture, Windows input on real hardware, notarized DMG first launch, signed update install end to end | Medium |
| TEST-02 | mypy runs report-only (`make ci-types`); drive its error count to zero and make it a gate | Low |
