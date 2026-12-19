# Freedive design system: "Depth"

Freedive's identity is a calm dive: sunlit shallows at the top, clear water in the middle, the deep below.
The product moves a pointer through other people's apps, so the look must read as **calm, precise and
trustworthy**. It is not playful or loud.

All values live in code, in one place each. Change them only there, and update this page in the same change.

| Layer | File | Used by |
|---|---|---|
| App and overlay tokens (`Theme`) | [app/Sources/FreediveClient/UI/Theme.swift](../../app/Sources/FreediveClient/UI/Theme.swift) | popover, settings, history, overlay, companion |
| Onboarding tokens (`OB`), AA-checked hex pairs | [app/Sources/FreediveApp/OnboardingStyle.swift](../../app/Sources/FreediveApp/OnboardingStyle.swift) | onboarding windows |
| Shared app components | [app/Sources/FreediveApp/Components.swift](../../app/Sources/FreediveApp/Components.swift) | `PrimaryButton`, `SecondaryButton`, `LinkButton`, `LagoonSwitch`, `ModeSegments`, `Keycap`, `SectionHeader`, `FormHeader`, `StepGlyph`, `DropMark` |
| Onboarding components | `OnboardingStyle.swift` | `OBPrimaryButton`, `OBSecondaryButton`, `OBTextButton`, `OBChoiceCard`, `OBSegments`, `OBSwitch`, `OBStatusTag`, `OBKeycap` |
| Website tokens (CSS custom properties) | [docs/style.css](../style.css) | GitHub Pages site |
| Brand images | [scripts/brand/make_brand.swift](../../scripts/brand/make_brand.swift), [app/scripts/make_icon.swift](../../app/scripts/make_icon.swift), [docs/favicon.svg](../favicon.svg) | logo, social card, app icon, favicon |

## Colour

Every colour has a light and a dark value. Names follow the dive vocabulary.

| Token | Light | Dark | Role |
|---|---|---|---|
| `lagoon` | `#0E8A97` | `#3CCFD0` | Brand accent: glyphs, rings, focus, the companion |
| `lagoonHi` | `#2BB3BD` | `#6FE0DD` | Highlight stop of the companion gradient |
| `lagoonDeep` | `#0A6B78` | `#0B7A88` | Fills that carry white text (primary buttons); AA with white in both modes |
| `lagoonSoft` | lagoon at 12% | lagoon at 16% | Tinted backgrounds of active glyphs |
| `shallows` | `#2F7FD8` | `#6CA8F2` | Informational blue |
| `buoy` / `buoyDeep` | `#E89B0C` / `#C97F00` | `#FFBE3D` / `#E5A21F` | Waiting for you, paused |
| `coral` | `#E0464E` | `#FF6B70` | Errors, destructive actions |
| `surfaced` | `#14A06A` | `#3DD68C` | Done, granted, healthy |
| `ink` / `ink2` / `ink3` | `#0B1B2B` / `#4A5D6E` / `#7F909D` | `#E8F1F5` / `#A3B6C2` / `#6B7F8C` | Text, from primary to tertiary |
| `surface` / `surfaceSunken` | `#FFFFFF` / `#EDF3F6` | `#0F1B25` / `#09131B` | Cards and windows / tracks and wells |
| `hairline` / `hairlineStrong` | ink at 10% / 17% | white at 9% / 16% | Borders |
| `abyss` | `#06121C` | | The deepest neutral. Shadows are tinted with it, never pure black |

Onboarding (`OB`) uses its own hex pairs so a test can check the exact values drawn. They are:
ink `#0B1B2B`/`#E8F1F5`, ink2 `#46596A`/`#A9BCC8`, surface `#FFFFFF`/`#0C1821`, card `#F2F7F9`/`#15242F`,
selected card `#E3F4F5`/`#0F3338`, action `#0A6B78`/`#0B7A88` (white text; at least 3:1 against the page for WCAG 1.4.11), accent text `#08626E`/`#5FD8D6`,
ok `#0F7A4A`/`#4FD39A`, line `#CFDCE3`/`#2A3C48`. The depth band runs from `#D9F1F4` to `#2E95AA` in light
mode and from `#0E3A4A` to `#04111A` in dark mode.

