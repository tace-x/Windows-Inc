import Testing
import Foundation
import DoomCore
@testable import DoomServices

@Suite("Legacy Identity Migration Tests")
struct LegacyIdentityMigratorTests {

    private final class MockCredentialStore: ProviderCredentialStoring, @unchecked Sendable {
        var keys: [ProviderID: APIKey] = [:]
        var blockedReadProviders: Set<ProviderID> = []

        func hasAPIKey(for provider: ProviderID) async throws(CredentialStoreError) -> Bool {
            keys[provider] != nil
        }

        func readAPIKey(for provider: ProviderID) async throws(CredentialStoreError) -> APIKey? {
            if blockedReadProviders.contains(provider) {
                throw CredentialStoreError.accessDenied
            }
            return keys[provider]
        }

        func saveAPIKey(_ key: APIKey, for provider: ProviderID) async throws(CredentialStoreError) {
            keys[provider] = key
        }

        func deleteAPIKey(for provider: ProviderID) async throws(CredentialStoreError) {
            keys[provider] = nil
        }
    }

    @MainActor
    @Test("Migrates preferences non-destructively once without overwriting existing target settings")
    func testUserDefaultsMigration() {
        let legacySuite = "test.legacy.doom.\(UUID().uuidString)"
        let targetSuite = "test.target.windowinc.\(UUID().uuidString)"
        defer {
            UserDefaults.standard.removePersistentDomain(forName: legacySuite)
            UserDefaults.standard.removePersistentDomain(forName: targetSuite)
        }

        let legacy = UserDefaults(suiteName: legacySuite)!
        let target = UserDefaults(suiteName: targetSuite)!

        legacy.set("GEMINI", forKey: "activePanelMode")
        legacy.set("groq", forKey: "activeProviderID")
        legacy.set(true, forKey: "copyFallbackEnabled")
        legacy.set("cleanText", forKey: "smartPasteMode")
        legacy.set(Data([1, 2, 3]), forKey: "providerConfig_gemini")
        legacy.set("shouldBeIgnoredAppleInternal", forKey: "NSWindow Frame Ignored")

        // Pre-existing value on target must not be clobbered
        target.set("Light", forKey: "panelTheme")
        legacy.set("Dark", forKey: "panelTheme")

        let count = LegacyIdentityMigrator.migrateUserDefaultsIfNeeded(
            legacySuiteName: legacySuite,
            targetDefaults: target
        )
        #expect(count == 5)
        #expect(target.string(forKey: "activePanelMode") == "GEMINI")
        #expect(target.string(forKey: "activeProviderID") == "groq")
        #expect(target.bool(forKey: "copyFallbackEnabled") == true)
        #expect(target.string(forKey: "smartPasteMode") == "cleanText")
        #expect(target.string(forKey: "panelTheme") == "Light")
        #expect(target.object(forKey: "NSWindow Frame Ignored") == nil)
        // Legacy domain untouched
        #expect(legacy.string(forKey: "activePanelMode") == "GEMINI")

        // Second invocation is idempotent
        let secondCount = LegacyIdentityMigrator.migrateUserDefaultsIfNeeded(
            legacySuiteName: legacySuite,
            targetDefaults: target
        )
        #expect(secondCount == 0)
    }

    @Test("Migrates readable Keychain credentials and isolates restricted ACL providers safely")
    func testKeychainCredentialMigration() async {
        let legacyStore = MockCredentialStore()
        let targetStore = MockCredentialStore()

        let geminiKey = APIKey(validating: String(repeating: "a", count: 32))!
        let groqKey = APIKey(validating: String(repeating: "b", count: 32))!
        legacyStore.keys[.gemini] = geminiKey
        legacyStore.keys[.groq] = groqKey
        legacyStore.blockedReadProviders.insert(.groq)

        let result = await LegacyIdentityMigrator.migrateKeychainCredentialsIfNeeded(
            legacyService: "com.tace.doom",
            targetService: "com.window.capture",
            legacyStoreOverride: legacyStore,
            targetStoreOverride: targetStore
        )

        #expect(result.migrated == [.gemini])
        #expect(result.restricted == [.groq])
        #expect(targetStore.keys[.gemini] == geminiKey)
        #expect(targetStore.keys[.groq] == nil)
        // Legacy item never deleted
        #expect(legacyStore.keys[.gemini] == geminiKey)
    }
}
