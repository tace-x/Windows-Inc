import Testing
import Foundation
import SwiftUI
import DoomCore
@testable import DoomFeatures

private func makeContext() -> AppContext {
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

private final class TestPermissionChecker: PermissionChecking, @unchecked Sendable {
    func accessibilityState() -> PermissionState { .granted }
    @MainActor func requestAccessibility() {}
    @MainActor func openAccessibilitySettings() {}
}

private final class TestPreferences: PreferencesStoring, @unchecked Sendable {
    var privacyNoticeAcknowledgedVersion: Int = 1
    var copyFallbackEnabled: Bool = false
    var modelIDOverride: String? = nil
    var activeProviderID: ProviderID = .gemini
    var providerPriority: [ProviderID] = ProviderID.defaultPriority
    var isFailoverEnabled: Bool = true
    var appTheme: AppTheme = .dark
    var restorePanelLayout: Bool = true
}

@Suite("Cyber Intelligence Interface Tests")
struct CyberIntelligenceInterfaceTests {

    @Test("DoomCyberTheme tokens are properly defined")
    func testCyberThemeColors() {
        #expect(DoomCyberTheme.electricCyan != Color.clear)
        #expect(DoomCyberTheme.icyBlue != Color.clear)
        #expect(DoomCyberTheme.midnightBlack != Color.clear)
        #expect(DoomCyberTheme.darkGraphite != Color.clear)
        #expect(DoomCyberTheme.operationalEmerald != Color.clear)
        #expect(DoomCyberTheme.standbyAmber != Color.clear)
        #expect(DoomCyberTheme.errorCrimson != Color.clear)
        #expect(DoomCyberTheme.groqOrange != Color.clear)
    }

    @Test("HolographicIntelligenceCoreView initializes properly")
    @MainActor
    func testHolographicCore() {
        let core = HolographicIntelligenceCoreView(diameter: 165)
        #expect(core.diameter == 165)
    }

    @Test("HolographicWaveformView initializes properly")
    @MainActor
    func testWaveform() {
        let waveform = HolographicWaveformView(height: 80, isTransmitting: true)
        #expect(waveform.height == 80)
        #expect(waveform.isTransmitting == true)
    }

    @Test("HolographicKpiCard initializes properly")
    @MainActor
    func testKpiCard() {
        let card = HolographicKpiCard(
            title: "CONFIGURED PROVIDERS",
            value: "1 / 3",
            subtitle: "Stored in Keychain",
            icon: "square.stack.3d.up",
            accentColor: DoomCyberTheme.electricCyan
        )
        #expect(card.title == "CONFIGURED PROVIDERS")
        #expect(card.value == "1 / 3")
    }

    @Test("ProviderPriorityPipelineView can be instantiated")
    @MainActor
    func testProviderPriorityPipeline() {
        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: TestPermissionChecker(),
                preferences: TestPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        let pipeline = ProviderPriorityPipelineView(model: model)
        #expect(pipeline.model.activeProviderID == .gemini)
    }

    @Test("CyberMetricsGrid can be instantiated")
    @MainActor
    func testMetricsGrid() {
        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: TestPermissionChecker(),
                preferences: TestPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        let grid = CyberMetricsGrid(model: model)
        #expect(grid.model.providerPriority.count >= 3)
    }

    @Test("CyberOverviewView can be instantiated with MainWindowModel")
    @MainActor
    func testCyberOverviewView() {
        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: TestPermissionChecker(),
                preferences: TestPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        let overview = CyberOverviewView(model: model)
        #expect(overview.model.activeProviderID == .gemini)
    }
}
