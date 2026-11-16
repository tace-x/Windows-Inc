import SwiftUI
import DoomCore

/// Cinematic Cybernetic Design System tokens for DOOM OS.
/// Electric Cyan, Icy Blue, Deep Midnight Black, Dark Graphite, Restrained Silver.
public enum DoomCyberTheme {
    // Core Cyber Colors
    public static let midnightBlack = Color(red: 0.02, green: 0.03, blue: 0.05) // #05080D
    public static let deepMidnight = Color(red: 0.015, green: 0.02, blue: 0.035) // #040509
    public static let darkGraphite = Color(red: 0.05, green: 0.07, blue: 0.11) // #0D121C
    public static let elevatedGraphite = Color(red: 0.08, green: 0.10, blue: 0.16) // #141A29

    // Illumination Tokens
    public static let electricCyan = Color(red: 0.0, green: 0.94, blue: 1.0) // #00F0FF
    public static let icyBlue = Color(red: 0.22, green: 0.74, blue: 0.97) // #38BDF8
    public static let neonAzure = Color(red: 0.12, green: 0.55, blue: 0.98) // #1F8CFA
    public static let restrainedSilver = Color(red: 0.70, green: 0.76, blue: 0.85) // #CBD5E1
    public static let mutedSteel = Color(red: 0.35, green: 0.42, blue: 0.52) // #596B85

    // Status Colors
    public static let operationalEmerald = Color(red: 0.06, green: 0.85, blue: 0.55) // #10B981
    public static let standbyAmber = Color(red: 0.96, green: 0.62, blue: 0.04) // #F59E0B
    public static let errorCrimson = Color(red: 0.94, green: 0.27, blue: 0.27) // #EF4444

    // Gradients
    public static var holographicBackground: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.02, green: 0.03, blue: 0.06),
                Color(red: 0.01, green: 0.015, blue: 0.03)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    public static var cyanGlowGradient: LinearGradient {
        LinearGradient(
            colors: [electricCyan, icyBlue],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static var cardSurfaceGradient: LinearGradient {
        LinearGradient(
            colors: [
                darkGraphite.opacity(0.85),
                elevatedGraphite.opacity(0.65)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static var hudBorderGradient: LinearGradient {
        LinearGradient(
            colors: [
                electricCyan.opacity(0.5),
                icyBlue.opacity(0.2),
                electricCyan.opacity(0.4)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Holographic tech corner brackets (`┌ ┐ └ ┘`) modifier for futuristic cards.
public struct TechCornerBracketShape: Shape {
    public let bracketLength: CGFloat
    public let bracketWidth: CGFloat

    public init(bracketLength: CGFloat = 8, bracketWidth: CGFloat = 1.5) {
        self.bracketLength = bracketLength
        self.bracketWidth = bracketWidth
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let l = min(bracketLength, min(rect.width, rect.height) / 2)

        // Top-Left corner ┌
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + l))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))

        // Top-Right corner ┐
        path.move(to: CGPoint(x: rect.maxX - l, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))

        // Bottom-Right corner ┘
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - l))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - l, y: rect.maxY))

        // Bottom-Left corner └
        path.move(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - l))

        return path
    }
}

public struct HolographicCardModifier: ViewModifier {
    public let cornerRadius: CGFloat
    public let isHovered: Bool
    public let accentColor: Color

    public init(
        cornerRadius: CGFloat = 10,
        isHovered: Bool = false,
        accentColor: Color = DoomCyberTheme.electricCyan
    ) {
        self.cornerRadius = cornerRadius
        self.isHovered = isHovered
        self.accentColor = accentColor
    }

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(DoomCyberTheme.cardSurfaceGradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        isHovered ? accentColor.opacity(0.65) : accentColor.opacity(0.22),
                        lineWidth: isHovered ? 1.5 : 1
                    )
            )
            .overlay(
                TechCornerBracketShape(bracketLength: 10, bracketWidth: 1.5)
                    .stroke(
                        isHovered ? accentColor : accentColor.opacity(0.6),
                        lineWidth: 1.5
                    )
                    .padding(1)
            )
            .shadow(
                color: isHovered ? accentColor.opacity(0.18) : accentColor.opacity(0.04),
                radius: isHovered ? 12 : 6,
                x: 0,
                y: isHovered ? 2 : 1
            )
    }
}

public extension View {
    func holographicCard(
        cornerRadius: CGFloat = 10,
        isHovered: Bool = false,
        accentColor: Color = DoomCyberTheme.electricCyan
    ) -> some View {
        self.modifier(HolographicCardModifier(cornerRadius: cornerRadius, isHovered: isHovered, accentColor: accentColor))
    }
}
