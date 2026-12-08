import Foundation
import DoomCore

public final class GeminiProvider: AIProvider, Sendable {
    public let id: ProviderID = .gemini
    public let displayName: String = "Google Gemini"
    public let defaultBaseURL: URL = GeminiConfiguration.endpoint

    public let client: GeminiClient

    public init(client: GeminiClient = GeminiClient()) {
        self.client = client
    }

    public func fetchAvailableModels(
        apiKey: APIKey,
        baseURL: URL?
    ) async throws(GenerationError) -> [ProviderModel] {
        // Return standard curated Gemini models
        return [
            ProviderModel(id: "gemini-3.5-flash", displayName: "Gemini 3.5 Flash (Default)", providerID: .gemini),
            ProviderModel(id: "gemini-3.0-flash", displayName: "Gemini 3.0 Flash", providerID: .gemini),
            ProviderModel(id: "gemini-2.5-flash", displayName: "Gemini 2.5 Flash", providerID: .gemini),
            ProviderModel(id: "gemini-2.5-pro", displayName: "Gemini 2.5 Pro", providerID: .gemini)
        ]
    }

    public func executeRequest(
        _ request: GenerationRequest,
        apiKey: APIKey,
        baseURL: URL?,
        model: String
    ) async throws(GenerationError) -> GenerationResult {
        let modelID = ModelID(validating: model) ?? ModelID.default
        let req = GenerationRequest(
            text: request.text,
            model: modelID,
            systemInstruction: request.systemInstruction,
            maxOutputTokens: request.maxOutputTokens,
            thinkingLevel: request.thinkingLevel,
            providerID: .gemini,
            temperature: request.temperature
        )
        let result = try await client.executeInteraction(request: req, apiKey: apiKey)
        return GenerationResult(
            text: result.text,
            isTruncated: result.isTruncated,
            usage: result.usage,
            providerID: .gemini,
            requestedModel: model,
            actualServingModel: model,
            durationSeconds: nil
        )
    }

    public func testConnection(
        apiKey: APIKey,
        baseURL: URL?,
        model: String?
    ) async -> (status: ProviderConnectionStatus, message: String) {
        let testModel = model.flatMap { ModelID(validating: $0) } ?? ModelID.default
        let pingText = SelectedText(
            value: "ping",
            characterCount: 4,
            source: SourceApplication(localizedName: BrandIdentity.appName, bundleIdentifier: nil),
            method: .accessibility
        )
        let pingReq = GenerationRequest(
            text: pingText,
            model: testModel,
            systemInstruction: "Respond with the word pong only.",
            maxOutputTokens: 10,
            thinkingLevel: .low,
            providerID: .gemini
        )

        do {
            let res = try await client.executeInteraction(request: pingReq, apiKey: apiKey)
            if !res.text.isEmpty {
                return (.connected, "Connection successful to Gemini.")
            } else {
                return (.serviceUnavailable, "Gemini returned empty response.")
            }
        } catch let err {
            return mapError(err)
        }
    }

    private func mapError(_ error: GenerationError) -> (ProviderConnectionStatus, String) {
        switch error {
        case .invalidAPIKey:
            return (.authenticationFailed, "API key is invalid.")
        case .rateLimited:
            return (.rateLimited, "Rate limit exceeded.")
        case .quotaExceeded:
            return (.rateLimited, "API quota exceeded.")
        case .permissionDenied:
            return (.authenticationFailed, "Permission denied for this account.")
        case .offline:
            return (.networkUnavailable, "Network offline or DNS failed.")
        case .timedOut:
            return (.networkUnavailable, "Connection timed out.")
        case .modelNotFound:
            return (.invalidConfiguration, "Requested model not found.")
        case .server(let status, _, let msg):
            return (.serviceUnavailable, "Server error \(status): \(msg ?? "unavailable")")
        default:
            return (.unknownError, "Error: \(error)")
        }
    }
}
