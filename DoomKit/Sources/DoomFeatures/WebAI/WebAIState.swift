import Foundation
import DoomCore

/// Authentication and workspace availability state inferred strictly from navigation lifecycle and URLs.
public enum WebAIAuthenticationState: Equatable, Sendable {
    case notLoaded
    case loading
    case signingIn(host: String)
    case loaded
    case compatibilityLimited(reason: String)
    case failed(message: String)

    public var isRestricted: Bool {
        if case .compatibilityLimited = self {
            return true
        }
        return false
    }

    public var isSigningIn: Bool {
        if case .signingIn = self {
            return true
        }
        return false
    }

    public var statusBadgeText: String? {
        switch self {
        case .notLoaded:
            return nil
        case .loading:
            return "Loading"
        case .signingIn:
            return "Sign in"
        case .loaded:
            return nil
        case .compatibilityLimited:
            return "Browser fallback"
        case .failed:
            return "Offline"
        }
    }
}

/// Immutable descriptor defining an official embedded Web AI workspace.
public struct WebAIProviderDescriptor: Equatable, Sendable {
    public let id: WebAIProviderID
    public let displayName: String
    public let modeLabel: String
    public let officialURL: URL
    public let hostDisplayName: String
    public let compatibilityNote: String

    public init(
        id: WebAIProviderID,
        compatibilityNote: String
    ) {
        self.id = id
        self.displayName = id.displayName
        self.modeLabel = id.modeLabel
        self.officialURL = id.officialURL
        self.hostDisplayName = id.hostDisplayName
        self.compatibilityNote = compatibilityNote
    }
}
