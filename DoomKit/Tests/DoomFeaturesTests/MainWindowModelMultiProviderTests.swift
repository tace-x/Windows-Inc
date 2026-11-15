import Testing
import Foundation
import DoomCore
@testable import DoomFeatures

private func makeTestContext() -> AppContext {
    AppContext.make(
        infoDictionary: [
            "CFBundleDisplayName": "DOOM",
            "CFBundleIdentifier": "com.example.doom",
            "CFBundleShortVersionString": "0.1.0",
            "CFBundleVersion": "1"
        ],
        arguments: ["DOOM"]
    )
}

private final class TestMultiProviderPreferences: PreferencesStoring, @unchecked Sendable {
    var privacyNoticeAcknowledgedVersion: Int = 1
    var copyFallbackEnabled: Bool = false
    var modelIDOverride: String? = nil
    var activeProviderID: ProviderID = .gemini
    var providerPriority: [ProviderID] = ProviderID.defaultPriority
    var isFailoverEnabled: Bool = true
    var storedConfigs: [ProviderID: ProviderConfiguration] = [:]

    func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        storedConfigs[providerID] ?? ProviderConfiguration.defaultConfiguration(for: providerID)
    }

    func saveProviderConfiguration(_ configuration: ProviderConfiguration) {
        storedConfigs[configuration.providerID] = configuration
    }
}

@Suite("MainWindowModel Multi-Provider Tests")
struct MainWindowModelMultiProviderTests {

    @Test("Active provider switching updates activeProviderID and model state")
    @MainActor
    func testActiveProviderSwitching() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        actor StateTracker {
            var active: ProviderID = .gemini
            var keys: [ProviderID: Bool] = [.gemini: true, .groq: true, .freeLLMAPI: false]

            func setActive(_ id: ProviderID) { active = id }
            func getActive() -> ProviderID { active }
            func hasKey(_ id: ProviderID) -> Bool { keys[id] ?? false }
            func setKey(_ id: ProviderID, present: Bool) { keys[id] = present }
        }
        let tracker = StateTracker()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { await tracker.hasKey(.gemini) },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            providerKeyStatusProvider: { id in await tracker.hasKey(id) },
            setActiveProviderAction: { id in Task { await tracker.setActive(id) } },
            getActiveProviderAction: { prefs.activeProviderID }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        #expect(model.activeProviderID == ProviderID.gemini)
        #expect(model.hasAPIKey == true)

        // Switch to Groq
        model.setActiveProvider(.groq)
        #expect(model.activeProviderID == ProviderID.groq)
        #expect(model.hasAPIKey == true)

