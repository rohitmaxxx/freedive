---
name: ui-development
description: Procedure for building or changing Freedive's macOS SwiftUI screens (onboarding, popover, settings, history, overlay, companion) and the website in the "Depth" design identity - Theme/OB tokens only, capsule buttons, WCAG AA contrast, VoiceOver labels, Reduce Motion/Transparency, rendering PNGs with --render-onboarding to look at the result. Use for any visual or interaction change in app/Sources or docs/*.html and docs/style.css.
---

# UI development

Rules: `constitution/06-ui-ux-principles.md`, `docs/design/design-system.md`, `.claude/rules/frontend.md`.

## Procedure

1. **Inventory first.** Find the screen in `docs/features/macos-app-features.md`; list every control, setting and
   state it has. Nothing on that list may disappear.
2. **Read** the view, `AppState.swift` bindings, `Components.swift` (`PrimaryButton`, `SecondaryButton`, `LinkButton`,
   `LagoonSwitch`, `ModeSegments`, `Keycap`, `SectionHeader`, `FormHeader`, `StepGlyph`, `DropMark`) and, for onboarding,
   `OnboardingStyle.swift` (`OBPrimaryButton`, `OBSecondaryButton`, `OBTextButton`, `OBChoiceCard`, `OBSegments`,
   `OBSwitch`, `OBStatusTag`, `OBKeycap`).
3. **Pick tokens.** Colours from `Theme.Palette` (`lagoon`, `lagoonDeep` for fills with white text, `buoy` waiting,
   `coral` error, `surfaced` done, `ink`/`ink2`/`ink3`, `surface`, `hairline`) or `OB`; fonts from `Theme.Typography`;
   radii from `Theme.Radius`; spacing from `Theme.Space`; motion from `Theme.Motion`. No literals in views.
4. **Implement** with `@ViewState` (never `@State`). Buttons, chips and tags are capsules. Headings SF Pro Rounded.
5. **Accessibility as you go:**
   - every control: `.obControl(label, hint:, value:)` in onboarding, else `accessibilityLabel` + `accessibilityHint`;
   - headings/status: `.obLabel(...)`; decorative art `accessibilityHidden(true)`;
   - state never by colour alone (text, check, border width);
   - motion via `Theme.Motion` (Reduce Motion), surfaces via `floatingSurface()` (Reduce Transparency, Increase Contrast).
6. **Contrast.** New onboarding text pairs go into `OB.textPairs`. Check light and dark: text 4.5:1, controls 3:1.
7. **Build and look:**
   ```bash
   swift build --package-path app
   app/.build/debug/FreediveApp --render-onboarding /tmp/fd-ui     # every onboarding state, light and dark
   app/.build/debug/FreediveApp --shot <NAME>                       # other windows (see docs/development/macos-app.md)
   app/scripts/ui-shots.sh overlay                                  # overlay shots
   ```
   Open the PNGs and check alignment, truncation, dark mode and focus rings. Say which files you looked at.
8. **Test:**
   ```bash
   app/scripts/test.sh --filter OnboardingAccessibility   # contrast, VoiceOver labels/hints, no Skip, disclosure text
   app/scripts/test.sh --filter PopoverLayout             # if the popover changed
   app/scripts/test.sh                                    # full Swift suite
   make ci-swift-lint                                     # no bare @State
   ```
9. **Website** (`docs/*.html`, `docs/style.css`): use the CSS custom properties, system fonts, no scripts or web fonts,
   visible `:focus-visible`, `prefers-reduced-motion`. Run `.venv/bin/python -m pytest tests/test_site_facts.py -q`.
10. **Document.** Token or component change: `docs/design/design-system.md` (and regenerate brand images with
    `swift scripts/brand/make_brand.swift` if colours changed). UI change: `docs/features/macos-app-features.md`.

## Checklist

- [ ] Every control from the inventory still present and working
- [ ] Only `Theme` / `OB` tokens; shared components reused
- [ ] AA contrast in light and dark; pairs added to `OB.textPairs`
- [ ] Labels and hints on every control; nothing by colour alone
- [ ] Reduce Motion / Transparency / Increase Contrast honoured
- [ ] Safety cues unchanged (confirmation, countdown, Drive consent, "Press Esc twice to stop"), disclosure and permissions without Skip
- [ ] Rendered and looked at; tests run

## Definition of done

The PNGs were rendered and inspected; `OnboardingAccessibility` and the full Swift suite pass (counts quoted) or
pre-existing failures are named; `make ci-swift-lint` passes; design-system and feature docs updated.
