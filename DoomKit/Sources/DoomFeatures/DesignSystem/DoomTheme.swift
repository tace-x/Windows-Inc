import SwiftUI
import DoomCore

public enum DoomTheme {
    public struct HexColor: Sendable, Equatable {
        public let r: Double
        public let g: Double
        public let b: Double
        public let hex: String

        public init(r: Int, g: Int, b: Int, hex: String) {
            self.r = Double(r) / 255.0
            self.g = Double(g) / 255.0
            self.b = Double(b) / 255.0
            self.hex = hex
        }

        public var color: Color {
            Color(red: r, green: g, blue: b)
        }

        public var relativeLuminance: Double {
            func channelLuminance(_ c: Double) -> Double {
                if c <= 0.04045 {
                    return c / 12.92
                } else {
                    return pow((c + 0.055) / 1.055, 2.4)
                }
            }
            let rl = channelLuminance(r)
            let gl = channelLuminance(g)
            let bl = channelLuminance(b)
            return 0.2126 * rl + 0.7152 * gl + 0.0722 * bl
        }

        public func contrastRatio(against other: HexColor) -> Double {
            let l1 = self.relativeLuminance
            let l2 = other.relativeLuminance
            let lighter = max(l1, l2)
            let darker = min(l1, l2)
            return (lighter + 0.05) / (darker + 0.05)
        }
    }

    // Active Application Theme
    @MainActor public static var currentTheme: AppTheme = .dark

    // Raw Hex Tokens - Legacy / Default Dark (UI_SPECIFICATION.md §2.1)
    public static let rawBgDeep = HexColor(r: 0x0B, g: 0x0D, b: 0x10, hex: "#0B0D10")
    public static let rawBgHigh = HexColor(r: 0x1B, g: 0x20, b: 0x26, hex: "#1B2026")
    public static let rawSurface = HexColor(r: 0x14, g: 0x17, b: 0x1B, hex: "#14171B")
    public static let rawSurfaceHigh = HexColor(r: 0x1C, g: 0x20, b: 0x26, hex: "#1C2026")
    public static let rawControl = HexColor(r: 0x2A, g: 0x30, b: 0x38, hex: "#2A3038")
    public static let rawMetalHigh = HexColor(r: 0xE6, g: 0xEA, b: 0xEE, hex: "#E6EAEE")
    public static let rawMetalLow = HexColor(r: 0x8A, g: 0x94, b: 0x9E, hex: "#8A949E")
    public static let rawTextPrimary = HexColor(r: 0xE6, g: 0xEA, b: 0xEE, hex: "#E6EAEE")
    public static let rawTextSecondary = HexColor(r: 0x9A, g: 0xA4, b: 0xAE, hex: "#9AA4AE")
    public static let rawTextTertiary = HexColor(r: 0x8A, g: 0x94, b: 0x9E, hex: "#8A949E")
    public static let rawSteel = HexColor(r: 0x5C, g: 0x66, b: 0x70, hex: "#5C6670")
    public static let rawAccent = HexColor(r: 0x2F, g: 0xA3, b: 0x6B, hex: "#2FA36B")
    public static let rawAccentText = HexColor(r: 0x4C, g: 0xC3, b: 0x8A, hex: "#4CC38A")
    public static let rawWarning = HexColor(r: 0xD9, g: 0xA4, b: 0x41, hex: "#D9A441")
    public static let rawError = HexColor(r: 0xE5, g: 0x67, b: 0x5F, hex: "#E5675F")
    public static let rawPrimaryButtonText = HexColor(r: 0x0B, g: 0x0D, b: 0x10, hex: "#0B0D10")

