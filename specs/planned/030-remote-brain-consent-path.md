# 030: Remote-brain consent path

| Field | Value |
|---|---|
| Status | Planned |
| Platforms | Windows, Linux clients (`clients/core`); brain (`freedive serve`); macOS app Brain URL |
| Inventory IDs | Gap. Related: WIN-05, WIN-06, WIN-07, PRI-04, CLI-12 |
| Related specs | 021-windows-client, 022-linux-client, 012-brain-server-protocol-and-owner-token, 020-privacy-disclosure-and-redaction |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

`protocol/README.md` says "The brain listens on loopback only unless the user opts into a remote brain", and `clients/README.md` says consent names "the brain itself when `--brain` is on another machine". The code for that naming exists: `clients/core/src/disclosure.rs` `brain_recipient` returns "the brain at <host>" for a non-loopback `--brain` URL, and `runner.rs` adds it to the recipients. It can never run, because `runner.rs` first calls `WsTransport::connect`, and `transport.rs` `loopback_addr` refuses every non-loopback host and every `wss://` URL ("the brain must be on this machine (loopback)"). The transport header says "A remote brain over `wss://` is a later, opt-in step." The brain also has no TLS (`server.serve` uses plain `websockets.serve`). This spec defines that opt-in path: an explicit flag, `wss://` only, a consent step that names the remote brain before the first frame, and a brain-side warning for non-loopback binds.

Listed as missing in: `docs/features/feature-inventory.md` "Unverified / open questions" item 5 ("Dead branch for remote brains"); `docs/architecture/system-overview.md` open questions (no TLS in `server.serve`); `docs/security/threat-model.md` T3 residual risk (`serve --host 0.0.0.0` accepted without a warning; the Mac Brain URL accepts any `ws://` or `wss://` host).

## 2. Business requirements

- BR-1: A user can run the brain on another machine they own, for example a GPU box, with an informed, explicit choice.
- BR-2: The screen never leaves the computer for a remote brain without consent that names that brain.
- BR-3: The default stays loopback-only, with no change for current users.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Add an explicit opt-in to the shared client parser (proposed `--remote-brain`). Without it, `loopback_addr` behaviour is unchanged. | `clients/core/src/runner.rs` `parse_args`; `transport.rs` `loopback_addr` | WIN-01, WIN-05 |
| FR-2 | With the opt-in, accept only `wss://HOST:PORT/v1/session`. Refuse `ws://` to a non-loopback host, credentials in the URL, and any other path. | `transport.rs` `loopback_addr` (current refusals) | WIN-05 |
| FR-3 | Verify the server certificate against the system roots. Never accept an invalid certificate. | new (TLS in `WsTransport::connect`) | WIN-05 |
| FR-4 | Show consent naming "the brain at <host>" (`disclosure::brain_recipient`) together with the hosted services, before the first frame. Keep the yes per recipient in `~/.freedive/client-consent.json`. | `disclosure.rs` `brain_recipient`; `consent.rs` `Consent::check` | WIN-06, PRI-04 |
| FR-5 | A remote brain is always a non-owner. The owner token (`FREEDIVE_OWNER_TOKEN`) is never offered to a remote brain. This is already true through `FREEDIVE_OWNER_BRAIN` binding; keep it. | `clients/core/src/owner.rs`; `clients/README.md` (owner proof) | WIN-07 |
| FR-6 | `freedive serve` prints a warning when `--host` is not loopback: no owner token for remote clients, cleartext `ws://`, and a TLS proxy is needed for `wss://`. | `src/freedive/cli.py` `cmd_serve` | CLI-12 |
| FR-7 | Keep Drive refused and confirmations denied with no UI for remote sessions (existing client rules). | `clients/core/src/safety.rs` `ConfirmPolicy::Deny`; `parse_args` (drive refused) | WIN-08 |
| FR-8 | Update `protocol/README.md`, `clients/README.md` and `docs/security/threat-model.md` T3 to describe the opt-in. | — | — |

## 4. Non-functional requirements

- TLS uses a pinned, `cargo-deny`-approved crate. All workspace dependencies stay `=x.y.z` with `--locked` (`clients/Cargo.toml`, `clients/deny.toml`).
- No change to the loopback connect path or its 5 s timeout (`WsTransport::connect(&a.brain, Duration::from_secs(5))`).
- Tests stay offline: a local TLS test server with a test certificate authority.

## 5. User journeys

1. A user runs `freedive serve` behind a TLS proxy on `gpu-box.lan` and sees the non-loopback warning.
2. On a laptop the user runs `freedive-linux --remote-brain --brain wss://gpu-box.lan:8443/v1/session --text "..."`.
3. The client connects, prints the recipients including "the brain at gpu-box.lan", and waits for Enter. Only then is the first frame sent.

## 6. UI requirements

- Consent line: the existing format, with "the brain at <host>" among the recipients (`brain_recipient`).
- Refusal without the opt-in: the existing "the brain must be on this machine (loopback)".

## 7. API requirements

- New client flag (proposed): `--remote-brain`. Exit code 2 for a bad remote URL (existing bad-args code, WIN-02).
- No protocol change: same `/v1/session`, same `session.create`.

## 8. Data requirements

- `~/.freedive/client-consent.json` stores the remote brain recipient string like any other recipient.

## 9. Security requirements

- SEC-1: Never cleartext to a non-loopback brain.
- SEC-2: Consent before the first frame, naming the remote host. No terminal and no `--yes` means no frame (existing rule).
- SEC-3: The owner token never goes to a remote brain.
- SEC-4: A non-loopback bind of the brain is never silent.

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | Without the opt-in, `ws://10.0.0.2:8765/v1/session` and `wss://gpu-box.lan/v1/session` are still refused. | FR-1 |
| AC-2 | With the opt-in, `ws://` to a non-loopback host is refused and `wss://host:port/v1/session` is accepted by the URL check. | FR-2 |
| AC-3 | A TLS server with an untrusted certificate is refused before any `session.create`. | FR-3 |
| AC-4 | A run against a remote brain prints "the brain at <host>" among the recipients and sends no frame before consent. | FR-4 |
| AC-5 | `session.create` to a remote brain carries no `owner_nonce` or `owner_proof` derived from `FREEDIVE_OWNER_TOKEN`. | FR-5 |
| AC-6 | `freedive serve --host 0.0.0.0` prints the non-loopback warning; `--host 127.0.0.1` does not. | FR-6 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | `clients/core/src/transport.rs` | `only_loopback_brains` (exists; keep) | Rust |
| AC-2, AC-3 | `clients/core/src/transport.rs` (unit; to be written) | to be written | Rust |
| AC-4 | `clients/core/src/runner.rs` (unit; to be written). Naming logic exists: `clients/core/src/disclosure.rs::a_brain_on_another_machine_is_a_recipient` | to be written | Rust |
| AC-5 | `clients/core/src/owner.rs` (unit; to be written) | to be written | Rust |
| AC-6 | `tests/test_serve_args.py` (extend; to be written) | to be written | Python |

## 12. Implementation status

- Status: Planned. Not implemented.
- Exists today: `brain_recipient` and its unit test; recipient wiring in `runner.rs`; the loopback-only transport. The remote branch is unreachable.
- Missing: an opt-in flag, TLS in the Rust transport, a reachable consent path, and a brain-side warning for non-loopback binds.
- Inventory IDs referenced: WIN-05, WIN-06, WIN-07, WIN-08, PRI-04, CLI-12.
- Date: 2026-12-19.
