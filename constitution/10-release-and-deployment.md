# 10 Release and Deployment

Freedive is published from `rohitmaxxx/freedive` only: releases, the installer (`docs/install.sh`, `REPO`), the
update feed (`src/freedive/update.py`, `FEED_REPO`) and the website (GitHub Pages from `docs/`). Background:
`.github/workflows/release.yml`, [docs/security/secrets-management.md](../docs/security/secrets-management.md) (CI
secrets), [docs/deployment/environment.md](../docs/deployment/environment.md) (sections 12 and 16).

## Environments

| Environment | What | Signing |
|---|---|---|
| Local dev | `make app` / `make app-debug` (stable local identity via `app/scripts/local-identity.sh`), `make app-adhoc`, `make brain`, `scripts/dev.sh` | local, stable or ad-hoc |
| CI (`ci.yml`) | every PR and push: the `make ci` jobs plus `install`, `msi`, `linux-e2e` | none; no secrets; `contents: read` |
| Release (`release.yml`, tag `v*`) | DMG, AppImage, MSI, SHA256SUMS, SBOM, build-provenance attestations, a **draft** release | Developer ID + notarization only if all five secrets exist in the `release` environment; otherwise ad-hoc |
| Users | `docs/install.sh` (`curl … \| sh`), the DMG, Homebrew cask (`packaging/homebrew/`), the in-app updater | as released |

## Rules

10.1 Nothing merges unless `make ci` passes (lint, schema, Python with the coverage floor, Rust, Swift, security). CI
     MUST run the same `ci-*` targets as the `Makefile`.

10.2 A release tag MUST be `v<version>` where `<version>` is `pyproject.toml`'s; every other copy (crates, app,
     MSI) follows it (`tests/test_version.py`; the `version` job in `release.yml` refuses a mismatch).

10.3 The release workflow MUST only create **drafts**. A maintainer reads the draft and publishes it by hand. A
     published release MUST NOT be modified or have its assets replaced; ship a new version instead.

10.4 Release assets MUST be listed in `SHA256SUMS`, covered by the SBOM and attested
     (`actions/attest-build-provenance`); `scripts/ci/release_files.py` refuses stray files in `dist/`.

10.5 **macOS signing secrets** (`MACOS_CERT_P12`, `MACOS_CERT_PASSWORD`, `NOTARY_KEY`, `NOTARY_KEY_ID`, `NOTARY_ISSUER`;
     optional `MACOS_SIGN_ID`) MUST live only in the GitHub `release` environment, be all set or all absent (a
     partial set fails the job), and never be printed, committed or copied to another workflow. The temporary
     keychain and key file MUST be removed at the end of the job.

10.6 **Update-manifest signing.** `freedive-update.json` MUST be signed with an Ed25519 key kept **offline** by the
     release maintainer, never stored in GitHub (not a secret, not an artifact, not a variable). Its public half goes
     in `src/freedive/update_keys.json`. Today `update_keys.json` holds no key (`"keys": []`), so the updater answers
     `no_key` and verifies nothing; there is no signing tool in the tree. Adding the key, the signing procedure and
     the rotation plan MUST be done by ADR. A Freefall v0.3.0 key MUST NOT be reused.

10.7 The installer verifies the downloaded DMG/AppImage against `SHA256SUMS` from the same release (integrity, not
     authenticity). Changes to `docs/install.sh` MUST keep HTTPS-only fetches (`--proto '=https,file'`,
     `--proto-redir '=https'`), the checksum check before mounting, never `sudo`, and clearing quarantine only on the
     verified app; they need a `security-audit` pass.

10.8 The bundled brain MUST be installed from the hash lock (`scripts/brain-lock.txt`,
     `scripts/brain-lock-windows.txt`) with `--require-hashes`. A pin change regenerates the lock
     (`python3 scripts/dmg_brain.py lock`) and passes `make ci-deps`.

10.9 **Rollback.** A bad release is handled by publishing a new, higher version; the updater never downgrades. On the
     Mac, the installer keeps the old bundle as `Freedive-previous.app` and rolls back after two failed brain starts
     (`app/Sources/FreediveCore/UpdateInstall.swift`); this behaviour MUST be kept. A draft that fails review is
     deleted, not published.

10.10 Release notes go in `docs/release-notes/v<version>.md`, and the website's "what's new" and platform facts are
      updated with them (`tests/test_site_facts.py`).

10.11 Workflows MUST keep the policy checked by `make ci-workflows`: actions pinned by full commit SHA, read-only token
      by default, `persist-credentials: false`, a timeout on every job, no `pull_request_target`, no
      `continue-on-error`. Write permissions (`contents: write`, `id-token: write`, `attestations: write`) are granted
      only to the `release` job.

10.12 AI agents MUST NOT tag, publish, upload assets, edit release notes of a published release, or change GitHub
      environments and secrets ([09](09-ai-agent-rules.md), rule 9.5).

## How this is checked

`make ci` and CI (`.github/workflows/ci.yml`); `release.yml` jobs `version`, `dmg` (secrets all-or-none, `scripts/check_dmg.sh`),
`appimage`, `msi`, `draft-release`; `tests/test_version.py`, `tests/test_release_files.py`, `tests/test_install_script.py`,
`tests/test_update.py`; `make ci-workflows`; `make ci-deps`; maintainer review of every draft before publishing.
