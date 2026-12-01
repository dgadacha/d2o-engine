import AppKit
import SwiftUI

/// Design tokens of D2O Studio (docs/STUDIO_MAC_FIRST_UI_UX.md, section 4).
///
/// Native controls keep the system colors and the user's accent color. These
/// tokens are for the surfaces Studio draws itself.
public enum DS {
    /// A color with a light and a dark value, in sRGB.
    public struct ColorToken: Sendable, Equatable {
        public let light: UInt32
        public let dark: UInt32

        public init(light: UInt32, dark: UInt32) {
            self.light = light
            self.dark = dark
        }

        public var nsColor: NSColor {
            let light = light, dark = dark
            return NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return NSColor(srgbHex: isDark ? dark : light)
            }
        }

        public var color: SwiftUI.Color { SwiftUI.Color(nsColor: nsColor) }
    }

    public enum Color {
        public static let window = ColorToken(light: 0xF5F5F7, dark: 0x1C1C1E)
        public static let panel = ColorToken(light: 0xFFFFFF, dark: 0x2C2C2E)
        public static let control = ColorToken(light: 0xE8E8ED, dark: 0x3A3A3C)
        public static let separator = ColorToken(light: 0xD1D1D6, dark: 0x48484A)
        public static let textPrimary = ColorToken(light: 0x1D1D1F, dark: 0xF5F5F7)
        public static let textSecondary = ColorToken(light: 0x636366, dark: 0xA1A1A6)
        /// Hydro glacier blue. In dark mode it carries dark text, not white:
        /// white on #38BDF8 only reaches a contrast of 2.1.
        public static let brandAccent = ColorToken(light: 0x0369A1, dark: 0x38BDF8)
        public static let onBrandAccent = ColorToken(light: 0xFFFFFF, dark: 0x1C1C1E)
        /// A quiet fill in the brand color, behind content: a drop target.
        public static let brandAccentSubtle = ColorToken(light: 0xE0F2FE, dark: 0x123447)
    }

    /// 4 / 8 / 12 / 16 / 24 pt grid.
    public enum Space {
        public static let xs: CGFloat = 4
        public static let s: CGFloat = 8
        public static let m: CGFloat = 12
        public static let l: CGFloat = 16
        public static let xl: CGFloat = 24
    }

    public enum Radius {
        public static let control: CGFloat = 6
        public static let popover: CGFloat = 10
    }

    public enum Size {
        public static let row: CGFloat = 24
        public static let icon: CGFloat = 16
    }

    public enum Font {
        public static let body = SwiftUI.Font.system(size: 13)
        public static let secondary = SwiftUI.Font.system(size: 11)
        public static let panelTitle = SwiftUI.Font.system(size: 12, weight: .semibold)
        public static let sectionTitle = SwiftUI.Font.system(size: 13, weight: .semibold)
        public static let welcomeTitle = SwiftUI.Font.system(size: 26, weight: .semibold)
        public static let mono = SwiftUI.Font.system(size: 12, design: .monospaced)
    }

    public enum Motion {
        /// Duration of panel and popover transitions; zero under Reduce Motion.
        @MainActor public static var standard: TimeInterval {
            NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.16
        }
    }

    /// Scene values are written with a decimal point whatever the region of
    /// the Mac, like the scene files and the scripts that use them.
    public static let numberLocale = Locale(identifier: "en_US_POSIX")

    /// A scene number as text: at most three decimals, no thousands
    /// separator, never "-0".
    public static func formatNumber(_ value: Double) -> String {
        let rounded = (value * 1000).rounded() / 1000
        return (rounded == 0 ? 0 : rounded).formatted(
            .number.precision(.fractionLength(0...3)).grouping(.never).locale(numberLocale))
    }

    /// Reads a number typed by the user. A decimal comma is accepted, since
    /// many keyboards type one; anything else that is not a finite number is nil.
    public static func parseNumber(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }

    /// WCAG 2 contrast ratio between two sRGB colors, from 1 to 21.
    public static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            func channel(_ value: UInt32) -> Double {
                let c = Double(value) / 255
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(hex >> 16 & 0xFF) + 0.7152 * channel(hex >> 8 & 0xFF)
                + 0.0722 * channel(hex & 0xFF)
        }
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
}

extension NSColor {
    public convenience init(srgbHex hex: UInt32) {
        self.init(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
