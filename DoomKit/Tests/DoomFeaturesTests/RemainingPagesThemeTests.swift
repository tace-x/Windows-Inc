import Testing
import Foundation
import SwiftUI
import DoomCore
@testable import DoomFeatures

private func makeTestContext() -> AppContext {
    AppContext.make(
        infoDictionary: [
            "CFBundleDisplayName": "DOOM",
            "CFBundleIdentifier": "com.tace.doom",
            "CFBundleShortVersionString": "1.0.0",
            "CFBundleVersion": "1"
        ],
        arguments: ["DOOM"]
    )
}

private final class MockPermissionChecker: PermissionChecking, @unchecked Sendable {
    func accessibilityState() -> PermissionState { .granted }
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
}

@Suite("Remaining Pages Carbon Emerald Theme Tests")
struct RemainingPagesThemeTests {

    @MainActor
    private func makeTestModel() -> MainWindowModel {
        MainWindowModel(
            context: makeTestContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: MockPermissionChecker(),
                preferences: MockPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )
    }

    @Test("CarbonCardModifier applies Carbon Emerald styling")
    @MainActor
    func testCarbonCardModifier() {
        let modifier = CarbonCardModifier(cornerRadius: 12, isHighlighted: true, isHovered: false, highlightColor: DoomCarbonEmeraldTheme.primaryEmerald)
        #expect(modifier.cornerRadius == 12)
        #expect(modifier.isHighlighted == true)
        #expect(modifier.isHovered == false)
        #expect(modifier.highlightColor == DoomCarbonEmeraldTheme.primaryEmerald)
    }

    @Test("PermissionControlCenterView instantiates with Carbon Emerald components")
    @MainActor
    func testPermissionControlCenterViewInstantiation() {
        let model = makeTestModel()
        var resetAllCalled = false
        var resetSingleCalled = false

        let view = PermissionControlCenterView(
            model: model,
            onResetAll: { resetAllCalled = true },
            onResetSingle: { _ in resetSingleCalled = true }
        )

        #expect(view.model.selectedSection == .overview)
        view.onResetAll()
        #expect(resetAllCalled == true)
        #expect(!resetSingleCalled)
    }

    @Test("DoomSettingsView instantiates with Carbon Emerald components")
    @MainActor
    func testDoomSettingsViewInstantiation() {
        let model = makeTestModel()
        var privacyNoticeOpened = false

        let view = DoomSettingsView(
            model: model,
            onOpenPrivacyNotice: { privacyNoticeOpened = true }
        )

        #expect(view.model.appTheme == .dark)
        view.onOpenPrivacyNotice()
        #expect(privacyNoticeOpened == true)
    }

    @Test("MainWindowView instantiates and switches through all 8 pages without error")
    @MainActor
    func testMainWindowViewSectionSwitching() {
        let model = makeTestModel()
        let mainWindow = MainWindowView(model: model)
        #expect(mainWindow.model.selectedSection == .overview)

        // Switch to all 8 pages under redesign scope
        let targetSections: [MainWindowModel.ControlCenterSection] = [
            .providers,
            .modelLibrary,
            .intelligence,
            .memory,
            .automation,
            .diagnostics,
            .permissions,
            .settings
        ]

        for section in targetSections {
            model.selectedSection = section
            #expect(model.selectedSection == section)
        }
    }

    @Test("Autonomous Intelligence section limits and safety level constants")
    @MainActor
    func testAutonomousSectionSafetyHierarchy() {
        let model = makeTestModel()
        #expect(model.autonomousLimits.maxSteps == 5)
        #expect(model.autonomousLimits.timeoutSeconds == 60)
        #expect(model.autonomousLimits.requireApprovalForSensitive == true)

        var newLimits = model.autonomousLimits
        newLimits.maxSteps = 12
        newLimits.timeoutSeconds = 90
        newLimits.requireApprovalForSensitive = false
        model.updateAutonomousLimits(newLimits)

        #expect(model.autonomousLimits.maxSteps == 12)
        #expect(model.autonomousLimits.timeoutSeconds == 90)
        #expect(model.autonomousLimits.requireApprovalForSensitive == false)
    }

    @Test("Failover Engine & Routing priority ordering")
    @MainActor
    func testRoutingSectionPriorityOrder() {
        let model = makeTestModel()
        #expect(model.providerPriority == [.gemini, .groq, .freeLLMAPI])
        #expect(model.isFailoverEnabled == true)

        // Move groq up
        model.moveProviderUp(.groq)
        #expect(model.providerPriority == [.groq, .gemini, .freeLLMAPI])

        // Toggle failover
        model.setFailoverEnabled(false)
        #expect(model.isFailoverEnabled == false)
    }

    @Test("Model Library search and filtering")
    @MainActor
    func testModelLibraryFiltering() {
        let model = makeTestModel()
        model.modelSearchText = "flash"
        #expect(model.modelSearchText == "flash")
        model.modelProviderFilter = .gemini
        #expect(model.modelProviderFilter == .gemini)
    }

    @Test("Diagnostics Section report export readiness")
    @MainActor
    func testDiagnosticsReportExport() async {
        let model = makeTestModel()
        #expect(!model.isExportDiagnosticsSheetPresented)
        await model.runDiagnostics()
        #expect(model.diagnosticsReport != nil)
        model.prepareExportDiagnostics()
        #expect(model.isExportDiagnosticsSheetPresented)
        #expect(model.exportedReportText.contains("DIAGNOSTICS REPORT"))
    }
}
