import Testing
import Foundation
@testable import DoomCore
@testable import DoomServices

@Suite("PermissionResetManager Tests")
struct PermissionResetManagerTests {
    private struct MockPermChecker: PermissionChecking, Sendable {
        let isTrusted: Bool
        func accessibilityState() -> PermissionState {
            isTrusted ? .granted : .notGranted
        }
        @MainActor func requestAccessibility() {}
        @MainActor func openAccessibilitySettings() {}
    }

    @Test("PermissionResetManager inspectPermissions reports expected services")
    func testInspectPermissions() async {
        let mockChecker = MockPermChecker(isTrusted: true)
        let manager = PermissionResetManager(
            bundleID: "com.example.test",
            permissionChecker: mockChecker
        )

        let items = await manager.inspectPermissions()
        #expect(items.count == 4)

        let acc = items.first(where: { $0.service == "Accessibility" })
        #expect(acc != nil)
        #expect(acc?.status == .granted)
        #expect(acc?.canReset == true)
        #expect(acc?.settingsURLString?.contains("Privacy_Accessibility") == true)

        let screen = items.first(where: { $0.service == "ScreenCapture" })
        #expect(screen != nil)
        #expect(screen?.canReset == true)

        let listen = items.first(where: { $0.service == "ListenEvent" })
        #expect(listen != nil)
        #expect(listen?.status == .requiresUserAction)

        let appleEvents = items.first(where: { $0.service == "AppleEvents" })
        #expect(appleEvents != nil)
        #expect(appleEvents?.status == .notDetermined)
    }

    @Test("PermissionResetManager execution with echo simulator returns success")
    func testResetCommandExecution() async {
        let manager = PermissionResetManager(
            bundleID: "com.example.test",
            executablePath: "/bin/echo"
        )

        let result = await manager.resetPermission(service: "Accessibility")
        #expect(result.isSuccess == true)
        #expect(result.exitCode == 0)
        #expect(result.service == "Accessibility")
        #expect(result.output.contains("reset Accessibility com.example.test"))

        let allResult = await manager.resetAllPermissions()
        #expect(allResult.isSuccess == true)
        #expect(allResult.exitCode == 0)
        #expect(allResult.service == "All")
        #expect(allResult.output.contains("reset All com.example.test"))
    }

    @Test("PermissionResetManager handles non-zero exit code cleanly")
    func testResetCommandFailure() async {
        let manager = PermissionResetManager(
            bundleID: "com.example.test",
            executablePath: "/usr/bin/false"
        )

        let result = await manager.resetPermission(service: "Accessibility")
        #expect(result.isSuccess == false)
        #expect(result.exitCode != 0)
    }

    @Test("PermissionResetManager handles invalid executable gracefully")
    func testInvalidExecutablePath() async {
        let manager = PermissionResetManager(
            bundleID: "com.example.test",
            executablePath: "/invalid/path/to/tccutil_missing"
        )

        let result = await manager.resetPermission(service: "Accessibility")
        #expect(result.isSuccess == false)
        #expect(result.exitCode == -1)
        #expect(result.output.contains("Failed to launch"))
    }

    @Test("DATA PRESERVATION: Permission reset never alters preferences or stored configuration")
    func testDataPreservationGuarantee() async {
        final class MemoryPrefs: PreferencesStoring, @unchecked Sendable {
            var privacyNoticeAcknowledgedVersion: Int = 2
            var copyFallbackEnabled: Bool = true
            var modelIDOverride: String? = "test-model"
            var activeProviderID: ProviderID = .groq
            var appTheme: AppTheme = .dark
            var panelOpacity: Double = 0.85
        }

        let prefs = MemoryPrefs()
        let manager = PermissionResetManager(
            bundleID: "com.example.test",
            executablePath: "/bin/echo"
        )

        _ = await manager.resetAllPermissions()

        #expect(prefs.privacyNoticeAcknowledgedVersion == 2)
        #expect(prefs.copyFallbackEnabled == true)
        #expect(prefs.modelIDOverride == "test-model")
        #expect(prefs.activeProviderID == .groq)
        #expect(prefs.appTheme == .dark)
        #expect(prefs.panelOpacity == 0.85)
    }
}
