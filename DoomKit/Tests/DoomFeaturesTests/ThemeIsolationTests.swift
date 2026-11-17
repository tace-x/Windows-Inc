import Testing
import Foundation
import SwiftUI
import DoomCore
@testable import DoomFeatures

@MainActor
struct ThemeIsolationTests {

    final class MockPreferences: PreferencesStoring, @unchecked Sendable {
        var privacyNoticeAcknowledgedVersion: Int = 0
        var copyFallbackEnabled: Bool = false
        var modelIDOverride: String? = nil
        var appTheme: AppTheme = .dark
        var panelTheme: AppTheme = .dark
        var restorePanelLayout: Bool = true
        var lastPanelOrigin: PanelPoint? = nil
        var lastDoomPanelSize: PanelSize? = nil
        var lastGeminiPanelSize: PanelSize? = nil
    }

    final class MockPermissionChecker: PermissionChecking, @unchecked Sendable {
        func accessibilityState() -> PermissionState { .granted }
        func isAccessibilityGranted() -> Bool { true }
        func requestAccessibility() {}
        func openAccessibilitySettings() {}
    }

    private func makeModel(preferences: MockPreferences) -> (MainWindowModel, () -> AppTheme?) {
        var notifiedTheme: AppTheme? = nil
        let deps = MainWindowModel.Dependencies(
            permissions: MockPermissionChecker(),
            preferences: preferences,
            hasAPIKeyProvider: { true },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            setThemeAction: { theme in
                notifiedTheme = theme
            }
        )
        let context = AppContext.make(
            infoDictionary: [
                "CFBundleDisplayName": "DOOM",
                "CFBundleIdentifier": "com.test.doom",
                "CFBundleShortVersionString": "1.0",
                "CFBundleVersion": "1"
            ],
            arguments: ["DOOM"]
        )
        let model = MainWindowModel(context: context, dependencies: deps)
        return (model, { notifiedTheme })
    }

    @Test("Strict theme isolation: panelTheme updates independently and notifies floating panel")
    func strictThemeIsolation() {
        let prefs = MockPreferences()
        let (model, getNotifiedTheme) = makeModel(preferences: prefs)

        #expect(model.panelTheme == .dark)
        #expect(prefs.panelTheme == .dark)

        // Switch floating panel to light mode
        model.setPanelTheme(.light)
        #expect(model.panelTheme == .light)
        #expect(prefs.panelTheme == .light)
        #expect(getNotifiedTheme() == .light)

        // Switch floating panel back to dark mode
        model.setPanelTheme(.dark)
        #expect(model.panelTheme == .dark)
        #expect(prefs.panelTheme == .dark)
        #expect(getNotifiedTheme() == .dark)
    }

    @Test("PanelController setTheme isolates appearance changes without polluting DoomTheme.currentTheme")
    func panelControllerIsolation() {
        let initialGlobalTheme = DoomTheme.currentTheme

        let controller = PanelController()
        #expect(controller.currentTheme == .dark)

        controller.setTheme(.light)
        #expect(controller.currentTheme == .light)
        // DoomTheme.currentTheme must NOT be mutated by panel theme changes
        #expect(DoomTheme.currentTheme == initialGlobalTheme)

        controller.setTheme(.dark)
        #expect(controller.currentTheme == .dark)
        #expect(DoomTheme.currentTheme == initialGlobalTheme)
    }

    @Test("Waveform visualizer and metrics grid instantiate cleanly")
    func dashboardComponentsInitialization() {
        let prefs = MockPreferences()
        let (model, _) = makeModel(preferences: prefs)

        let heroWaveform = EmeraldWaveformView(height: 120, baselineRatio: 0.52, amplitudeScale: 1.0, waveCount: 4)
        #expect(heroWaveform.height == 120)
        #expect(heroWaveform.waveCount == 4)

        let activityWaveform = EmeraldWaveformView(height: 55, baselineRatio: 0.75, amplitudeScale: 0.8, waveCount: 3)
        #expect(activityWaveform.height == 55)
        #expect(activityWaveform.waveCount == 3)

        let kpiCard = HolographicKpiCard(
            title: "Configured Providers",
            value: "3 / 3",
            subtitle: "Ready in Keychain",
            icon: "key.fill",
            accentColor: DoomCarbonEmeraldTheme.primaryEmerald
        )
        #expect(kpiCard.title == "Configured Providers")
        #expect(kpiCard.value == "3 / 3")

        let pipeline = ProviderPriorityPipelineView(model: model)
        #expect(pipeline.model.activeProviderID == .gemini)
    }
}
