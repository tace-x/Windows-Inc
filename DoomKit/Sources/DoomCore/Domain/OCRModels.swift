import Foundation

/// Lifecycle and outcome state for an OCR-to-clipboard operation.
public enum OCRStatus: Equatable, Sendable {
    case idle
    case capturing
    case recognizing
    case succeeded(characterCount: Int)
    case cancelled
    case permissionDenied
    case noTextDetected
    case ocrFailed(reason: String)
    case clipboardFailed(reason: String)
    case captureFailed(reason: String)

    /// Concise user-facing status message suitable for minimal HUD indicators.
    public var statusMessage: String {
        switch self {
        case .idle:
            return ""
        case .capturing:
            return "Capturing screen."
        case .recognizing:
            return "Extracting text."
        case .succeeded:
            return "Text copied."
        case .cancelled:
            return "Capture cancelled."
        case .permissionDenied:
            return "Permission unavailable."
        case .noTextDetected:
            return "No text detected."
        case .ocrFailed, .captureFailed, .clipboardFailed:
            return "Capture failed."
        }
    }

    public var isSuccess: Bool {
        if case .succeeded = self { return true }
        return false
    }

    public var isInProgress: Bool {
        switch self {
        case .capturing, .recognizing:
            return true
        default:
            return false
        }
    }
}

/// Errors produced during full-display screen capture.
public enum OCRCaptureError: Error, Equatable, Sendable {
    case cancelled
    case permissionDenied
    case noDisplayAvailable
    case captureFailed(String)
}

/// Errors produced during Vision text recognition.
public enum OCRProcessingError: Error, Equatable, Sendable {
    case invalidImage
    case noTextDetected
    case cancelled
    case failed(String)
}

/// Guidance metadata presented when Screen Recording authorization is unavailable.
public enum OCRPermissionGuide {
    public static let permissionName = "Screen Recording"
    public static let explanation =
        "Screen Recording permission is required in System Settings > Privacy & Security > Screen & System Audio Recording to capture displays for OCR."
    public static let settingsURLString =
        "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
    public static let openSettingsButtonTitle = "Open System Settings"
}

/// Metadata describing an attached physical/virtual display available for full-screen OCR capture.
public struct OCRDisplayDescriptor: Equatable, Identifiable, Sendable {
    public let displayID: UInt32
    public let name: String
    public let widthPoints: Int
    public let heightPoints: Int
    public let scaleFactor: Double
    public let isPrimary: Bool
    public let isActive: Bool

    public var id: UInt32 { displayID }

    public init(
        displayID: UInt32,
        name: String,
        widthPoints: Int,
        heightPoints: Int,
        scaleFactor: Double,
        isPrimary: Bool,
        isActive: Bool
    ) {
        self.displayID = displayID
        self.name = name
        self.widthPoints = widthPoints
        self.heightPoints = heightPoints
        self.scaleFactor = scaleFactor
        self.isPrimary = isPrimary
        self.isActive = isActive
    }

    public var displaySummary: String {
        let scaleLabel = scaleFactor > 1.01 ? "Retina \(Int(scaleFactor.rounded()))x" : "1x"
        let roleTag = isPrimary ? "Primary" : "Secondary"
        return "\(name) · \(widthPoints)×\(heightPoints) (\(scaleLabel), \(roleTag))"
    }
}

/// Pure display target resolver for multi-monitor full-screen OCR.
public enum OCRDisplayResolver {
    public static func resolveTargetDisplay(
        preferredDisplayID: UInt32?,
        displays: [OCRDisplayDescriptor]
    ) -> OCRDisplayDescriptor? {
        guard !displays.isEmpty else { return nil }
        if let preferredID = preferredDisplayID,
           let matched = displays.first(where: { $0.displayID == preferredID }) {
            return matched
        }
        return displays.first(where: { $0.isActive })
            ?? displays.first(where: { $0.isPrimary })
            ?? displays.first
    }
}