        // Switch to FreeLLMAPI (which has no key yet)
        model.setActiveProvider(.freeLLMAPI)
        #expect(model.activeProviderID == ProviderID.freeLLMAPI)
        #expect(model.hasAPIKey == false)
    }

    @Test("Per-provider API key save and removal updates provider card states")
    @MainActor
    func testPerProviderKeyLifecycle() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        actor KeyStore {
            var keys: [ProviderID: String] = [:]
            func save(key: String, for provider: ProviderID) { keys[provider] = key }
            func delete(for provider: ProviderID) { keys.removeValue(forKey: provider) }
            func has(provider: ProviderID) -> Bool { keys[provider] != nil }
        }
        let store = KeyStore()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { await store.has(provider: .gemini) },
            saveAPIKeyAction: { key in
                await store.save(key: key, for: .gemini)
                return .success(())
            },
            deleteAPIKeyAction: {
                await store.delete(for: .gemini)
                return true
            },
            providerKeyStatusProvider: { id in await store.has(provider: id) },
            saveProviderKeyAction: { key, id in
                await store.save(key: key, for: id)
                return .success(())
            },
            deleteProviderKeyAction: { id in
                await store.delete(for: id)
                return true
            }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        // Initially groq has no key
        #expect(model.providerStates[.groq]?.hasKey == false)

        // Save a key for Groq
        await model.saveAPIKey("gsk_valid_test_key_12345", for: .groq)
        #expect(model.providerStates[.groq]?.hasKey == true)
        #expect(model.providerStates[.groq]?.statusMessage == "Saved in Keychain")

        // Remove key for Groq
        await model.removeAPIKey(for: .groq)
        #expect(model.providerStates[.groq]?.hasKey == false)
    }

    @Test("Custom base URL for FreeLLMAPI persists to preferences")
    @MainActor
    func testCustomBaseURLPersistence() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { false },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            saveProviderConfigAction: { config in
                prefs.saveProviderConfiguration(config)
            },
            getProviderConfigAction: { id in
                prefs.providerConfiguration(for: id)
            }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        let customURL = "http://192.168.1.100:8000/v1"
        model.setCustomBaseURL(customURL, for: .freeLLMAPI)

        #expect(model.providerStates[.freeLLMAPI]?.config.customBaseURL == customURL)
        let saved = prefs.providerConfiguration(for: .freeLLMAPI)
        #expect(saved.customBaseURL == customURL)
        #expect(saved.effectiveBaseURL.absoluteString == customURL)
    }

    @Test("Model selection per provider updates configuration and preferences")
    @MainActor
    func testModelSelectionPerProvider() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { false },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            saveProviderConfigAction: { config in
                prefs.saveProviderConfiguration(config)
            },
            getProviderConfigAction: { id in
                prefs.providerConfiguration(for: id)
            }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        model.setSelectedModel("mixtral-8x7b-32768", for: .groq)
        #expect(model.providerStates[.groq]?.config.selectedModel == "mixtral-8x7b-32768")

        let saved = prefs.providerConfiguration(for: .groq)
        #expect(saved.selectedModel == "mixtral-8x7b-32768")
    }

    @Test("Provider enable and disable toggle persists")
    @MainActor
    func testProviderEnableToggle() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { false },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            saveProviderConfigAction: { config in
                prefs.saveProviderConfiguration(config)
            },
            getProviderConfigAction: { id in
                prefs.providerConfiguration(for: id)
            }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        #expect(model.providerStates[.groq]?.config.isEnabled == true)

        model.setProviderEnabled(false, for: .groq)
        #expect(model.providerStates[.groq]?.config.isEnabled == false)

        let saved = prefs.providerConfiguration(for: .groq)
        #expect(saved.isEnabled == false)
    }

    @Test("testConnection for a provider updates card status and statusMessage")
    @MainActor
    func testProviderConnectionTesting() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { true },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            providerKeyStatusProvider: { _ in true },
            testProviderConnectionAction: { provider in
                if provider == .groq {
                    return (.connected, "Groq connected (45ms)")
                } else {
                    return (.authenticationFailed, "Auth error")
                }
            }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        // Set state to hasKey so testConnection proceeds
        await model.testConnection(for: .groq)
        #expect(model.providerStates[.groq]?.connectionStatus == .connected)
        #expect(model.providerStates[.groq]?.statusMessage == "Groq connected (45ms)")

        await model.testConnection(for: .freeLLMAPI)
        #expect(model.providerStates[.freeLLMAPI]?.connectionStatus == .authenticationFailed)
        #expect(model.providerStates[.freeLLMAPI]?.statusMessage == "Auth error")
    }

    @Test("Priority reordering moves provider up/down and persists order")
    @MainActor
    func testPriorityReordering() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { true },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        #expect(model.providerPriority == [.gemini, .groq, .freeLLMAPI])

        // Move Groq (index 1) up to index 0
        model.moveProviderUp(.groq)
        #expect(model.providerPriority == [.groq, .gemini, .freeLLMAPI])
        #expect(prefs.providerPriority == [.groq, .gemini, .freeLLMAPI])

        // Move Groq down back to index 1
        model.moveProviderDown(.groq)
        #expect(model.providerPriority == [.gemini, .groq, .freeLLMAPI])
        #expect(prefs.providerPriority == [.gemini, .groq, .freeLLMAPI])
    }

    @Test("Automatic failover toggle persists to preferences")
    @MainActor
    func testFailoverToggle() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { true },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        #expect(model.isFailoverEnabled == true)

        model.setFailoverEnabled(false)
        #expect(model.isFailoverEnabled == false)
        #expect(prefs.isFailoverEnabled == false)

        model.setFailoverEnabled(true)
        #expect(model.isFailoverEnabled == true)
        #expect(prefs.isFailoverEnabled == true)
    }

    @Test("Minimum one enabled provider is enforced: cannot disable the last remaining provider")
    @MainActor
    func testMinimumOneEnabledProviderEnforced() async {
        let context = makeTestContext()
        let perms = FakePermissionChecker()
        let prefs = TestMultiProviderPreferences()

        let deps = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: { true },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            saveProviderConfigAction: { config in
                prefs.saveProviderConfiguration(config)
            },
            getProviderConfigAction: { id in
                prefs.providerConfiguration(for: id)
            }
        )

        let model = MainWindowModel(context: context, dependencies: deps)
        await model.refresh()

        // Disable Gemini and FreeLLMAPI
        model.setProviderEnabled(false, for: .gemini)
        model.setProviderEnabled(false, for: .freeLLMAPI)
        #expect(model.providerStates[.gemini]?.config.isEnabled == false)
        #expect(model.providerStates[.freeLLMAPI]?.config.isEnabled == false)
        #expect(model.providerStates[.groq]?.config.isEnabled == true)

        // Attempt to disable Groq (the last remaining enabled provider)
        model.setProviderEnabled(false, for: .groq)

        // Groq must remain enabled!
        #expect(model.providerStates[.groq]?.config.isEnabled == true)
    }
}
