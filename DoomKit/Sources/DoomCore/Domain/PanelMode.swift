import Foundation

/// Operating mode of the DOOM floating response panel.
public enum PanelMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case doom = "DOOM"
    case gemini = "GEMINI"
    case auto = "AUTO"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .doom: return "DOOM"
        case .gemini: return "GEMINI"
        case .auto: return "AUTO"
        }
    }
}

