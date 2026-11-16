import SwiftUI
import DoomCore

public struct PanelStatusNotice: Equatable, Sendable {
    public enum Style: Sendable {
        case error
        case warning
        case info

        public var iconName: String {
            switch self {
            case .error:
                return "xmark.circle.fill"
            case .warning:
                return "exclamationmark.triangle.fill"
            case .info:
                return "info.circle.fill"
            }
        }
    }

    public let message: String
    public let style: Style
    public let actionTitle: String?

    public init(message: String, style: Style = .error, actionTitle: String? = nil) {
        self.message = message
        self.style = style
        self.actionTitle = actionTitle
    }
}

