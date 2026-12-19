# Freedive documentation

Engineering documentation, grounded in the code (each claim names its source file). The same `docs/` folder is
also the GitHub Pages website (`index.html`, `style.css`, `install.sh`, the comparison pages): the Markdown
here is for people and agents working on Freedive.

**New here?** Read [../CLAUDE.md](../CLAUDE.md) or [../AGENTS.md](../AGENTS.md), then
[architecture/system-overview.md](architecture/system-overview.md), then the [constitution](../constitution/README.md).

| Area | Document | What it answers |
|---|---|---|
| Status | [PROJECT_STATUS.md](PROJECT_STATUS.md) | Where the project stands, what is verified, what is not |
| Architecture | [system-overview.md](architecture/system-overview.md) | Components, process model, request lifecycle, repository map |
| | [backend-architecture.md](architecture/backend-architecture.md) | The Python brain: modules, CLI, config, planner/decider, gate, MCP, updates |
| | [frontend-architecture.md](architecture/frontend-architecture.md) | The macOS app: targets, state, brain supervision, capture, overlay, tokens |
| | [clients-architecture.md](architecture/clients-architecture.md) | The Rust Windows/Linux clients and parity ports |
| | [data-flow.md](architecture/data-flow.md) | Request → plan → gate → act → frames; modes; stop paths; what leaves the machine |
| | [database-design.md](architecture/database-design.md) | Data storage: every file, Keychain item and setting that persists |
| | [integrations.md](architecture/integrations.md) | Model providers, speech, Live, pointer lane, GitHub updates, MCP |
| API | [api/protocol.md](api/protocol.md) | The WebSocket protocol, owner handshake, MCP tools, CLI as API |
| Features | [features/feature-inventory.md](features/feature-inventory.md) | All 261 features with entry points and tests |
| | [features/macos-app-features.md](features/macos-app-features.md) | Every Mac screen, control, setting and key |
| | [features/cli-reference.md](features/cli-reference.md) | Every `freedive` subcommand and flag |
| | [features/feature-parity-report.md](features/feature-parity-report.md) | Freefall v0.3.0 vs Freedive, module by module, with verification |
| Security | [security/security-overview.md](security/security-overview.md) | Trust boundaries, controls, sensitive modules |
| | [security/authentication-and-authorization.md](security/authentication-and-authorization.md) | Owner token, MCP token, modes as permissions, gate verdicts |
| | [security/secrets-management.md](security/secrets-management.md) | Every secret and where it lives |
| | [security/threat-model.md](security/threat-model.md) | Threats, mitigations, residual risk |
| | [security/sensitive-operations.md](security/sensitive-operations.md) | Code that needs extra care, and its guarding tests |
| Design | [design/design-system.md](design/design-system.md) | The "Depth" identity: tokens, components, contrast rules |
| Development | [development/testing.md](development/testing.md) | Every suite, fixture and CI check, and how to run it |
| | [development/macos-app.md](development/macos-app.md) | Building, signing, testing and screenshotting the Mac app |
| Deployment | [deployment/build-and-release.md](deployment/build-and-release.md) | Make targets, CI jobs, the release pipeline, maintainer setup |
| | [deployment/environment.md](deployment/environment.md) | Every environment variable, by component |
| Decisions | [decisions/](decisions/README.md) | ADRs |
| History | [release-notes/](release-notes/) | Upstream release notes (provenance) |

Specs: [../specs/](../specs/README.md). Work tracking: [../tasks/](../tasks/README.md). Keep these documents
current with the code; constitution article 08 says how.
