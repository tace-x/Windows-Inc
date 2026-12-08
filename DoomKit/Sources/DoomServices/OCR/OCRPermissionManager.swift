import Foundation
import DoomCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Abstraction over macOS Screen Recording permission checks and System Settings navigation.
public protocol OCRPermissionProviding: Sendable {
    func hasScreenRecordingPermission() -> Bool
    @MainActor func requestScreenRecordingPermission() -> Bool
    @MainActor func openScreenRecordingSettings()
}

/// Documented macOS Screen Recording permission provider using CoreGraphics and System Settings deep-linking.
public struct SystemOCRPermissionProvider: OCRPermissionProviding, Sendable {
    public init() {}

    public func hasScreenRecordingPermission() -> Bool {
        #if canImport(CoreGraphics)
        return CGPreflightScreenCaptureAccess()
        #else
        return false
        #endif
    }

    @MainActor
    public func requestScreenRecordingPermission() -> Bool {
        #if canImport(CoreGraphics)
        if CGPreflightScreenCaptureAccess() {
            return true
        }
        return CGRequestScreenCaptureAccess()
        #else
        return false
        #endif
    }

    @MainActor
    public func openScreenRecordingSettings() {
        #if canImport(AppKit)
        if let url = URL(string: OCRPermissionGuide.settingsURLString) {
            NSWorkspace.shared.open(url)
        }
        #endif
    }
}

/// Manages Screen Recording permission checks and settings guidance for OCR capture without resetting or bypassing TCC.
public final class OCRPermissionManager: Sendable {
    private let provider: any OCRPermissionProviding

    public init(provider: any OCRPermissionProviding = SystemOCRPermissionProvider()) {
        self.provider = provider
    }

    public func currentStatus() -> DetailedPermissionStatus {
        provider.hasScreenRecordingPermission() ? .granted : .notGranted
    }

    /// Checks whether Screen Recording access is available, requesting via documented macOS APIs if needed.
    @MainActor
    public func ensurePermission() -> Bool {
        if provider.hasScreenRecordingPermission() {
            return true
        }
        return provider.requestScreenRecordingPermission()
    }

    @MainActor
    public func openSystemSettings() {
        provider.openScreenRecordingSettings()
    }
}
