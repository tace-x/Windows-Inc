import Foundation

public protocol AIProvider: Sendable {
    var id: ProviderID { get }
    var displayName: String { get }
    var defaultBaseURL: URL { get }

    func fetchAvailableModels(
        apiKey: APIKey,
        baseURL: URL?
    ) async throws(GenerationError) -> [ProviderModel]

    func executeRequest(
        _ request: GenerationRequest,
        apiKey: APIKey,
        baseURL: URL?,
        model: String
    ) async throws(GenerationError) -> GenerationResult

    func testConnection(
        apiKey: APIKey,
        baseURL: URL?,
        model: String?
    ) async -> (status: ProviderConnectionStatus, message: String)
}

