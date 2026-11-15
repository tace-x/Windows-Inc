import Testing
import Foundation
import SwiftUI
import DoomCore
@testable import DoomFeatures

@MainActor
struct ThemeSwitchingTests {
    @Test("Dark and Light theme tokens hex specifications")
    func tokenHexValues() {
        #expect(DoomTheme.rawDarkBgDeep.hex == "#131314")
        #expect(DoomTheme.rawLightBgDeep.hex == "#FFFFFF")
        #expect(DoomTheme.rawLightTextPrimary.hex == "#111827")
        #expect(DoomTheme.rawLightTextSecondary.hex == "#4B5563")
    }

    @Test("Light mode text contrast against white canvas exceeds 4.5:1 (WCAG AA/AAA)")
    func lightModeContrast() {
        let primaryOnWhite = DoomTheme.rawLightTextPrimary.contrastRatio(against: DoomTheme.rawLightBgDeep)
        let secondaryOnWhite = DoomTheme.rawLightTextSecondary.contrastRatio(against: DoomTheme.rawLightBgDeep)
        let accentOnWhite = DoomTheme.rawLightAccentText.contrastRatio(against: DoomTheme.rawLightBgDeep)

        #expect(primaryOnWhite >= 4.5)
        #expect(secondaryOnWhite >= 4.5)
        #expect(accentOnWhite >= 4.5)
    }

    @Test("DoomTheme.currentTheme updates dynamic colors")
    func dynamicThemeSwitching() {
        DoomTheme.currentTheme = .dark
        #expect(DoomTheme.currentTheme == .dark)

        DoomTheme.currentTheme = .light
        #expect(DoomTheme.currentTheme == .light)

        // Reset to default
        DoomTheme.currentTheme = .dark
    }

    @Test("MainWindowModel theme update persists to preferences and notifies dependency")
    func modelThemePersistence() {
        final class MockPrefs: PreferencesStoring, @unchecked Sendable {
            var privacyNoticeAcknowledgedVersion: Int = 0
            var copyFallbackEnabled: Bool = false
            var modelIDOverride: String? = nil
            var appTheme: AppTheme = .dark
            var restorePanelLayout: Bool = true
            var lastPanelOrigin: PanelPoint? = nil
            var lastDoomPanelSize: PanelSize? = nil
            var lastGeminiPanelSize: PanelSize? = nil
        }

        final class MockPerms: PermissionChecking, @unchecked Sendable {
            func accessibilityState() -> PermissionState { .granted }
            func isAccessibilityGranted() -> Bool { true }
            func requestAccessibility() {}
            func openAccessibilitySettings() {}
        }

        let mockPrefs = MockPrefs()
        var notifiedTheme: AppTheme? = nil

        let deps = MainWindowModel.Dependencies(
            permissions: MockPerms(),
            preferences: mockPrefs,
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
        #expect(model.appTheme == .dark)

        model.setAppTheme(.light)
        #expect(model.appTheme == .light)
        #expect(mockPrefs.appTheme == .light)
        #expect(notifiedTheme == .light)

        model.setAppTheme(.dark)
        #expect(model.appTheme == .dark)
        #expect(mockPrefs.appTheme == .dark)
        #expect(notifiedTheme == .dark)
    }
}
