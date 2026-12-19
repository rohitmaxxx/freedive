# 027: Freedive's own Ed25519 update key

| Field | Value |
|---|---|
| Status | Planned |
| Platforms | All (the key ships in every build's brain); maintainer key custody |
| Inventory IDs | Gap. Related: UPD-01, UPD-02, UPD-03 |
| Related specs | 018-updates, 026-update-manifest-signing-tooling |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

`src/freedive/update_keys.json` ships as `{"schema": 1, "keys": []}`. With no key, `update.check` answers `no_key` without making a request, and `update.download` fails with "This build has no update key, so no update can be verified." Freedive needs its own Ed25519 key pair: the public half in `update_keys.json` before the releases that should accept updates are built, and the private half kept offline with a documented custody and rotation procedure. No key from another project may be reused.

Listed as missing in: `docs/deployment/build-and-release.md` §3.5 ("Shipped keys") and §5 item 5; `docs/security/security-overview.md` open questions; `docs/security/threat-model.md` T4 residual risk ("`update_keys.json` is empty"); `docs/security/secrets-management.md` open questions ("key generation, storage and rotation procedure ... must be defined").

## 2. Business requirements

- BR-1: The built-in updater can verify Freedive releases.
- BR-2: A hijacked GitHub account alone cannot ship an update (`update.py` docstring, point 1).
- BR-3: A lost or exposed key can be replaced without leaving users stranded.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Generate one Ed25519 key pair offline. Add the public key (base64 of the raw 32 bytes) to `update_keys.json` as `{"id": "<YYYY-MM>", "ed25519": "<base64>"}`. | `update.py` `load_keys` (format in its docstring) | UPD-02 |
| FR-2 | The key file must still load: every entry exactly 32 bytes, else "This build's update key file has a key that is not an Ed25519 public key." | `load_keys` | UPD-02 |
| FR-3 | Keep the private key off GitHub: no secret, no `vars.*`, no file in the tree. Store it offline (for example a hardware token or an encrypted offline volume) with at least one offline backup. | `docs/security/secrets-management.md` §1, §5 | — |
| FR-4 | Rotation: a new build lists both the old and the new public key. Releases are signed with the new key once builds listing it are out. The old key is dropped from `update_keys.json` one release later. Any listed key verifies (existing behaviour). | `verify_signature` (loops over keys); `tests/test_update.py::test_rotated_keys_any_listed_key_verifies` | UPD-02 |
| FR-5 | Compromise: remove the exposed key from `update_keys.json` in a release that users must install by hand (DMG, MSI, AppImage), and announce it in release notes. | `docs/security/threat-model.md` T4 | UPD-03 |
| FR-6 | Document generation, custody, rotation and compromise steps in `docs/deployment/build-and-release.md` §3.5 and `SECURITY.md`. | — | — |
| FR-7 | The first release with a key keeps answering `no_key` for builds that still ship the empty list. Release notes say that users of such builds must install by hand once. | `update.check` (`status: no_key`) | UPD-01 |

## 4. Non-functional requirements

- Key format: raw Ed25519, 32-byte public key, 64-byte signatures (`verify_signature` checks the length).
- No new dependency: `cryptography` is already used by `update.py` and `tests/fake_github.py`.
- The test override `FREEDIVE_UPDATE_TEST_KEYS` keeps working only with the loopback test feed (`Feed.loopback`).

## 5. User journeys

1. A maintainer generates the key pair offline, commits the public half to `update_keys.json` and stores the private half offline.
2. The next release is built with the key. From the release after it, signed manifests (026) are offered to users of that build.
3. Rotation: the maintainer adds a second public key, ships it, then signs with the new key.

## 6. UI requirements

None. Existing updater strings stay: `no_key` reporting, "The update is not signed by Freedive's update key, so it was refused."

## 7. API requirements

- `freedive update check --json` answers `available`, `up_to_date` or `no_build` instead of `no_key` once a key ships.
- No new CLI flags or environment variables.

## 8. Data requirements

- `src/freedive/update_keys.json`: `{"schema": 1, "keys": [{"id": "...", "ed25519": "..."}]}`, one or two entries.
- The same file reaches the DMG brain, the MSI brain and the AppImage brain through the package (no copy elsewhere).

## 9. Security requirements

- SEC-1: The private key is never on GitHub or any CI runner.
- SEC-2: No key from another project is reused.
- SEC-3: The public key is committed through a reviewed pull request, so a key swap is visible in history.
- SEC-4: Test keys (`tests/fake_github.py` `keygen`) never appear in `update_keys.json`.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | `update_keys.json` lists at least one entry whose `ed25519` value decodes to 32 bytes, and `update.load_keys()` returns it. | FR-1, FR-2 |
| AC-2 | `update.check` against the fake feed with a manifest signed by the matching private key answers `available` with the shipped key file (no `FREEDIVE_UPDATE_TEST_KEYS`). Run by the maintainer once, not in CI, because CI never holds the private key. | FR-1 |
| AC-3 | No public key in `update_keys.json` equals a key produced by `tests/fake_github.py` or a key published by another project. | SEC-2, SEC-4 |
| AC-4 | With two listed keys, a manifest signed by either verifies, and one signed by an unlisted key is refused. | FR-4 |
| AC-5 | `docs/deployment/build-and-release.md` and `SECURITY.md` describe generation, custody, rotation and compromise. | FR-6 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | `tests/test_update.py` (tighten `test_shipped_key_file_is_valid` to require a non-empty list; to be written) | `test_shipped_key_file_is_valid` (exists, checks only that a list loads) | Python |
| AC-2 | manual maintainer check | to be written (procedure) | manual |
| AC-3 | `tests/test_update.py` (to be written) | to be written | Python |
| AC-4 | `tests/test_update.py` | `test_rotated_keys_any_listed_key_verifies`, `test_wrong_key_refused` (exist) | Python |
| AC-5 | review | n/a | manual |

## 12. Implementation status

- Status: Planned. Not implemented.
- Exists today: key loading and verification (`load_keys`, `verify_signature`), multi-key rotation support, and `tests/test_update.py::test_empty_or_missing_key_list_means_no_verified_updates_and_no_request`, which confirms an empty list means no verified updates and no request.
- Missing: a Freedive key pair, the public key in `update_keys.json`, and a written custody and rotation procedure.
- Inventory IDs referenced: UPD-01, UPD-02, UPD-03.
- Date: 2026-12-19.
