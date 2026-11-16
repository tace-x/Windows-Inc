import SwiftUI
import DoomCore

/// Cinematic Cybernetic Design System tokens for DOOM OS,
/// meticulously matched to the holographic sci-fi HUD visual reference.
public enum DoomCyberTheme {
    // Core Cyber Backgrounds
    public static let midnightBlack = Color(red: 0.02, green: 0.03, blue: 0.05) // #05080D
    public static let deepMidnight = Color(red: 0.012, green: 0.018, blue: 0.032) // #030508
    public static let darkGraphite = Color(red: 0.04, green: 0.065, blue: 0.11) // #0A111C
    public static let elevatedGraphite = Color(red: 0.06, green: 0.095, blue: 0.16) // #0F1829
    public static let cardSurface = Color(red: 0.04, green: 0.07, blue: 0.125) // #0A1220

    // Illumination Tokens
    public static let electricCyan = Color(red: 0.0, green: 0.94, blue: 1.0) // #00F0FF
    public static let icyBlue = Color(red: 0.22, green: 0.74, blue: 0.97) // #38BDF8
    public static let neonAzure = Color(red: 0.12, green: 0.55, blue: 0.98) // #1F8CFA
    public static let restrainedSilver = Color(red: 0.70, green: 0.76, blue: 0.85) // #CBD5E1
    public static let mutedSteel = Color(red: 0.40, green: 0.48, blue: 0.58) // #667A94

    // Status Colors
    public static let operationalEmerald = Color(red: 0.06, green: 0.88, blue: 0.56) // #10E08F
    public static let standbyAmber = Color(red: 0.96, green: 0.65, blue: 0.12) // #F5A61E
    public static let errorCrimson = Color(red: 0.94, green: 0.27, blue: 0.27) // #EF4444
    public static let groqOrange = Color(red: 0.98, green: 0.44, blue: 0.18) // #FA702E

    // Gradients
    public static var holographicBackground: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.015, green: 0.025, blue: 0.045),
                Color(red: 0.008, green: 0.012, blue: 0.022)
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
                cardSurface.opacity(0.92),
                elevatedGraphite.opacity(0.80)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static var activePillGradient: LinearGradient {
        LinearGradient(
            colors: [
                darkGraphite.opacity(0.95),
                elevatedGraphite.opacity(0.90)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Holographic tech corner brackets (`┌ ┐ └ ┘`) modifier for futuristic HUD panels.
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
                        isHovered ? accentColor.opacity(0.85) : accentColor.opacity(0.35),
                        lineWidth: isHovered ? 1.5 : 1
                    )
            )
            .overlay(
                TechCornerBracketShape(bracketLength: 8, bracketWidth: 1.5)
                    .stroke(
                        isHovered ? accentColor : accentColor.opacity(0.65),
                        lineWidth: 1.5
                    )
                    .padding(0.5)
            )
            .shadow(
                color: isHovered ? accentColor.opacity(0.30) : accentColor.opacity(0.08),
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

// MARK: - Reusable Cyber UI Components

public struct CyberSectionHeader: View {
    public let tag: String
    public let title: String
    public let subtitle: String

    public init(tag: String, title: String, subtitle: String) {
        self.tag = tag
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(tag)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCyberTheme.electricCyan)
                Text("·")
                    .foregroundStyle(DoomCyberTheme.mutedSteel)
                Text(title)
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(Color.white)
            }
            Text(subtitle)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DoomCyberTheme.mutedSteel)
        }
    }
}

public enum CyberButtonStyle: Sendable {
    case primary
    case secondary
    case destructive
}

public struct CyberButton: View {
    public let title: String
    public let icon: String?
    public let style: CyberButtonStyle
    public let action: () -> Void

    @State private var isHovered: Bool = false

    public init(
        title: String,
        icon: String? = nil,
        style: CyberButtonStyle = .secondary,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(0.5)
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(borderColor, lineWidth: 1)
            )
            .shadow(color: shadowColor, radius: isHovered ? 8 : 4)
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.8), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private var foregroundColor: Color {
        switch style {
        case .primary:
            return Color.black
        case .secondary:
            return isHovered ? Color.white : DoomCyberTheme.restrainedSilver
        case .destructive:
            return isHovered ? Color.white : DoomCyberTheme.errorCrimson
        }
    }

    private var backgroundColor: Color {
        switch style {
        case .primary:
            return isHovered ? DoomCyberTheme.electricCyan : DoomCyberTheme.electricCyan.opacity(0.9)
        case .secondary:
            return isHovered ? DoomCyberTheme.elevatedGraphite : DoomCyberTheme.darkGraphite.opacity(0.8)
        case .destructive:
            return isHovered ? DoomCyberTheme.errorCrimson.opacity(0.8) : DoomCyberTheme.errorCrimson.opacity(0.15)
        }
    }

    private var borderColor: Color {
        switch style {
        case .primary:
            return DoomCyberTheme.electricCyan
        case .secondary:
            return isHovered ? DoomCyberTheme.electricCyan.opacity(0.8) : DoomCyberTheme.electricCyan.opacity(0.3)
        case .destructive:
            return isHovered ? DoomCyberTheme.errorCrimson : DoomCyberTheme.errorCrimson.opacity(0.5)
        }
    }

    private var shadowColor: Color {
        switch style {
        case .primary:
            return DoomCyberTheme.electricCyan.opacity(isHovered ? 0.5 : 0.2)
        case .secondary:
            return isHovered ? DoomCyberTheme.electricCyan.opacity(0.2) : Color.clear
        case .destructive:
            return DoomCyberTheme.errorCrimson.opacity(isHovered ? 0.4 : 0.1)
        }
    }
}

public enum CyberBadgeStatus: Sendable {
    case operational
    case standby
    case error
    case info
}

public struct CyberStatusBadge: View {
    public let text: String
    public let status: CyberBadgeStatus

    public init(_ text: String, status: CyberBadgeStatus = .info) {
        self.text = text
        self.status = status
    }

    private var color: Color {
        switch status {
        case .operational: return DoomCyberTheme.operationalEmerald
        case .standby: return DoomCyberTheme.standbyAmber
        case .error: return DoomCyberTheme.errorCrimson
        case .info: return DoomCyberTheme.electricCyan
        }
    }

    public var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
                .shadow(color: color.opacity(0.8), radius: 3)

            Text(text)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .tracking(0.6)
                .foregroundStyle(color)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(color.opacity(0.12))
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(color.opacity(0.35), lineWidth: 1)
        )
    }
}

public struct CyberTextField: View {
    public let placeholder: String
    @Binding public var text: String
    public let isSecure: Bool
    public let icon: String?

    @FocusState private var isFocused: Bool

    public init(
        placeholder: String,
        text: Binding<String>,
        isSecure: Bool = false,
        icon: String? = nil
    ) {
        self.placeholder = placeholder
        self._text = text
        self.isSecure = isSecure
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(isFocused ? DoomCyberTheme.electricCyan : DoomCyberTheme.mutedSteel)
            }

            if isSecure {
                SecureField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white)
                    .focused($isFocused)
            } else {
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white)
                    .focused($isFocused)
            }

            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(DoomCyberTheme.midnightBlack.opacity(0.8))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(
                    isFocused ? DoomCyberTheme.electricCyan : DoomCyberTheme.electricCyan.opacity(0.25),
                    lineWidth: isFocused ? 1.5 : 1
                )
        )
        .shadow(
            color: isFocused ? DoomCyberTheme.electricCyan.opacity(0.25) : Color.clear,
            radius: 6
        )
    }
}
