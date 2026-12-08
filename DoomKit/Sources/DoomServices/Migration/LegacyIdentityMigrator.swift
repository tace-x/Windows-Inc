import Foundation
import DoomCore
import OSLog

private let migrationLogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "migration")

/// Non-sensitive summary of one-time identity migration from the legacy `com.tace.doom` domain.
public struct IdentityMigrationReport: Equatable, Sendable {
    public let migratedPreferenceKeysCount: Int
    public let migratedKeychainProviders: [ProviderID]
    public let restrictedKeychainProviders: [ProviderID]

    public init(
        migratedPreferenceKeysCount: Int,
        migratedKeychainProviders: [ProviderID],
        restrictedKeychainProviders: [ProviderID]
    ) {
        self.migratedPreferenceKeysCount = migratedPreferenceKeysCount
        self.migratedKeychainProviders = migratedKeychainProviders
        self.restrictedKeychainProviders = restrictedKeychainProviders
    }
}

/// Explicitly migrates preferences and Keychain credentials from the legacy bundle identity (`com.tace.doom`)
/// into `com.window.capture` without modifying or deleting legacy data or logging secret values.
public enum LegacyIdentityMigrator {
    public static let legacyBundleIdentifier = "com.tace.doom"
    static let migrationCompletionKey = "didMigrateFromLegacyDoomV1"

    private static let exactPreferenceKeys: [String] = [
        "privacyNoticeAcknowledgedVersion",
        "copyFallbackEnabled",
        "modelIDOverride",
        "activeProviderID",
        "providerPriorityOrder",
        "isFailoverEnabled",
        "activePanelMode",
        "isGeminiWebEnabled",
        "isAutonomousIntelligenceEnabled",
        "autonomousPlanLimits",
        "appTheme",
        "panelTheme",
        "restorePanelLayout",
        "lastPanelOrigin",
        "lastSharedPanelSize",
        "lastDoomPanelSize",
        "lastGeminiPanelSize",
        "panelOpacity",
        "smartPasteMode",
        "doom_operational_events_v1",
        "doom_routing_events_v1"
    ]

    private static let preferencePrefixes: [String] = [
        "providerConfig_"
    ]

    /// Copies app-owned preferences from the legacy `UserDefaults` domain to the active domain once,
    /// preserving any values already written under the new identity.
    @MainActor
    @discardableResult
    public static func migrateUserDefaultsIfNeeded(
        legacySuiteName: String = legacyBundleIdentifier,
        targetDefaults: UserDefaults = .standard
    ) -> Int {
        guard targetDefaults.bool(forKey: migrationCompletionKey) == false else {
            return 0
        }
        guard let legacyDefaults = UserDefaults(suiteName: legacySuiteName) else {
            targetDefaults.set(true, forKey: migrationCompletionKey)
            return 0
        }

        let legacyDict = legacyDefaults.dictionaryRepresentation()
        var migratedCount = 0

        for key in exactPreferenceKeys {
            if targetDefaults.object(forKey: key) == nil, let value = legacyDict[key] {
                targetDefaults.set(value, forKey: key)
                migratedCount += 1
            }
        }

        for (key, value) in legacyDict {
            guard preferencePrefixes.contains(where: { key.hasPrefix($0) }) else { continue }
            if targetDefaults.object(forKey: key) == nil {
                targetDefaults.set(value, forKey: key)
                migratedCount += 1
            }
        }

        targetDefaults.set(true, forKey: migrationCompletionKey)
        migrationLogger.notice("Migrated \(migratedCount) preference entries from legacy identity")
        return migratedCount
    }

    /// Migrates Keychain API keys from the legacy service identifier if readable by the new identity.
    /// Never logs secret values, never deletes legacy entries, and records ACL-restricted providers cleanly.
    public static func migrateKeychainCredentialsIfNeeded(
        legacyService: String = legacyBundleIdentifier,
        targetService: String,
        legacyStoreOverride: (any ProviderCredentialStoring)? = nil,
        targetStoreOverride: (any ProviderCredentialStoring)? = nil
    ) async -> (migrated: [ProviderID], restricted: [ProviderID]) {
        guard legacyService != targetService else { return ([], []) }

        let legacyStore = legacyStoreOverride ?? KeychainCredentialStore(service: legacyService)
        let targetStore = targetStoreOverride ?? KeychainCredentialStore(service: targetService)

        var migrated: [ProviderID] = []
        var restricted: [ProviderID] = []

        for provider in ProviderID.allCases {
            let targetAlreadyHasKey = (try? await targetStore.hasAPIKey(for: provider)) ?? false
            if targetAlreadyHasKey {
                continue
            }

            let legacyHasKey: Bool
            do {
                legacyHasKey = try await legacyStore.hasAPIKey(for: provider)
            } catch {
                restricted.append(provider)
                migrationLogger.notice("Legacy Keychain presence check restricted for provider \(provider.rawValue, privacy: .public)")
                continue
            }

            guard legacyHasKey else { continue }

            do {
                if let key = try await legacyStore.readAPIKey(for: provider) {
                    try await targetStore.saveAPIKey(key, for: provider)
                    migrated.append(provider)
                    migrationLogger.notice("Migrated Keychain credential for provider \(provider.rawValue, privacy: .public)")
                }
            } catch {
                restricted.append(provider)
                migrationLogger.notice("Cross-bundle Keychain read restricted for provider \(provider.rawValue, privacy: .public); manual re-entry may be needed")
            }
        }

        return (migrated, restricted)
    }
}
