import SwiftUI
import DoomCore

/// The definitive Carbon Black & Emerald design system for the DOOM floating panel.
/// Based on dark hardware finishes: matte carbon-black, polished graphite, subtle metallic highlights,
/// and selective emerald-green accents.
public enum DoomCarbonEmeraldTheme {

    // MARK: - Dark Palette Tokens (Exact Reference Values)

    /// Primary background: #080A09 (Deep carbon black)
    public static let primaryBackground = Color(red: 0x08 / 255.0, green: 0x0A / 255.0, blue: 0x09 / 255.0)

    /// Sidebar / Secondary background: #101211 (Near-black surfaces / headers)
    public static let secondaryBackground = Color(red: 0x10 / 255.0, green: 0x12 / 255.0, blue: 0x11 / 255.0)

    /// Primary card surface: #141715 (Dark graphite cards)
    public static let cardSurface = Color(red: 0x14 / 255.0, green: 0x17 / 255.0, blue: 0x15 / 255.0)

    /// Elevated card surface: #191E1B (Interactive items, keycaps, hover states)
    public static let elevatedSurface = Color(red: 0x19 / 255.0, green: 0x1E / 255.0, blue: 0x1B / 255.0)

    /// Elevated hover: #232A27
    public static let elevatedHover = Color(red: 0x23 / 255.0, green: 0x2A / 255.0, blue: 0x27 / 255.0)

    /// Primary emerald: #00C878 (Refined emerald green accent)
    public static let primaryEmerald = Color(red: 0x00 / 255.0, green: 0xC8 / 255.0, blue: 0x78 / 255.0)

    /// Bright emerald: #00E58A (Vibrant highlight / active states)
    public static let brightEmerald = Color(red: 0x00 / 255.0, green: 0xE5 / 255.0, blue: 0x8A / 255.0)

    /// Primary text: #F5F7F6 (High-contrast clean typography)
    public static let primaryText = Color(red: 0xF5 / 255.0, green: 0xF7 / 255.0, blue: 0xF6 / 255.0)

    /// Secondary text: #A0A8A3 (Refined readable secondary labels)
    public static let secondaryText = Color(red: 0xA0 / 255.0, green: 0xA8 / 255.0, blue: 0xA3 / 255.0)

    /// Muted text: #707A73 (Timestamps, metadata, footnotes)
    public static let mutedText = Color(red: 0x70 / 255.0, green: 0x7A / 255.0, blue: 0x73 / 255.0)

    /// Border: #292F2C (Fine, subtle edge definition)
    public static let border = Color(red: 0x29 / 255.0, green: 0x2F / 255.0, blue: 0x2C / 255.0)

    /// Border subtle: 60% opacity border
    public static let borderSubtle = Color(red: 0x29 / 255.0, green: 0x2F / 255.0, blue: 0x2C / 255.0).opacity(0.6)

    /// Warning: #F5B900 (Warm amber for cooldowns and cautions)
    public static let warning = Color(red: 0xF5 / 255.0, green: 0xB9 / 255.0, blue: 0x00 / 255.0)

    /// Error: #F04444 (Restrained red for error notices)
    public static let error = Color(red: 0xF0 / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0)

    // MARK: - Light Theme Tokens

