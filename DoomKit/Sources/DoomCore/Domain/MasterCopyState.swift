import Foundation

public enum MasterCopyState: Equatable, Sendable {
    case idle
    case acquiringSelection
    case copying
    case success(characterCount: Int)
    case noSelection
    case permissionDenied
    case selectionTooLarge(characterCount: Int, limit: Int)
    case unsupportedSelection(reason: String)
    case clipboardFailure(reason: String)

    // Backward-compatibility aliases
    public static func copied(characterCount: Int) -> MasterCopyState {
        .success(characterCount: characterCount)
    }

    public static var acquiring: MasterCopyState {
        .acquiringSelection
    }

    public static func failed(reason: String) -> MasterCopyState {
        .clipboardFailure(reason: reason)
    }

    public var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    public var statusDescription: String {
        switch self {
        case .idle:
            return "Ready"
        case .acquiringSelection:
            return "Reading selection…"
        case .copying:
            return "Copying to clipboard…"
        case .success(let count):
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            let formatted = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
            return "Copied successfully · \(formatted) characters"
        case .noSelection:
            return "No text selected"
        case .permissionDenied:
            return "Accessibility permission needed"
        case .selectionTooLarge(let count, let limit):
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            let formattedCount = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
            let formattedLimit = formatter.string(from: NSNumber(value: limit)) ?? "\(limit)"
            return "Selection too large (\(formattedCount) characters; limit \(formattedLimit))"
        case .unsupportedSelection(let reason):
            return "Selection not supported: \(reason)"
        case .clipboardFailure(let reason):
            return "Clipboard copy failed: \(reason)"
        }
    }
}