**Contrast is a test, not a guideline.** `app/Tests/FreediveAppTests/OnboardingAccessibilityTests.swift`
checks every onboarding text pair, and the hero text on *every* stop of the depth band, at WCAG AA (4.5:1) or
better in both modes. The lowest current pair is 4.97:1.

## Typography

SF Pro Rounded for headings, labels and the companion's words. SF Pro for reading text. SF Mono for keys and
data. Sizes are in `Theme.Typography`: display 28, title 15, headline 13, body 13, bubble 13.5, label 12,
callout 12, caption 11 (section headers set it in uppercase with 0.6 pt tracking), and mono 11. The
onboarding uses Dynamic Type styles (`.title3`, `.body`, `.callout`) so large text scales.

## Shape, space and elevation

- **Radius** (`Theme.Radius`): bubble 18, popover 18, window 16, card 12, field 10, button 9, segment 8,
  keycap 7. Buttons, mode tracks, chips and tags are **capsules**, and onboarding cards use continuous corners of 16.
- **Spacing** (`Theme.Space`): a 4-point scale (4, 6, 8, 12, 16, 20, 24, 32). The popover padding is 14.
- **Elevation** (`Theme.Elevation`) has two layers, both tinted with Abyss: an ambient shadow (18%, radius 14,
  y 8) and a contact shadow (10%, radius 1, y 1). `floatingSurface()` applies both, and turns solid under
  Reduce Transparency, Increase Contrast or `FREEDIVE_SOLID=1`.

## Components and states

| Component | Rest | Pressed | Disabled | Selected/on |
|---|---|---|---|---|
| Primary button | lagoonDeep capsule, white rounded semibold text, a soft lagoon glow, inner white rim | scale 0.97, 90% | 45% opacity (onboarding) | n/a |
| Secondary button | surface capsule, hairlineStrong border | scale 0.97, 75% | 45% | n/a |
| Mode switcher | a sunken capsule track | n/a | Drive greyed out with a tooltip when not allowed | a raised surface pebble, a semibold label and a lagoon underline (never colour alone) |
| Switch (`LagoonSwitch`, `OBSwitch`) | ink at 12% track | n/a | n/a | lagoon track. `OBSwitch` also says "On"/"Off" in text |
| Choice card | card fill, line border | n/a | 60% | selected-card fill, a 2.5 pt action border and a "Selected" tag |
| Status tag | an outlined capsule with an empty circle and "Off" | n/a | n/a | an ok-coloured check and "On"/custom text |

**Accessibility rules that every component keeps.** Every control has a VoiceOver label and hint (`obControl`,
`obLabel`, checked by the onboarding accessibility test). State is never shown by colour alone. Motion respects
Reduce Motion (`Theme.Motion.reduce`), and surfaces respect Reduce Transparency and Increase Contrast.

## The companion

The on-screen companion (the "Drop", `DropShape` in `BuddyViews.swift`) keeps its pointer geometry. The tip is at
(3, 3) in a 28-point box and the body is a circle of radius 9 centred at (16, 16), because flight and hit
targeting depend on it. Freedive draws it as a **lagoon pearl**: the Lagoon gradient, a radial sunlit spot and a
small glint. It turns Buoy when waiting or paused, Coral on error, and shows a Surfaced ring burst when done.

## Illustration

Onboarding bands use the depth gradient plus `DepthLight` (`OnboardingArt.swift`): five soft light shafts and a
few outlined bubbles. They are decorative only, hidden from VoiceOver, and drawn with shapes so they render to PNG.
The app icon, logo and social card share the same palette, the light shafts and the pearl mark.

## Website

`docs/style.css` mirrors the tokens as CSS custom properties (`--accent`, `--ink`, `--depth` …) with light and
dark sets. It uses system fonts only (`ui-rounded` for headings), capsule call-to-action buttons, a depth-gradient
hero, a sticky translucent header, visible `:focus-visible` rings and `prefers-reduced-motion` support. There are
no web fonts and no scripts.

## Checking a change

```bash
swift build --package-path app
app/.build/debug/FreediveApp --render-onboarding /tmp/fd-ui     # every onboarding state, light and dark
app/scripts/test.sh --filter OnboardingAccessibility            # contrast and VoiceOver checks
swift scripts/brand/make_brand.swift                            # regenerate logo/social card after colour changes
swift app/scripts/make_icon.swift app/Resources/AppIcon.icns    # regenerate the app icon
```
