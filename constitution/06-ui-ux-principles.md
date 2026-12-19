# 06 UI/UX Principles

The full design system is [docs/design/design-system.md](../docs/design/design-system.md). The UI moves a pointer
through other people's apps, so it must read as calm, precise and trustworthy.

## The "Depth" identity

| Token (`Theme.Palette`) | Light / dark | Meaning |
|---|---|---|
| `lagoon` | `#0E8A97` / `#3CCFD0` | brand accent: glyphs, rings, focus, the companion |
| `lagoonDeep` | `#0A6B78` / `#0B7682` | fills that carry white text (primary buttons) |
| `buoy` | `#E89B0C` / `#FFBE3D` | waiting for you, paused |
| `coral` | `#E0464E` / `#FF6B70` | errors, destructive actions |
| `surfaced` | `#14A06A` / `#3DD68C` | done, granted, healthy |
| `abyss` | `#06121C` | deepest neutral; shadows are tinted with it, never pure black |

SF Pro Rounded for headings, labels and the companion's words; SF Pro for reading text; SF Mono for keys and data.
Buttons, mode tracks, chips and tags are capsules.

## Rules

6.1 Colours, fonts, radii, spacing, elevation, motion and durations MUST come from `Theme`
    (`app/Sources/FreediveClient/UI/Theme.swift`, aliased `P`/`T` in `FreediveApp/Components.swift`) or, in onboarding,
    from `OB` (`app/Sources/FreediveApp/OnboardingStyle.swift`). No literal colours or font sizes in views. The only
    exception is decorative onboarding art in `OnboardingArt.swift`, which is hidden from VoiceOver.

6.2 A token value MUST change in code and in `docs/design/design-system.md` in the same commit. Brand images are then
    regenerated (`swift scripts/brand/make_brand.swift`, `swift app/scripts/make_icon.swift app/Resources/AppIcon.icns`).

6.3 Text MUST meet WCAG AA (4.5:1) in light and dark mode; large or non-text indicators (buttons on surface, the ok
    tag) at least 3:1. New onboarding text pairs MUST be added to `OB.textPairs` so the test checks them.

6.4 Every interactive control MUST have a VoiceOver label and hint. Onboarding uses `obControl(_:hint:value:)` for
    controls and `obLabel(_:)` for headings and status; other windows use `accessibilityLabel`/`accessibilityHint`.
    Decorative images are `accessibilityHidden(true)`.

6.5 State MUST NOT be shown by colour alone: pair it with a word, a check, a border width or a shape (the
    "Selected" tag on `OBChoiceCard`, "On"/"Off" on `OBSwitch`, the underline on the selected mode).

6.6 Motion MUST respect Reduce Motion (`Theme.Motion.reduce`; springs become ease-out). Surfaces MUST respect Reduce
    Transparency and Increase Contrast (`floatingSurface()` turns solid; `FREEDIVE_SOLID=1` forces it).

6.7 A redesign MUST preserve every control, setting, label meaning and flow step listed in
    `docs/features/macos-app-features.md`. The disclosure ("What is sent, and to whom") and the permissions step MUST
    NOT offer Skip, and the disclosure text shown MUST be the disclosure text word for word.

6.8 Safety-related UI MUST stay unambiguous: confirmation prompts name the action and the target, show the 60 s
    countdown, and default to no; the menu bar shows what is sent and to whom while a session runs; Drive stays
    disabled until "Allow Drive mode" is on and says "Press Esc twice to stop".

6.9 Use shared components (`PrimaryButton`, `SecondaryButton`, `LinkButton`, `LagoonSwitch`, `ModeSegments`, `Keycap`,
    `SectionHeader`, `OBPrimaryButton`, `OBChoiceCard`, `OBSegments`, `OBSwitch`, `OBStatusTag`, ...) before creating a
    new one. A new component SHOULD be added next to them and use only tokens.

6.10 The companion ("Drop", `BuddyViews.swift`) MUST keep its pointer geometry (tip at (3, 3) in a 28-point box):
     flight and hit targeting depend on it. `BuddyState` is the one mapping from protocol labels to visual states.

6.11 Views MUST use `@ViewState`, not `@State` ([03](03-coding-standards.md), rule 3.8).

6.12 The website (`docs/*.html`, `docs/style.css`) MUST mirror the tokens as CSS custom properties, use system fonts
     only, ship no scripts, web fonts or trackers, keep visible `:focus-visible` rings and honour
     `prefers-reduced-motion`. Platform and release facts on the site MUST stay true (`tests/test_site_facts.py`).

6.13 Copy SHOULD be short, plain and concrete; say what will happen to the user's machine before it happens.

## How this is checked

`app/scripts/test.sh --filter OnboardingAccessibility` (`OnboardingAccessibilityTests.swift`: AA contrast in both modes,
hero text on every depth stop, VoiceOver labels and hints, no Skip on disclosure/permissions, disclosure word for word);
`app/Tests/FreediveAppTests/PopoverLayoutTests.swift`; `make ci-swift-lint`; rendering with `--render-onboarding` and
`--shot` and looking at the PNGs; `tests/test_site_facts.py`; the `frontend-engineer` subagent and `ui-development` skill.
