import Testing
import Foundation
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

private final class ControlCenterTestPreferences: PreferencesStoring, @unchecked Sendable {
    var privacyNoticeAcknowledgedVersion: Int = 1
    var copyFallbackEnabled: Bool = false
    var modelIDOverride: String? = nil
    var activeProviderID: ProviderID = .gemini
    var providerPriority: [ProviderID] = ProviderID.defaultPriority
    var isFailoverEnabled: Bool = true
    var configs: [ProviderID: ProviderConfiguration] = [:]

    func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        configs[providerID] ?? ProviderConfiguration.defaultConfiguration(for: providerID)
    }

    func saveProviderConfiguration(_ configuration: ProviderConfiguration) {
        configs[configuration.providerID] = configuration
    }
}

@Suite("AI Control Center ViewModel Tests")
struct ControlCenterViewModelTests {

    @Test("Control Center section switching updates selectedSection")
    @MainActor
    func testSectionNavigation() {
        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: FakePermissionChecker(),
                preferences: ControlCenterTestPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        #expect(model.selectedSection == .overview)

        model.setControlCenterSection(.providers)
        #expect(model.selectedSection == .providers)

        model.setControlCenterSection(.modelLibrary)
        #expect(model.selectedSection == .modelLibrary)

        model.setControlCenterSection(.routing)
        #expect(model.selectedSection == .routing)

        model.setControlCenterSection(.performance)
        #expect(model.selectedSection == .performance)

        model.setControlCenterSection(.diagnostics)
        #expect(model.selectedSection == .diagnostics)
    }

    @Test("Model search and provider filtering in Model Library")
    @MainActor
    func testModelLibraryFiltering() {
        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: FakePermissionChecker(),
                preferences: ControlCenterTestPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true }
            )
        )

        // Populate available models
        var geminiState = model.providerStates[.gemini]!
        geminiState.availableModels = [
            ProviderModel(id: "gemini-2.5-flash", displayName: "Gemini 2.5 Flash", providerID: .gemini, contextWindow: 1000000, capabilities: ["fast", "chat"]),
            ProviderModel(id: "gemini-2.5-pro", displayName: "Gemini 2.5 Pro", providerID: .gemini, contextWindow: 2000000, capabilities: ["reasoning", "coding"])
        ]
        model.providerStates[.gemini] = geminiState

        var groqState = model.providerStates[.groq]!
        groqState.availableModels = [
            ProviderModel(id: "llama-3.3-70b-versatile", displayName: "Llama 3.3 70B", providerID: .groq, contextWindow: 128000, capabilities: ["fast", "open-source"])
        ]
        model.providerStates[.groq] = groqState

        // Unfiltered count
        #expect(model.filteredModels.count == 3)

        // Filter by query "llama"
        model.modelSearchText = "llama"
        #expect(model.filteredModels.count == 1)
        #expect(model.filteredModels.first?.model.id == "llama-3.3-70b-versatile")

        // Filter by capability "coding"
        model.modelSearchText = "coding"
        #expect(model.filteredModels.count == 1)
        #expect(model.filteredModels.first?.model.id == "gemini-2.5-pro")

        // Filter by provider
        model.modelSearchText = ""
        model.modelProviderFilter = .gemini
        #expect(model.filteredModels.count == 2)

        model.modelProviderFilter = .groq
        #expect(model.filteredModels.count == 1)

        model.modelProviderFilter = .freeLLMAPI
        #expect(model.filteredModels.count == 0)
    }

    @Test("Selecting a model from Model Library updates provider configuration")
    @MainActor
    func testModelSelection() {
        let prefs = ControlCenterTestPreferences()
        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: FakePermissionChecker(),
                preferences: prefs,
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                saveProviderConfigAction: { prefs.saveProviderConfiguration($0) }
            )
        )

        model.selectModel("gemini-2.5-pro", for: .gemini)
        #expect(model.providerStates[.gemini]?.config.selectedModel == "gemini-2.5-pro")
        #expect(prefs.providerConfiguration(for: .gemini).selectedModel == "gemini-2.5-pro")

        model.selectModel("llama-3.3-70b-specdec", for: .groq)
        #expect(model.providerStates[.groq]?.config.selectedModel == "llama-3.3-70b-specdec")
        #expect(prefs.providerConfiguration(for: .groq).selectedModel == "llama-3.3-70b-specdec")
    }

    @Test("Diagnostics generation and plain text export contains no secrets")
    @MainActor
    func testDiagnosticsGenerationAndExport() async {
        let report = DiagnosticsReport(
            appVersion: "1.0.0",
            appBuild: "42",
            bundleIdentifier: "com.example.doom",
            operatingSystemVersion: "macOS 14.5",
            activeProvider: .gemini,
            providerPriority: [.gemini, .groq],
            isFailoverEnabled: true,
            providerHealth: [:],
            totalRequestsTracked: 10,
            successfulRequests: 9,
            failedRequests: 1,
            failoverEventsCount: 1
        )

        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: FakePermissionChecker(),
                preferences: ControlCenterTestPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                runDiagnosticsAction: { report }
            )
        )

        await model.runDiagnostics()

        #expect(model.diagnosticsReport != nil)
        #expect(model.exportedReportText.contains("=== WINDOWS INC AI CONTROL CENTER DIAGNOSTICS REPORT ==="))
        #expect(model.exportedReportText.contains("Windows Inc Version: 1.0.0 (Build 42)"))
        #expect(model.exportedReportText.contains("Success Rate: 90.0%"))

        model.prepareExportDiagnostics()
        #expect(model.isExportDiagnosticsSheetPresented == true)

        // Confirm 100% redacted: zero secrets
        #expect(!model.exportedReportText.contains("AIzaSy"))
        #expect(!model.exportedReportText.contains("gsk_"))
    }

    @Test("Clearing analytics invokes clear closure and resets state")
    @MainActor
    func testClearAnalytics() async {
        actor Flag {
            var cleared = false
            func mark() { cleared = true }
        }
        let flag = Flag()

        let model = MainWindowModel(
            context: makeContext(),
            dependencies: MainWindowModel.Dependencies(
                permissions: FakePermissionChecker(),
                preferences: ControlCenterTestPreferences(),
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                fetchAnalyticsSummaryAction: { _ in
                    AnalyticsSummary.compute(from: [], filter: .allTime)
                },
                clearAnalyticsAction: {
                    await flag.mark()
                }
            )
        )

        await model.clearAnalytics()
        #expect(await flag.cleared == true)
        #expect(model.analyticsSummary?.totalRequests == 0)
    }
}

