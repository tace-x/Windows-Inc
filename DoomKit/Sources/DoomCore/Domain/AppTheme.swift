import Foundation

/// Application-wide visual theme mode.
public enum AppTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case dark = "Dark"
    case light = "Light"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }
}
