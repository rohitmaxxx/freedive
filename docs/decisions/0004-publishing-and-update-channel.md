# ADR 0004: Publishing under rohitmaxxx/freedive; the update channel stays inert until Freedive's own key exists

- **Status:** Accepted
- **Date:** 2026-12-19

## Context
The installer (`docs/install.sh`), the website, the Homebrew cask, the MSI support links and the updater
(`src/freedive/update.py`, `FEED_REPO`) all name a GitHub repository. The updater trusts only Ed25519 keys listed in
`src/freedive/update_keys.json`, which ships **empty** upstream: "no key in this build: no verified updates".

## Decision
- Every repository reference is `rohitmaxxx/freedive`. The site is `https://rohitmaxxx.github.io/freedive/`.
  `.github/CODEOWNERS` is `@rohitmaxxx`.
- `update_keys.json` stays empty until the maintainer creates Freedive's own Ed25519 key offline and publishes the
  public half in a release build. Until then, `freedive update check` answers `no_key` and nothing is installed.
  Freedive **never** trusts upstream Freefall's releases or keys.

## Alternatives
- *Keep the upstream feed:* Freefall releases would be offered as Freedive updates. Rejected.
- *Generate a signing key now:* the private key would be created on a developer machine by an automated agent
  and would need secure custody. Left to the maintainer (backlog SEC-01).

## Consequences
Before the first release, the maintainer must create the GitHub repo, enable Pages from `docs/`, set the release
secrets (`MACOS_CERT_P12`, `MACOS_CERT_PASSWORD`, `MACOS_SIGN_ID`, `NOTARY_KEY`, `NOTARY_KEY_ID`, `NOTARY_ISSUER`) if
signing, and create the update key. See [docs/deployment/build-and-release.md](../deployment/build-and-release.md).

## Security implications
The installer checks SHA-256 against the same release's `SHA256SUMS`. That proves integrity, not authenticity, so
publishing rights to `rohitmaxxx/freedive` are as sensitive as a signing key. Protect the account with 2FA.
