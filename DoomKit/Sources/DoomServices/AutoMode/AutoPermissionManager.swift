import Foundation
import DoomCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Integrates AUTO mode permission status with DOOM's centralized `PermissionChecking` system.
/// Does not duplicate TCC state management or call private APIs.
public struct AutoPermissionManager: Sendable {
    private let permissionChecker: any PermissionChecking

    public init(permissionChecker: any PermissionChecking) {
        self.permissionChecker = permissionChecker
    }

    /// Live non-prompting check of Accessibility trust and synthetic event-posting authorization.
    public func currentStatus() -> AutoPermissionStatus {
        let accessibility = permissionChecker.accessibilityState()
        #if canImport(CoreGraphics)
        let postAllowed = CGPreflightPostEventAccess()
        #else
        let postAllowed = false
        #endif
        return AutoPermissionStatus(
            accessibility: accessibility,
            postEventAuthorized: postAllowed
        )
    }

    /// Requests macOS Accessibility prompt only when permission is currently missing.
    @MainActor
    public func requestPermissionIfNeeded() {
        guard !currentStatus().isAuthorizedForAuto else { return }
        permissionChecker.requestAccessibility()
    }

    /// Opens System Settings directly to Privacy & Security -> Accessibility.
    @MainActor
    public func openPrivacySettings() {
        permissionChecker.openAccessibilitySettings()
    }
}
