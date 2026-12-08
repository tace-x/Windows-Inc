import Testing
import Foundation
import DoomCore
@testable import DoomFeatures

private func makeTestContext() -> AppContext {
    AppContext.make(
        infoDictionary: [
            "CFBundleDisplayName": "DOOM",
            "CFBundleIdentifier": "com.example.doom",
            "CFBundleShortVersionString": "1.0.0",
            "CFBundleVersion": "42"
        ],
        arguments: ["DOOM"]
    )
}

private final class MockPermissionChecker: PermissionChecking, @unchecked Sendable {
    var state: PermissionState = .granted
    func accessibilityState() -> PermissionState { state }
    @MainActor func requestAccessibility() {}
    @MainActor func openAccessibilitySettings() {}
}

private final class MockPreferences: PreferencesStoring, @unchecked Sendable {
    var privacyNoticeAcknowledgedVersion: Int = 1
    var copyFallbackEnabled: Bool = false
    var modelIDOverride: String? = nil
    var activeProviderID: ProviderID = .gemini
    var providerPriority: [ProviderID] = ProviderID.defaultPriority
    var isFailoverEnabled: Bool = true
    var appTheme: AppTheme = .dark
    var restorePanelLayout: Bool = true
    var lastPanelOrigin: PanelPoint? = nil
    var lastPanelSize: PanelSize? = nil
    var lastDoomPanelSize: PanelSize? = nil
    var lastGeminiPanelSize: PanelSize? = nil
}

private final class MockPermissionResetter: PermissionResetting, @unchecked Sendable {
    var inspectedItems: [ManagedPermissionItem] = [
        ManagedPermissionItem(
            id: "accessibility",
            service: "Accessibility",
            displayName: "Accessibility",
            whyNeeded: "Test description",
            status: .granted,
            canReset: true,
            reauthorizationGuide: "Test guide",
            settingsURLString: nil
        )
    ]
    var resetServiceResult: PermissionResetResult = PermissionResetResult(
        service: "Accessibility",
        exitCode: 0,
        output: "reset Accessibility com.example.doom",
        isSuccess: true
    )
    var resetAllResult: PermissionResetResult = PermissionResetResult(
        service: "All",
        exitCode: 0,
        output: "reset All com.example.doom",
        isSuccess: true
    )
    var requestedServiceResets: [String] = []
    var resetAllCalledCount: Int = 0

    func inspectPermissions() async -> [ManagedPermissionItem] {
        inspectedItems
    }

    func resetPermission(service: String) async -> PermissionResetResult {
        requestedServiceResets.append(service)
        return resetServiceResult
    }

    func resetAllPermissions() async -> PermissionResetResult {
        resetAllCalledCount += 1
        return resetAllResult
    }
}

@Suite("Permission Control Center Tests")
struct PermissionControlCenterTests {

    @Test("Default permission items are populated when reset manager is nil")
    @MainActor
    func testDefaultPermissionsLoading() async {
        let prefs = MockPreferences()
        let checker = MockPermissionChecker()
        checker.state = .granted

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: checker,
                preferences: prefs,
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        await model.loadPermissions()

        #expect(model.managedPermissions.count == 4)
        #expect(model.managedPermissions[0].id == "accessibility")
        #expect(model.managedPermissions[0].status == .granted)
        #expect(model.managedPermissions[1].id == "screenCapture")
        #expect(model.managedPermissions[2].id == "inputMonitoring")
        #expect(model.managedPermissions[3].id == "automation")
    }

