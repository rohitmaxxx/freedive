# 031: Homebrew tap publishing

| Field | Value |
|---|---|
| Status | Planned |
| Platforms | macOS arm64 (Sonoma or later); CI |
| Inventory IDs | Gap. Related: PKG-11, PKG-12 |
| Related specs | 023-installers-and-packaging |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

`packaging/homebrew/freedive.rb` is a cask template: `version "0.0.0"` and an all-zero `sha256` that fails closed. On each tag, `release.yml` fills both with `scripts/ci/fill_cask.py` and attaches `dist/freedive.rb` to the draft release. The step summary says "copy it to the tap". Nothing pushes to a tap, and no tap repository exists. This spec adds a published tap, `rohitmaxxx/homebrew-freedive`, and a maintainer-run step that copies the filled cask there after the release is published, so `brew install --cask rohitmaxxx/freedive/freedive` works.

Listed as missing in: `docs/deployment/build-and-release.md` §3.6 ("Nothing pushes to a tap") and §5 item 8 ("Homebrew tap repo (if wanted). Copy `dist/freedive.rb` there by hand"); `docs/features/feature-inventory.md` PKG-11 ("filled at release; not published").

## 2. Business requirements

- BR-1: Mac users who manage apps with Homebrew can install and upgrade Freedive with `brew`.
- BR-2: The tap only ever points at a published release whose DMG hash matches `SHA256SUMS`.
- BR-3: Publishing stays a deliberate maintainer action, like publishing the draft release.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Create the tap repository `rohitmaxxx/homebrew-freedive` with `Casks/freedive.rb`. | `docs/deployment/build-and-release.md` §5 item 8 | PKG-11 |
| FR-2 | Copy the filled `freedive.rb` from the published release to the tap. Run by hand or by a `workflow_dispatch` / `release: published` workflow. Never from a draft. | `release.yml` "Draft release (never published here)" | PKG-12 |
| FR-3 | Before pushing, check that the cask's `sha256` equals the `Freedive-macOS.dmg` line in the release's `SHA256SUMS`, and that `version` equals the tag without `v`. | `scripts/ci/fill_cask.py` `fill`; `release_files.py` | PKG-11 |
| FR-4 | Refuse to push a cask still holding the template values (`0.0.0`, an all-zero SHA-256). | `freedive.rb` header comment ("fails closed") | PKG-11 |
| FR-5 | Keep the cask's `url`/`verified` on `github.com/rohitmaxxx/freedive/`, `depends_on arch: :arm64`, `depends_on macos: ">= :sonoma"`, the `zap` paths, and the not-notarized caveat until releases are notarized. | `packaging/homebrew/freedive.rb` | PKG-11 |
| FR-6 | A tap push token, if automated, is a fine-grained token limited to the tap repository, stored only in the `release` environment. | `docs/security/secrets-management.md` §5 | PKG-12 |
| FR-7 | Document the install command and the publishing step in `docs/deployment/build-and-release.md` §3.6 and §5 item 8. | — | — |

## 4. Non-functional requirements

- The cask passes `brew audit --cask --strict` and `brew style` in the tap's own CI.
- `livecheck` (`strategy :github_latest`) keeps reporting the newest published release.

## 5. User journeys

1. A maintainer publishes release `vX.Y.Z`.
2. The maintainer runs the tap step. It downloads `freedive.rb` and `SHA256SUMS`, checks them and pushes `Casks/freedive.rb`.
3. A user runs `brew install --cask rohitmaxxx/freedive/freedive`, or later `brew upgrade`.

## 6. UI requirements

None. Homebrew shows the existing `caveats` text.

## 7. API requirements

- Install command: `brew install --cask rohitmaxxx/freedive/freedive`.
- Optional workflow inputs: `tag` (`vX.Y.Z`).

## 8. Data requirements

- Tap file `Casks/freedive.rb`, the same content as the release's filled `freedive.rb`.

## 9. Security requirements

- SEC-1: The cask's `sha256` is taken from the release, never typed by hand.
- SEC-2: Draft or prerelease releases are never published to the tap.
- SEC-3: Any token is scoped to the tap repository only. `ci.yml` stays secret-free.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | The tap repository exists and holds `Casks/freedive.rb` for the latest published release. | FR-1, FR-2 |
| AC-2 | The tap step refuses a cask whose `sha256` differs from the DMG line in `SHA256SUMS`, or whose `version` differs from the tag. | FR-3 |
| AC-3 | The tap step refuses the unfilled template. | FR-4 |
| AC-4 | The step refuses a draft or prerelease tag. | FR-2, SEC-2 |
| AC-5 | `brew install --cask rohitmaxxx/freedive/freedive` installs `Freedive.app` on a macOS 14+ arm64 machine. | FR-1, FR-5 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1, AC-5 | manual check on a Mac | n/a | manual |
| AC-2 to AC-4 | `tests/test_tap_publish.py` (to be written) | to be written | Python |
| Regression (exists) | `tests/test_ci_gate.py` | `test_release_fills_the_cask_version_and_sha256`, `test_the_real_cask_can_be_filled` | Python |

## 12. Implementation status

- Status: Planned. Not implemented.
- Exists today: the cask template, `scripts/ci/fill_cask.py`, and the `release.yml` step that attaches the filled `freedive.rb` to the draft.
- Missing: a tap repository and any step that publishes the filled cask.
- Inventory IDs referenced: PKG-11, PKG-12.
- Date: 2026-12-19.
