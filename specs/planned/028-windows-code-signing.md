# 028: Windows code signing

| Field | Value |
|---|---|
| Status | Planned |
| Platforms | Windows x64 (release build on the CI `msi` job) |
| Inventory IDs | Gap. Related: PKG-06, PKG-07, PKG-12, WIN-19, UPD-02 |
| Related specs | 021-windows-client, 023-installers-and-packaging, 026-update-manifest-signing-tooling |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The Windows MSI and `freedive-windows.exe` ship unsigned. `build-msi.ps1` "builds a file. It does not sign, upload or publish anything", and at the end prints what is "not signed": the client ("until it has a code-signing certificate") and compiled parts of some dependency wheels. Smart App Control judges these by reputation. The embeddable Python is already checked against exact PSF and Microsoft signers. This spec adds Authenticode signing of Freedive's own binaries and of the MSI in the release workflow, and fills the update manifest's `publisher` field.

Listed as missing in: `docs/deployment/build-and-release.md` §5 item 9 ("Windows code signing: not implemented. The MSI and `freedive-windows.exe` ship unsigned"); `clients/windows/packaging/build-msi.ps1` header and the "What still ships unsigned" block.

## 2. Business requirements

- BR-1: Windows users can install and run Freedive under Smart App Control and SmartScreen without reputation warnings for Freedive's own files.
- BR-2: The updater can bind a Windows update to a known publisher (`windows-x64` `publisher` in the manifest).
- BR-3: Unsigned release builds stay possible for forks, in the same way the DMG falls back to ad-hoc signing.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Sign `freedive-windows.exe` with Authenticode (SHA-256 digest, RFC 3161 timestamp) after the `cargo build --locked --release` step and before WiX packs it. | `build-msi.ps1` step 1 | PKG-06, WIN-19 |
| FR-2 | Sign the built `Freedive-<version>-x64.msi` the same way. | `build-msi.ps1` step 4 | PKG-06 |
| FR-3 | Leave the PSF and Microsoft signatures on the embeddable Python unchanged. The existing exact-signer check keeps running. | `build-msi.ps1` `$MsSigners`, PSF signer check | PKG-06 |
| FR-4 | Signing runs only when all signing secrets are present in the `release` environment. A partial set fails the job. No secrets means an unsigned MSI, as today. This matches the DMG's "all or none" rule. | `release.yml` (`SET_*` all-or-none check for macOS) | PKG-12 |
| FR-5 | `check-msi.ps1` (CI `msi` job) verifies `Get-AuthenticodeSignature` is `Valid` for the installed `freedive-windows.exe` and for the MSI when signing ran. | `clients/windows/packaging/check-msi.ps1` | PKG-07 |
| FR-6 | The "not signed" list printed by `build-msi.ps1` no longer contains `freedive-windows.exe` when signing ran. | `build-msi.ps1` `$Unsigned` | PKG-06 |
| FR-7 | The update manifest's `windows-x64.publisher` holds the signer subject when signed, else `null` (026). | `update.py` `ASSET_KEYS` | UPD-02 |
| FR-8 | Document the certificate type, secrets and the unsigned fallback in `docs/deployment/build-and-release.md` §3.2 and §5. | — | — |

## 4. Non-functional requirements

- The signing tool comes from the pinned Windows SDK on the runner, or is pinned by version and SHA-256 in the same way as other build tools (`docs/deployment/build-and-release.md` §4).
- Timestamping keeps signatures valid after the certificate expires.
- The build stays reproducible apart from signatures: `RUSTFLAGS` path remapping and the leak check are unchanged.

## 5. User journeys

1. A maintainer adds the certificate secrets to the `release` environment.
2. Tag `vX.Y.Z` runs `release.yml`. The `msi` job builds, signs the client and the MSI, then runs `check_msi.py` and `check-msi.ps1`.
3. A user downloads `Freedive-windows-x64.msi`. Windows shows "Freedive" as a verified publisher.

## 6. UI requirements

None in Freedive. The Windows installer dialog shows the verified publisher.

## 7. API requirements

- New `release` environment secrets (names proposed): `WINDOWS_CERT_PFX` (base64), `WINDOWS_CERT_PASSWORD`, or cloud-signing credentials. Names only, never values.
- New optional `build-msi.ps1` parameter, for example `-SignCommand` or `-CertificateThumbprint`. The script stays usable without it.

## 8. Data requirements

- No new files in the release. `scripts/ci/release_files.py` `ALLOWED` is unchanged.
- The certificate and password are never written to the workspace beyond the job's temporary store, and are removed at job end.

## 9. Security requirements

- SEC-1: Signing secrets are only in the `release` environment, used only by the `msi` job. `ci.yml` stays secret-free.
- SEC-2: A partial secret set fails the job instead of silently shipping unsigned.
- SEC-3: Only Freedive's own binaries and the MSI are signed. Third-party wheels keep their own signature state.
- SEC-4: Actions used for signing are pinned by commit SHA (`scripts/ci/gate.py workflows`).

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | With signing secrets set, the release MSI and the installed `freedive-windows.exe` report `Valid` Authenticode signatures with a timestamp. | FR-1, FR-2, FR-5 |
| AC-2 | With no signing secrets, the `msi` job still produces an unsigned MSI and passes. | FR-4 |
| AC-3 | With only some signing secrets, the `msi` job fails before building. | FR-4, SEC-2 |
| AC-4 | The PSF and Microsoft signer checks on the embeddable Python still run and still fail on a wrong signer. | FR-3 |
| AC-5 | `release.yml` passes the workflow policy (`scripts/ci/gate.py workflows`, zizmor): signing secrets only in the `release` environment, actions pinned. | SEC-1, SEC-4 |
| AC-6 | A manifest built for a signed release carries a non-null `windows-x64.publisher` that `update.parse_manifest` accepts. | FR-7 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | CI `msi` job via `clients/windows/packaging/check-msi.ps1` (extend; to be written) | n/a | manual / CI (needs a certificate) |
| AC-2, AC-3 | `tests/test_windows_msi_installer.py` (extend; to be written) | to be written | Python |
| AC-4 | `tests/test_windows_msi_python.py` (exists; keep passing) | file | Python |
| AC-5 | `tests/test_ci_gate.py` (extend; to be written) | to be written | Python |
| AC-6 | `tests/test_sign_update.py` (spec 026; to be written) | to be written | Python |

## 12. Implementation status

- Status: Planned. Not implemented.
- Exists today: exact-signer checks for the bundled python.org runtime; a printed list of unsigned PE files; the macOS all-or-none secret pattern to copy.
- Missing: a code-signing certificate, signing steps for `freedive-windows.exe` and the MSI, signature checks in `check-msi.ps1`, and a filled `publisher` in update manifests.
- Inventory IDs referenced: PKG-06, PKG-07, PKG-12, WIN-19, UPD-02.
- Date: 2026-12-19.
