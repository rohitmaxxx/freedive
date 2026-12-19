import AppKit
import SwiftUI

/// Freedive design tokens: the "Depth" identity. Every colour, font,
/// radius, shadow, spring and timing used by the overlay and the app comes
/// from here. The vocabulary is a dive: Lagoon is the brand accent, Buoy
/// marks "waiting for you", Coral an error, Surfaced a finished task, Abyss
/// the deepest neutral. docs/design/design-system.md has the rationale and
/// the contrast table; change a value there and here together.
public enum Theme {
    /// Light/dark colour from two hex values (alpha optional).
    static func dynamic(_ light: UInt32, _ dark: UInt32, la: CGFloat = 1, da: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { app in
            let isDark = app.bestMatch(from: [.darkAqua, .vibrantDark, .accessibilityHighContrastDarkAqua]) != nil
            return isDark ? NSColor(hex: dark, alpha: da) : NSColor(hex: light, alpha: la)
        })
    }

    public enum Palette {
        /// Brand accent: clear tropical water. Glyphs, rings, the companion.
        public static let lagoon = dynamic(0x0E8A97, 0x3CCFD0)
        public static let lagoonHi = dynamic(0x2BB3BD, 0x6FE0DD)
        /// Fills that carry white text (AA in both modes).
        public static let lagoonDeep = dynamic(0x0A6B78, 0x0B7A88)
        public static let lagoonSoft = dynamic(0x0E8A97, 0x3CCFD0, la: 0.12, da: 0.16)
        /// Informational blue.
        public static let shallows = dynamic(0x2F7FD8, 0x6CA8F2)
        /// Waiting for you, paused.
        public static let buoy = dynamic(0xE89B0C, 0xFFBE3D)
        public static let buoyDeep = dynamic(0xC97F00, 0xE5A21F)
        /// Errors and destructive actions.
        public static let coral = dynamic(0xE0464E, 0xFF6B70)
        /// Done, granted, healthy.
        public static let surfaced = dynamic(0x14A06A, 0x3DD68C)
        public static let ink = dynamic(0x0B1B2B, 0xE8F1F5)
        public static let ink2 = dynamic(0x4A5D6E, 0xA3B6C2)
        public static let ink3 = dynamic(0x7F909D, 0x6B7F8C)
        public static let hairline = dynamic(0x0B1B2B, 0xFFFFFF, la: 0.10, da: 0.09)
        public static let hairlineStrong = dynamic(0x0B1B2B, 0xFFFFFF, la: 0.17, da: 0.16)
        public static let surface = dynamic(0xFFFFFF, 0x0F1B25)
        public static let surfaceSunken = dynamic(0xEDF3F6, 0x09131B)
        public static let materialTint = dynamic(0xF7FBFC, 0x0E1A24, la: 0.74, da: 0.80)
        /// The deepest neutral: shadows are tinted with it, never pure black.
        public static let abyss = Color(nsColor: NSColor(hex: 0x06121C))
    }

    public enum Gradient {
        public static func colors(for s: BuddyState) -> [Color] {
            switch s {
            case .waiting, .paused: return [Palette.buoy.opacity(0.85), Palette.buoy, Palette.buoyDeep]
            case .error: return [Palette.coral.opacity(0.85), Palette.coral, Palette.coral]
            default: return [Palette.lagoonHi, Palette.lagoon, Palette.lagoonDeep]
            }
        }
        public static func body(for s: BuddyState) -> LinearGradient {
            LinearGradient(colors: colors(for: s), startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        /// Depth: sunlit surface water down to the deep, for onboarding art.
        public static let depth = LinearGradient(
            colors: [Color(nsColor: NSColor(hex: 0xBFE6EC)), Color(nsColor: NSColor(hex: 0x7CC8D4)), Color(nsColor: NSColor(hex: 0x2E8FA6)), Color(nsColor: NSColor(hex: 0x0C4A63))],
            startPoint: .top, endPoint: .bottom)
    }

    /// SF Pro Rounded for headings and the companion's words, SF Pro for
    /// reading text, SF Mono for keys and data.
    public enum Typography {
        public static let display = Font.system(size: 28, weight: .semibold, design: .rounded)
        public static let title = Font.system(size: 15, weight: .semibold, design: .rounded)
        public static let headline = Font.system(size: 13, weight: .semibold, design: .rounded)
        public static let body = Font.system(size: 13)
        public static let bubble = Font.system(size: 13.5, weight: .medium, design: .rounded)
        public static let label = Font.system(size: 12, weight: .semibold, design: .rounded)
        public static let callout = Font.system(size: 12)
        public static let caption = Font.system(size: 11, weight: .semibold, design: .rounded)
        public static let mono = Font.system(size: 11, design: .monospaced)
        public static let monoStrong = Font.system(size: 11, weight: .semibold, design: .monospaced)
    }

    /// Softer, rounder than a stock macOS control: pebbles, not tiles.
    public enum Radius {
        public static let bubble: CGFloat = 18, popover: CGFloat = 18, window: CGFloat = 16, card: CGFloat = 12
        public static let field: CGFloat = 10, button: CGFloat = 9, segment: CGFloat = 8, keycap: CGFloat = 7
    }

    /// Two-layer elevation tinted with Abyss: a wide soft ambient shadow and
    /// a tight contact shadow.
    public enum Elevation {
        public static let ambient = Palette.abyss.opacity(0.18)
        public static let contact = Palette.abyss.opacity(0.10)
        public static let ambientRadius: CGFloat = 14, ambientY: CGFloat = 8
    }

    public enum Space {
        public static let s4: CGFloat = 4, s6: CGFloat = 6, s8: CGFloat = 8, s12: CGFloat = 12
        public static let s16: CGFloat = 16, s20: CGFloat = 20, s24: CGFloat = 24, s32: CGFloat = 32
        public static let popoverPadding: CGFloat = 14
    }

    public enum Motion {
        public static var reduce: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        static func spring(_ r: Double, _ d: Double) -> Animation {
            reduce ? .easeOut(duration: 0.2) : .spring(response: r, dampingFraction: d)
        }
        public static var snappy: Animation { spring(0.28, 0.82) }
        public static var buddy: Animation { spring(0.42, 0.72) }
        public static var soft: Animation { spring(0.55, 0.90) }
        public static var pop: Animation { spring(0.32, 0.60) }
    }

    public enum Duration {
        public static let micro = 0.12, fast = 0.18, base = 0.24, slow = 0.40
    }

    public enum Buddy {
        public static let size: CGFloat = 28
        public static let tip = CGPoint(x: 3, y: 3)
        public static let tipToCenter = CGSize(width: 13, height: 13)
        public static let restOffset = CGSize(width: 24, height: 20)
        public static let breathPeriod: Double = 3.6
        public static func flightDuration(_ d: CGFloat) -> Double { min(max(Double(d) / 900, 0.55), 1.2) / speed.factor }

        /// How fast the companion glides to a target (Settings > Drawings).
        public enum Speed: String, CaseIterable, Sendable {
            case slow, normal, fast
            public var factor: Double { self == .slow ? 0.65 : self == .fast ? 1.6 : 1 }
        }
        nonisolated(unsafe) public static var speed: Speed = .normal
        public static func arcLift(_ d: CGFloat) -> CGFloat { min(d * 0.22, 110) }
        public static let trailSamples = 12
        public static let trailStep: Double = 0.022
        public static let maxTilt: Double = 40
        public static let pillGap: CGFloat = 22
    }

    public enum Accessibility {
        public static var increaseContrast: Bool { NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }
        public static var reduceTransparency: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
    }
}

/// What the Drop shows. One mapping from protocol labels, in one place.
public enum BuddyState: String, CaseIterable, Sendable {
    case idle, listening, thinking, working, waiting, paused, error, done

    public init(label: String) {
        switch label {
        case "Listening": self = .listening
        case "Thinking": self = .thinking
        case "Working": self = .working
        case "Paused": self = .paused
        case "Waiting for you": self = .waiting
        default: self = .idle
        }
    }

    public var word: String {
        switch self {
        case .idle: return ""
        case .listening: return "Listening"
        case .thinking: return "Thinking"
        case .working: return "Working"
        case .waiting: return "Waiting for you"
        case .paused: return "Paused"
        case .error: return "Error"
        case .done: return "Done"
        }
    }

    public var dot: Color {
        switch self {
        case .waiting, .paused: return Theme.Palette.buoy
        case .error: return Theme.Palette.coral
        case .done: return Theme.Palette.surfaced
        default: return Theme.Palette.lagoon
        }
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// Material that honours Reduce Transparency and Increase Contrast.
public struct FloatingSurface<S: Shape>: ViewModifier {
    let shape: S
    let material: Material
    public func body(content: Content) -> some View {
        let solid = Theme.Accessibility.reduceTransparency || Theme.Accessibility.increaseContrast
            || ProcessInfo.processInfo.environment["FREEDIVE_SOLID"] == "1"
        content
            .background {
                if solid {
                    shape.fill(Theme.Palette.surface)
                } else {
                    shape.fill(material).overlay(shape.fill(Theme.Palette.materialTint))
                }
            }
            .overlay(shape.stroke(Theme.Accessibility.increaseContrast ? Theme.Palette.ink.opacity(0.35) : Theme.Palette.hairline,
                                  lineWidth: Theme.Accessibility.increaseContrast ? 1 : 0.5))
            .shadow(color: Theme.Elevation.ambient, radius: Theme.Elevation.ambientRadius, y: Theme.Elevation.ambientY)
            .shadow(color: Theme.Elevation.contact, radius: 1, y: 1)
    }
}

extension View {
    public func floatingSurface<S: Shape>(_ shape: S, material: Material = .ultraThinMaterial) -> some View {
        modifier(FloatingSurface(shape: shape, material: material))
    }
}
