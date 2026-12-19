# Architecture rules (always apply)

Full text: [constitution/02-architecture-principles.md](../../constitution/02-architecture-principles.md).

1. Brain (`src/freedive/`), macOS app (`app/`), Rust clients (`clients/`) and protocol (`protocol/`) stay separate;
   they meet only over the WebSocket protocol at `/v1/session`. (2.1)
2. Protocol first: schema, then brain, then `FreediveCore/Protocol.swift`, then `clients/protocol/src/`, then
   `make test-protocol`. (2.2, 7.1)
3. `FreediveCore` has no AppKit/SwiftUI; `FreediveClient` depends only on `FreediveCore`. (2.3)
4. Brain layering: lower layers never import higher ones; `safety` never imports `server`. (2.4)
5. Providers and deciders use httpx directly; no vendor SDKs. (2.5)
6. All input injection goes through `act/executor.py` or `server/dispatch.py` and the safety gate. (2.6)
7. Python is the reference; Rust ports match the parity fixtures and are never laxer. (2.7)
8. Exact pins only; a new dependency needs a reason and an ADR in `docs/decisions/`. (2.8)
9. State stays local: no database server, cloud backend or account. (2.11)
10. Never remove a feature, control, setting, flag or field without explicit authorization. (1.2)
