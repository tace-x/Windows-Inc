import Foundation

public enum MasterCopyState: Equatable, Sendable {
    case idle
    case acquiring
    case copied(characterCount: Int)
    case noSelection
    case selectionTooLarge(characterCount: Int, limit: Int)
    case permissionDenied
    case failed(reason: String)

    public var statusDescription: String {
        switch self {
        case .idle:
            return "Ready"
        case .acquiring:
            return "Copying selection…"
        case .copied(let count):
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            let formatted = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
            return "Copied successfully · \(formatted) characters"
        case .noSelection:
            return "No text selected"
        case .selectionTooLarge(let count, let limit):
            return "Selection too large (\(count) characters; limit \(limit))"
        case .permissionDenied:
            return "Accessibility permission needed to copy selection"
        case .failed(let reason):
            return "Copy failed: \(reason)"
        }
    }
}
