# 026: Update-manifest signing tooling

| Field | Value |
|---|---|
| Status | Planned |
| Platforms | Maintainer workstation (macOS or Linux), offline signing |
| Inventory IDs | Gap. Related: UPD-02, UPD-03, PKG-12 |
| Related specs | 018-updates, 027-freedive-ed25519-update-key, 023-installers-and-packaging |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The built-in updater (`src/freedive/update.py`) accepts a release only when it carries `freedive-update.json` and `freedive-update.json.sig`, and the signature verifies against a key in `update_keys.json`. Nothing in the repository produces or signs that manifest. `release.yml` does not write it, and `scripts/ci/release_files.py` would reject it in `dist/`. The only signer is the test helper `tests/fake_github.py` (`keygen`, `sign`, `manifest_for`). This spec covers a maintainer tool that builds the schema-1 manifest from a release's installers, signs it offline with Ed25519, checks the result with the updater's own code and uploads both files.

Listed as missing in: `docs/deployment/build-and-release.md` §3.5 ("No script, Makefile target or workflow step in this tree creates or signs `freedive-update.json`"), §5 item 5 ("no tooling exists for this") and its open questions ("Manifest production"); `docs/security/secrets-management.md` open questions; `docs/security/security-overview.md` open questions.

## 2. Business requirements

- BR-1: Users of published releases get verified updates. Today every check answers `no_key` or `no_build`.
- BR-2: The private key stays off GitHub, as `update.py` promises ("signed with Ed25519 by a key that is NOT stored on GitHub").
- BR-3: A maintainer can sign each release in a few repeatable steps, with no hand-written JSON.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Build `freedive-update.json` with exactly the top-level keys `schema, version, tag, published, notes_url, assets` (`TOP_KEYS`), `schema` 1, `tag == "v" + version`. | `update.py` `TOP_KEYS`, `parse_manifest` | UPD-02 |
| FR-2 | Write one asset entry per installer present: `macos-arm64` {`name`, `sha256`, `size`, `team_id`}, `windows-x64` {`name`, `sha256`, `size`, `publisher`}, `linux-x86_64` {`name`, `sha256`, `size`} (`ASSET_KEYS`). Names are the release names `Freedive-macOS.dmg`, `Freedive-windows-x64.msi`, `Freedive-linux-x86_64.AppImage`. | `update.py` `ASSET_KEYS`; `scripts/ci/release_files.py` `INSTALLERS` | UPD-02 |
| FR-3 | Take `sha256` and `size` from the downloaded installers. Refuse when a hash differs from the release's `SHA256SUMS`. | `release_files.py` (`SHA256SUMS` format) | PKG-12 |
| FR-4 | Set `team_id` from the DMG app's code signature (10 characters `[A-Z0-9]`), or `null` for an ad-hoc build. Set `publisher` to the MSI signer's subject, or `null` while the MSI ships unsigned (see 028). | `parse_manifest` (`team_id` regex); `UpdateInstall.swift` `developerIDRequirement` | UPD-03 |
| FR-5 | Sign the exact manifest bytes with Ed25519. Write `freedive-update.json.sig` as base64 of the 64-byte signature plus a newline, the format `verify_signature` reads and `tests/fake_github.py` `sign` writes. | `update.py` `verify_signature` | UPD-02 |
| FR-6 | Read the private key from a local path or prompt given by the maintainer. Never from a GitHub secret, an environment variable set by CI, or the repository. Never write it anywhere. | `docs/security/secrets-management.md` §5 | — |
| FR-7 | Before upload, re-check the output with `update.parse_manifest` and `update.verify_signature` against the repository's `src/freedive/update_keys.json`. Refuse to upload when either fails or the key list is empty. | `update.py` `load_keys` | UPD-02 |
| FR-8 | Upload both files to the release (draft before publishing, or the published release) with `gh release upload`. Never change or re-upload installers. | `release.yml` "Draft release (never published here)" | PKG-12 |
| FR-9 | Document the step in `docs/deployment/build-and-release.md` §3.5 and §5 item 5. | — | — |

