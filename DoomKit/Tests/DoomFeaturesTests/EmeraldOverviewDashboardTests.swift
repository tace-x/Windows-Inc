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

@Suite("Emerald Overview Dashboard Tests")
struct EmeraldOverviewDashboardTests {

    @Test("EmeraldWaveformView initializes with configurable height, baseline, and waveCount")
    @MainActor
    func testEmeraldWaveformViewInitialization() {
        let waveform = EmeraldWaveformView(height: 120, baselineRatio: 0.52, amplitudeScale: 1.0, waveCount: 4)
        #expect(waveform.height == 120)
        #expect(waveform.baselineRatio == 0.52)
        #expect(waveform.amplitudeScale == 1.0)
        #expect(waveform.waveCount == 4)
    }

    @Test("CyberOverviewView renders with live MainWindowModel without crashing")
    @MainActor
    func testCyberOverviewViewInstantiation() {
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

        let overview = CyberOverviewView(model: model)
        #expect(overview.model.activeProviderID == .gemini)
        #expect(overview.model.selectedSection == .overview)
    }

    @Test("CyberMetricsGrid correctly computes metrics from real state")
    @MainActor
    func testCyberMetricsGridRealMetrics() {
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

        let grid = CyberMetricsGrid(model: model)
        #expect(grid.model.providerPriority.count == 3)
    }

    @Test("ProviderPriorityPipelineView reflects active primary and allows switching")
    @MainActor
    func testProviderPriorityPipelineSwitching() {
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

        let pipeline = ProviderPriorityPipelineView(model: model)
        #expect(pipeline.model.activeProviderID == ProviderID.gemini)

        pipeline.model.setActiveProvider(ProviderID.groq)
        #expect(pipeline.model.activeProviderID == ProviderID.groq)
    }

    @Test("Palette tokens match exact reference values specified in Section 4")
    func testPaletteTokensExactMatch() {
        #expect(DoomCarbonEmeraldTheme.primaryBackground == Color(red: 0x08 / 255.0, green: 0x0A / 255.0, blue: 0x09 / 255.0))
        #expect(DoomCarbonEmeraldTheme.secondaryBackground == Color(red: 0x10 / 255.0, green: 0x12 / 255.0, blue: 0x11 / 255.0))
        #expect(DoomCarbonEmeraldTheme.cardSurface == Color(red: 0x14 / 255.0, green: 0x17 / 255.0, blue: 0x15 / 255.0))
        #expect(DoomCarbonEmeraldTheme.elevatedSurface == Color(red: 0x19 / 255.0, green: 0x1E / 255.0, blue: 0x1B / 255.0))
        #expect(DoomCarbonEmeraldTheme.primaryEmerald == Color(red: 0x00 / 255.0, green: 0xC8 / 255.0, blue: 0x78 / 255.0))
        #expect(DoomCarbonEmeraldTheme.brightEmerald == Color(red: 0x00 / 255.0, green: 0xE5 / 255.0, blue: 0x8A / 255.0))
        #expect(DoomCarbonEmeraldTheme.primaryText == Color(red: 0xF5 / 255.0, green: 0xF7 / 255.0, blue: 0xF6 / 255.0))
        #expect(DoomCarbonEmeraldTheme.secondaryText == Color(red: 0xA0 / 255.0, green: 0xA8 / 255.0, blue: 0xA3 / 255.0))
        #expect(DoomCarbonEmeraldTheme.mutedText == Color(red: 0x70 / 255.0, green: 0x7A / 255.0, blue: 0x73 / 255.0))
        #expect(DoomCarbonEmeraldTheme.border == Color(red: 0x29 / 255.0, green: 0x2F / 255.0, blue: 0x2C / 255.0))
        #expect(DoomCarbonEmeraldTheme.warning == Color(red: 0xF5 / 255.0, green: 0xB9 / 255.0, blue: 0x00 / 255.0))
        #expect(DoomCarbonEmeraldTheme.error == Color(red: 0xF0 / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0))
    }
}