    public static let lightPrimaryBackground = Color(red: 0xF8 / 255.0, green: 0xF9 / 255.0, blue: 0xFA / 255.0)
    public static let lightSecondaryBackground = Color(red: 0xF1 / 255.0, green: 0xF3 / 255.0, blue: 0xF5 / 255.0)
    public static let lightCardSurface = Color(red: 0xFF / 255.0, green: 0xFF / 255.0, blue: 0xFF / 255.0)
    public static let lightElevatedSurface = Color(red: 0xEA / 255.0, green: 0xEE / 255.0, blue: 0xF2 / 255.0)
    public static let lightElevatedHover = Color(red: 0xDE / 255.0, green: 0xE2 / 255.0, blue: 0xE6 / 255.0)
    public static let lightPrimaryEmerald = Color(red: 0x00 / 255.0, green: 0xA3 / 255.0, blue: 0x62 / 255.0)
    public static let lightPrimaryText = Color(red: 0x11 / 255.0, green: 0x18 / 255.0, blue: 0x27 / 255.0)
    public static let lightSecondaryText = Color(red: 0x4B / 255.0, green: 0x55 / 255.0, blue: 0x63 / 255.0)
    public static let lightMutedText = Color(red: 0x6B / 255.0, green: 0x72 / 255.0, blue: 0x80 / 255.0)
    public static let lightBorder = Color(red: 0xE5 / 255.0, green: 0xE7 / 255.0, blue: 0xEB / 255.0)

    // MARK: - Dynamic Theme Accessors

    public static func bg(for theme: AppTheme) -> Color {
        theme == .dark ? primaryBackground : lightPrimaryBackground
    }

    public static func secondaryBg(for theme: AppTheme) -> Color {
        theme == .dark ? secondaryBackground : lightSecondaryBackground
    }

    public static func card(for theme: AppTheme) -> Color {
        theme == .dark ? cardSurface : lightCardSurface
    }

    public static func elevated(for theme: AppTheme) -> Color {
        theme == .dark ? elevatedSurface : lightElevatedSurface
    }

    public static func elevatedHover(for theme: AppTheme) -> Color {
        theme == .dark ? elevatedHover : lightElevatedHover
    }

    public static func emerald(for theme: AppTheme) -> Color {
        theme == .dark ? primaryEmerald : lightPrimaryEmerald
    }

    public static func text(for theme: AppTheme) -> Color {
        theme == .dark ? primaryText : lightPrimaryText
    }

    public static func textSec(for theme: AppTheme) -> Color {
        theme == .dark ? secondaryText : lightSecondaryText
    }

    public static func textMuted(for theme: AppTheme) -> Color {
        theme == .dark ? mutedText : lightMutedText
    }

    public static func stroke(for theme: AppTheme) -> Color {
        theme == .dark ? border : lightBorder
    }

    public static func buttonOnEmeraldText(for theme: AppTheme) -> Color {
        theme == .dark ? primaryBackground : .white
    }
}

// MARK: - Carbon Card Modifier

public struct CarbonCardModifier: ViewModifier {
    public let cornerRadius: CGFloat
    public let isHighlighted: Bool
    public let isHovered: Bool
    public let highlightColor: Color

    public init(
        cornerRadius: CGFloat = 10,
        isHighlighted: Bool = false,
        isHovered: Bool = false,
        highlightColor: Color = DoomCarbonEmeraldTheme.primaryEmerald
    ) {
        self.cornerRadius = cornerRadius
        self.isHighlighted = isHighlighted
        self.isHovered = isHovered
        self.highlightColor = highlightColor
    }

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(DoomCarbonEmeraldTheme.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        isHighlighted ? highlightColor : (isHovered ? DoomCarbonEmeraldTheme.border.opacity(0.9) : DoomCarbonEmeraldTheme.border),
                        lineWidth: isHighlighted ? 1.5 : 1
                    )
            )
            .shadow(
                color: isHighlighted ? highlightColor.opacity(0.15) : Color.black.opacity(0.25),
                radius: isHovered ? 8 : 4,
                x: 0,
                y: isHovered ? 2 : 1
            )
    }
}

public extension View {
    func carbonCard(
        cornerRadius: CGFloat = 10,
        isHighlighted: Bool = false,
        isHovered: Bool = false,
        highlightColor: Color = DoomCarbonEmeraldTheme.primaryEmerald
    ) -> some View {
        self.modifier(CarbonCardModifier(
            cornerRadius: cornerRadius,
            isHighlighted: isHighlighted,
            isHovered: isHovered,
            highlightColor: highlightColor
        ))
    }
}