    @Test("Custom permission reset manager provides items to model")
    @MainActor
    func testCustomPermissionsLoading() async {
        let resetter = MockPermissionResetter()
        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                permissionResetManager: resetter
            )
        )

        await model.loadPermissions()

        #expect(model.managedPermissions.count == 1)
        #expect(model.managedPermissions.first?.id == "accessibility")
    }

    @Test("Reset single permission success updates feedback and result")
    @MainActor
    func testResetSinglePermissionSuccess() async {
        let resetter = MockPermissionResetter()
        resetter.resetServiceResult = PermissionResetResult(
            service: "Accessibility",
            exitCode: 0,
            output: "Success",
            isSuccess: true
        )

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                permissionResetManager: resetter
            )
        )

        let item = ManagedPermissionItem(
            id: "accessibility",
            service: "Accessibility",
            displayName: "Accessibility",
            whyNeeded: "Test",
            status: .granted,
            canReset: true,
            reauthorizationGuide: "Guide"
        )

        await model.resetSinglePermission(item)

        #expect(resetter.requestedServiceResets == ["Accessibility"])
        #expect(model.lastPermissionResetResult?.isSuccess == true)
        #expect(model.permissionResetFeedbackMessage?.contains("PERMISSIONS RESET INITIATED") == true)
        #expect(model.permissionResetFeedbackMessage?.contains("Accessibility") == true)
    }

    @Test("Reset single permission failure shows failure message")
    @MainActor
    func testResetSinglePermissionFailure() async {
        let resetter = MockPermissionResetter()
        resetter.resetServiceResult = PermissionResetResult(
            service: "ScreenCapture",
            exitCode: 1,
            output: "tccutil error: cannot reset service",
            isSuccess: false
        )

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                permissionResetManager: resetter
            )
        )

        let item = ManagedPermissionItem(
            id: "screenCapture",
            service: "ScreenCapture",
            displayName: "Screen Recording",
            whyNeeded: "Test",
            status: .notGranted,
            canReset: true,
            reauthorizationGuide: "Guide"
        )

        await model.resetSinglePermission(item)

        #expect(model.lastPermissionResetResult?.isSuccess == false)
        #expect(model.permissionResetFeedbackMessage?.contains("RESET FAILED") == true)
    }

    @Test("Reset all permissions success updates feedback and result")
    @MainActor
    func testResetAllPermissionsSuccess() async {
        let resetter = MockPermissionResetter()
        resetter.resetAllResult = PermissionResetResult(
            service: "All",
            exitCode: 0,
            output: "All services reset",
            isSuccess: true
        )

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                permissionResetManager: resetter
            )
        )

        await model.resetAllPermissions()

        #expect(resetter.resetAllCalledCount == 1)
        #expect(model.lastPermissionResetResult?.isSuccess == true)
        #expect(model.permissionResetFeedbackMessage?.contains("PERMISSIONS RESET INITIATED") == true)
        #expect(model.permissionResetFeedbackMessage?.contains("All \(BrandIdentity.appName) permissions reset") == true)
    }

    @Test("Reset all permissions failure shows failure message")
    @MainActor
    func testResetAllPermissionsFailure() async {
        let resetter = MockPermissionResetter()
        resetter.resetAllResult = PermissionResetResult(
            service: "All",
            exitCode: 2,
            output: "Operation failed",
            isSuccess: false
        )

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                permissionResetManager: resetter
            )
        )

        await model.resetAllPermissions()

        #expect(model.lastPermissionResetResult?.isSuccess == false)
        #expect(model.permissionResetFeedbackMessage?.contains("RESET FAILED") == true)
    }

    @Test("Control center section switching works for all sections")
    @MainActor
    func testControlCenterSectionNavigation() {
        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        for section in MainWindowModel.ControlCenterSection.allCases {
            model.selectedSection = section
            #expect(model.selectedSection == section)
            #expect(!section.rawValue.isEmpty)
            #expect(!section.id.isEmpty)
        }
    }

    @Test("Sidebar toggle toggles expansion state")
    @MainActor
    func testSidebarToggle() {
        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        let initial = model.isSidebarExpanded
        model.toggleSidebar()
        #expect(model.isSidebarExpanded == !initial)
        model.toggleSidebar()
        #expect(model.isSidebarExpanded == initial)
    }

    @Test("Theme and layout actions update model and preferences")
    @MainActor
    func testThemeAndLayoutActions() {
        let prefs = MockPreferences()
        var didResetLayout = false

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: prefs,
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                setThemeAction: { _ in },
                resetLayoutAction: { didResetLayout = true }
            )
        )

        model.setTheme(.light)
        #expect(model.appTheme == .light)
        #expect(prefs.appTheme == .light)

        model.setTheme(.dark)
        #expect(model.appTheme == .dark)
        #expect(prefs.appTheme == .dark)

        model.resetLayout()
        #expect(didResetLayout == true)
    }

    @Test("Accessibility enabled before launching DOOM initializes granted state")
    @MainActor
    func testAccessibilityEnabledBeforeLaunch() async {
        let checker = MockPermissionChecker()
        checker.state = .granted

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: checker,
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        #expect(model.isAccessibilityGranted == true)
        await model.loadPermissions()
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .granted)
    }

    @Test("Accessibility enabled while DOOM is running updates immediately upon refresh")
    @MainActor
    func testAccessibilityEnabledWhileRunning() async {
        let checker = MockPermissionChecker()
        checker.state = .notGranted

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: checker,
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        #expect(model.isAccessibilityGranted == false)
        await model.loadPermissions()
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .notGranted)

        // User grants accessibility in macOS Settings while app is open
        checker.state = .granted

        // Returning to app triggers refresh or loadPermissions
        await model.refresh()

        #expect(model.isAccessibilityGranted == true)
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .granted)
        #expect(model.status == .ready)
    }

    @Test("Accessibility revoked and re-granted updates live state without stale caching")
    @MainActor
    func testAccessibilityRevokedAndReGranted() async {
        let checker = MockPermissionChecker()
        checker.state = .granted

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: checker,
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        #expect(model.isAccessibilityGranted == true)
        await model.loadPermissions()
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .granted)

        // Permission revoked in macOS Settings
        checker.state = .notGranted
        _ = model.checkAccessibilityPermission()
        #expect(model.isAccessibilityGranted == false)
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .notGranted)
        #expect(model.status == .setupNeeded)

        // Permission granted again
        checker.state = .granted
        await model.refresh()
        #expect(model.isAccessibilityGranted == true)
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .granted)
        #expect(model.status == .ready)
    }

    @Test("checkAccessibilityPermission synchronously updates both model and managed items")
    @MainActor
    func testAuthoritativePermissionRefreshSynchronizesModelAndManagedItems() async {
        let checker = MockPermissionChecker()
        checker.state = .notGranted

        let model = MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: checker,
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        await model.loadPermissions()
        #expect(model.isAccessibilityGranted == false)
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .notGranted)

        checker.state = .granted
        let result = model.checkAccessibilityPermission()
        #expect(result == true)
        #expect(model.isAccessibilityGranted == true)
        #expect(model.managedPermissions.first(where: { $0.id == "accessibility" })?.status == .granted)
    }
}