    // Phase 4.1 Dark Theme Tokens (#131314 primary background, subtle emerald accents)
    public static let rawDarkBgDeep = HexColor(r: 0x13, g: 0x13, b: 0x14, hex: "#131314")
    public static let rawDarkBgHigh = HexColor(r: 0x1E, g: 0x1F, b: 0x22, hex: "#1E1F22")
    public static let rawDarkSurface = HexColor(r: 0x1E, g: 0x1F, b: 0x22, hex: "#1E1F22")
    public static let rawDarkSurfaceHigh = HexColor(r: 0x28, g: 0x2A, b: 0x2E, hex: "#282A2E")
    public static let rawDarkControl = HexColor(r: 0x2A, g: 0x30, b: 0x38, hex: "#2A3038")
    public static let rawDarkTextPrimary = HexColor(r: 0xE6, g: 0xEA, b: 0xEE, hex: "#E6EAEE")
    public static let rawDarkTextSecondary = HexColor(r: 0x9A, g: 0xA4, b: 0xAE, hex: "#9AA4AE")
    public static let rawDarkTextTertiary = HexColor(r: 0x8A, g: 0x94, b: 0x9E, hex: "#8A949E")
    public static let rawDarkSteel = HexColor(r: 0x38, g: 0x3D, b: 0x44, hex: "#383D44")
    public static let rawDarkAccent = HexColor(r: 0x2F, g: 0xA3, b: 0x6B, hex: "#2FA36B")
    public static let rawDarkAccentText = HexColor(r: 0x4C, g: 0xC3, b: 0x8A, hex: "#4CC38A")
    public static let rawDarkWarning = HexColor(r: 0xD9, g: 0xA4, b: 0x41, hex: "#D9A441")
    public static let rawDarkError = HexColor(r: 0xE5, g: 0x67, b: 0x5F, hex: "#E5675F")
    public static let rawDarkPrimaryButtonText = HexColor(r: 0x0B, g: 0x0D, b: 0x10, hex: "#0B0D10")

    // Phase 4.1 Light Theme Tokens (#FFFFFF primary background, light neutral surfaces, dark typography)
    public static let rawLightBgDeep = HexColor(r: 0xFF, g: 0xFF, b: 0xFF, hex: "#FFFFFF")
    public static let rawLightBgHigh = HexColor(r: 0xF8, g: 0xF9, b: 0xFA, hex: "#F8F9FA")
    public static let rawLightSurface = HexColor(r: 0xF4, g: 0xF5, b: 0xF7, hex: "#F4F5F7")
    public static let rawLightSurfaceHigh = HexColor(r: 0xEB, g: 0xED, b: 0xF0, hex: "#EBEDF0")
    public static let rawLightControl = HexColor(r: 0xEA, g: 0xEC, b: 0xF0, hex: "#EAECF0")
    public static let rawLightTextPrimary = HexColor(r: 0x11, g: 0x18, b: 0x27, hex: "#111827")
    public static let rawLightTextSecondary = HexColor(r: 0x4B, g: 0x55, b: 0x63, hex: "#4B5563")
    public static let rawLightTextTertiary = HexColor(r: 0x6B, g: 0x72, b: 0x80, hex: "#6B7280")
    public static let rawLightSteel = HexColor(r: 0xD1, g: 0xD5, b: 0xDB, hex: "#D1D5DB")
    public static let rawLightAccent = HexColor(r: 0x05, g: 0x96, b: 0x69, hex: "#059669")
    public static let rawLightAccentText = HexColor(r: 0x04, g: 0x78, b: 0x57, hex: "#047857")
    public static let rawLightWarning = HexColor(r: 0xD9, g: 0x77, b: 0x06, hex: "#D97706")
    public static let rawLightError = HexColor(r: 0xDC, g: 0x26, b: 0x26, hex: "#DC2626")
    public static let rawLightPrimaryButtonText = HexColor(r: 0xFF, g: 0xFF, b: 0xFF, hex: "#FFFFFF")

    // Dynamic SwiftUI Colors (aware of currentTheme)
    @MainActor public static var bgDeep: Color {
        currentTheme == .dark ? rawDarkBgDeep.color : rawLightBgDeep.color
    }

