---
paths:
  - "app/**/*.swift"
  - "docs/*.html"
  - "docs/**/*.html"
  - "docs/style.css"
---

# Frontend rules (macOS app and website)

Full text: [constitution/06-ui-ux-principles.md](../../constitution/06-ui-ux-principles.md),
[docs/design/design-system.md](../../docs/design/design-system.md). Procedure: the `ui-development` skill.

1. Colours, fonts, radii, spacing, elevation and motion come only from `Theme`
   (`app/Sources/FreediveClient/UI/Theme.swift`) or `OB` (`app/Sources/FreediveApp/OnboardingStyle.swift`). No literal
   colours or font sizes in views. (6.1)
2. Depth roles: `lagoon` accent, `lagoonDeep` for fills that carry white text, `buoy` waiting/paused, `coral`
   error/destructive, `surfaced` done, `abyss` for shadows. Capsule buttons, SF Pro Rounded headings. (6.1)
3. Text meets WCAG AA (4.5:1), controls 3:1, in light and dark. New onboarding text pairs go in `OB.textPairs`. (6.3)
4. Every control has a VoiceOver label and hint: `obControl(_:hint:value:)` / `obLabel(_:)` in onboarding,
   `accessibilityLabel` / `accessibilityHint` elsewhere. Decorative art is hidden. (6.4)
5. Never show state by colour alone; add a word, check or border. (6.5)
6. Honour Reduce Motion (`Theme.Motion`), Reduce Transparency and Increase Contrast (`floatingSurface()`). (6.6)
7. Keep every control, setting and step in `docs/features/macos-app-features.md`. No Skip on the disclosure or
   permissions steps; disclosure text shown word for word. (6.7)
8. Safety cues stay unambiguous: confirmations name action and target, 60 s countdown, default no; Drive disabled until
   allowed; "Press Esc twice to stop". (6.8)
9. Reuse `Components.swift` and `OB*` components before adding new ones. (6.9)
10. Use `@ViewState`, never `@State` (`make ci-swift-lint`). (3.8)
11. Keep the companion's pointer geometry (tip at (3, 3) in a 28-point box). (6.10)
12. Website: CSS custom properties, system fonts, no scripts/web fonts/trackers, visible `:focus-visible`,
    `prefers-reduced-motion`; facts checked by `tests/test_site_facts.py`. (6.12)
13. Look at it: `app/.build/debug/FreediveApp --render-onboarding /tmp/out`, then
    `app/scripts/test.sh --filter OnboardingAccessibility`. (5.11)
14. Token or component change updates `docs/design/design-system.md` in the same change. (6.2)
