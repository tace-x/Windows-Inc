import Foundation

public protocol ProviderCredentialStoring: CredentialStoring {
    func hasAPIKey(for provider: ProviderID) async throws(CredentialStoreError) -> Bool
    func readAPIKey(for provider: ProviderID) async throws(CredentialStoreError) -> APIKey?
    func saveAPIKey(_ key: APIKey, for provider: ProviderID) async throws(CredentialStoreError)
    func deleteAPIKey(for provider: ProviderID) async throws(CredentialStoreError)
}

extension ProviderCredentialStoring {
    public func hasAPIKey() async throws(CredentialStoreError) -> Bool {
        try await hasAPIKey(for: .gemini)
    }

    public func readAPIKey() async throws(CredentialStoreError) -> APIKey? {
        try await readAPIKey(for: .gemini)
    }

    public func saveAPIKey(_ key: APIKey) async throws(CredentialStoreError) {
        try await saveAPIKey(key, for: .gemini)
    }

    public func deleteAPIKey() async throws(CredentialStoreError) {
        try await deleteAPIKey(for: .gemini)
    }
}