    @MainActor public static var bgHigh: Color {
        currentTheme == .dark ? rawDarkBgHigh.color : rawLightBgHigh.color
    }

    @MainActor public static var surface: Color {
        currentTheme == .dark ? rawDarkSurface.color : rawLightSurface.color
    }

    @MainActor public static var surfaceHigh: Color {
        currentTheme == .dark ? rawDarkSurfaceHigh.color : rawLightSurfaceHigh.color
    }

    @MainActor public static var control: Color {
        currentTheme == .dark ? rawDarkControl.color : rawLightControl.color
    }

    @MainActor public static var textPrimary: Color {
        currentTheme == .dark ? rawDarkTextPrimary.color : rawLightTextPrimary.color
    }

    @MainActor public static var textSecondary: Color {
        currentTheme == .dark ? rawDarkTextSecondary.color : rawLightTextSecondary.color
    }

    @MainActor public static var textTertiary: Color {
        currentTheme == .dark ? rawDarkTextTertiary.color : rawLightTextTertiary.color
    }

    @MainActor public static var steel: Color {
        currentTheme == .dark ? rawDarkSteel.color : rawLightSteel.color
    }

    @MainActor public static var accent: Color {
        currentTheme == .dark ? rawDarkAccent.color : rawLightAccent.color
    }

    @MainActor public static var accentText: Color {
        currentTheme == .dark ? rawDarkAccentText.color : rawLightAccentText.color
    }

    @MainActor public static var warning: Color {
        currentTheme == .dark ? rawDarkWarning.color : rawLightWarning.color
    }

    @MainActor public static var error: Color {
        currentTheme == .dark ? rawDarkError.color : rawLightError.color
    }

    @MainActor public static var primaryButtonText: Color {
        currentTheme == .dark ? rawDarkPrimaryButtonText.color : rawLightPrimaryButtonText.color
    }

    // Phase 4.4 Centralized Theme Colors
    @MainActor public static var primaryBackground: Color {
        currentTheme == .dark ? rawDarkBgDeep.color : rawLightBgDeep.color
    }

    @MainActor public static var secondaryBackground: Color {
        currentTheme == .dark ? rawDarkSurface.color : rawLightSurface.color
    }

    @MainActor public static var toolbarBackground: Color {
        currentTheme == .dark ? rawDarkBgDeep.color : rawLightBgDeep.color
    }

    @MainActor public static var separator: Color {
        currentTheme == .dark ? rawDarkSteel.color.opacity(0.4) : rawLightSteel.color.opacity(0.4)
    }

    @MainActor public static var navIconPrimary: Color {
        currentTheme == .dark ? rawDarkTextPrimary.color : rawLightTextPrimary.color
    }

    @MainActor public static var navIconSecondary: Color {
        currentTheme == .dark ? rawDarkTextSecondary.color : rawLightTextSecondary.color
    }

    @MainActor public static var badgeBackground: Color {
        currentTheme == .dark ? rawDarkControl.color : rawLightControl.color
    }

    // Dynamic Gradients
    @MainActor public static var background: LinearGradient {
        LinearGradient(
            colors: [bgDeep, bgHigh],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    @MainActor public static var panelBackground: LinearGradient {
        LinearGradient(
            colors: [surface, surfaceHigh],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    @MainActor public static var metal: LinearGradient {
        if currentTheme == .dark {
            return LinearGradient(
                colors: [rawMetalHigh.color, rawMetalLow.color],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [rawLightTextPrimary.color, rawLightTextSecondary.color],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    // Corner Radius
    public static var cornerRadius: CGFloat { 10.0 }
    public static var cardRadius: CGFloat { 10.0 }
    public static var controlRadius: CGFloat { 6.0 }

    // Spacing
    public enum Spacing {
        public static let xxs: CGFloat = 4.0
        public static let xs: CGFloat = 8.0
        public static let s: CGFloat = 12.0
        public static let m: CGFloat = 16.0
        public static let l: CGFloat = 24.0
    }
}