## 4. Non-functional requirements

- Manifest at most 64 KiB (`MAX_MANIFEST_BYTES`); signature at most 4 KiB (`MAX_SIGNATURE_BYTES`); each asset `size` greater than 0 and at most 2 GiB.
- Python stdlib plus `cryptography`, the library `update.py` already uses. Runs offline except for the release download and upload.
- Deterministic output: the same inputs give byte-identical JSON (sorted keys, fixed indentation), so a re-run can be compared.
- Tests stay offline. They use `tests/fake_github.py` keys and a temporary folder.

## 5. User journeys

1. A maintainer pushes tag `vX.Y.Z`. `release.yml` builds a draft with installers and `SHA256SUMS`.
2. The maintainer downloads the draft assets, runs the tool with the offline key and gets the manifest and `.sig`. The tool verifies both against `update_keys.json`.
3. The tool uploads both to the draft. The maintainer publishes the release.
4. `freedive update check --json` on an older build answers `available`.

## 6. UI requirements

None (command-line tool). Errors name the failing check in plain words, in the style of `UpdateError`.

## 7. API requirements

- Proposed command: `python3 scripts/release/sign_update.py --tag vX.Y.Z --assets DIR --key PATH [--upload]`. The name is a proposal.
- Exit 0 on success, 1 on any refused check, 2 on usage errors.
- Output files: `freedive-update.json`, `freedive-update.json.sig` (`MANIFEST_NAME`, `SIGNATURE_NAME`).

## 8. Data requirements

- Manifest schema 1 as above. `published` is an ISO 8601 UTC time. `notes_url` is `https://github.com/rohitmaxxx/freedive/releases/tag/vX.Y.Z`.
- No private key material in any output, log or temporary file.

## 9. Security requirements

- SEC-1: The private key never touches GitHub (no secret, no workflow step).
- SEC-2: The tool signs only after the hashes match `SHA256SUMS`, and verifies its own signature before upload.
- SEC-3: It refuses to produce a manifest whose version is not strictly newer than the latest published release, so the "no downgrade" rule (`pick_release`) is not bypassed by mistake.
- SEC-4: Installers are never modified or re-uploaded.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | For a folder with all three installers, the tool writes a manifest that `update.parse_manifest` accepts, with one asset per platform and correct `sha256` and `size`. | FR-1, FR-2 |
| AC-2 | A hash mismatch against `SHA256SUMS` exits 1 and writes nothing. | FR-3 |
| AC-3 | The `.sig` verifies with `update.verify_signature` against the matching public key and fails against another key. | FR-5, FR-7 |
| AC-4 | With an empty `update_keys.json` key list, the tool refuses and uploads nothing. | FR-7 |
| AC-5 | A release signed by the tool and served by `tests/fake_github.py` `FakeGitHub` is reported `available` by `update.check`, and `update.download` verifies the installer. | FR-1 to FR-7 |
| AC-6 | The tool exits 1 when the version is not newer than the latest published release. | SEC-3 |
| AC-7 | A grep of `.github/workflows/` finds no step or secret that reads an update private key. | FR-6 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 to AC-6 | `tests/test_sign_update.py` (to be written) | to be written | Python |
| AC-7 | `tests/test_ci_gate.py` (extend; to be written) | to be written | Python |
| Regression (exists) | `tests/test_update.py` | `test_newer_release_found`, `test_tampered_manifest_refused`, `test_manifest_schema_is_strict` | Python |

## 12. Implementation status

- Status: Planned. Not implemented.
- Exists today: verification only (`update.py` `verify_signature`, `parse_manifest`), and the test signer `tests/fake_github.py`, used by `tests/test_update.py` and `app/scripts/e2e_update.sh`.
- Missing: any tool, Makefile target or workflow step that builds or signs `freedive-update.json`.
- Depends on: 027 (a Freedive key in `update_keys.json`). The `publisher` field depends on 028.
- Inventory IDs referenced: UPD-02, UPD-03, PKG-12.
- Date: 2026-12-19.
