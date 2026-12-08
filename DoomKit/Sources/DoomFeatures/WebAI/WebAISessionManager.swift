#if canImport(WebKit) && canImport(AppKit)
import WebKit
import Foundation
import DoomCore
import OSLog

private let sessionLogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "webai-session")

/// Manages strictly isolated, persistent `WKWebsiteDataStore` instances for each Web AI provider.
/// Never reads, extracts, exports, or inspects authentication cookies or credentials.
@MainActor
public final class WebAISessionManager {
    private var cachedStores: [WebAIProviderID: WKWebsiteDataStore] = [:]

    public init() {}

    /// Returns the persistent website data store dedicated to `providerID`.
    /// Gemini uses `.default()` to preserve any existing authenticated session;
    /// ChatGPT, Claude, and DeepSeek each use a dedicated persistent `forIdentifier` store.
    public func dataStore(for providerID: WebAIProviderID) -> WKWebsiteDataStore {
        if let existing = cachedStores[providerID] {
            return existing
        }

        let store: WKWebsiteDataStore
        if let identifier = providerID.persistentDataStoreIdentifier {
            store = WKWebsiteDataStore(forIdentifier: identifier)
        } else {
            store = WKWebsiteDataStore.default()
        }

        cachedStores[providerID] = store
        return store
    }

    /// Returns a human-readable storage isolation descriptor for diagnostics and verification.
    public func storageIsolationDescription(for providerID: WebAIProviderID) -> String {
        if let identifier = providerID.persistentDataStoreIdentifier {
            return "Persistent Store (\(identifier.uuidString))"
        }
        return "Default Persistent Store (Legacy Gemini Preserved)"
    }

    /// Clears all website data, cookies, and local storage exclusively for `providerID`.
    /// Other providers' sessions remain untouched.
    public func clearSession(for providerID: WebAIProviderID) async {
        sessionLogger.notice("Resetting isolated web session for \(providerID.rawValue, privacy: .public)")
        let store = dataStore(for: providerID)
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await store.dataRecords(ofTypes: types)
        if !records.isEmpty {
            await store.removeData(ofTypes: types, for: records)
        }
        await store.removeData(ofTypes: types, modifiedSince: .distantPast)
    }
}
#endif
