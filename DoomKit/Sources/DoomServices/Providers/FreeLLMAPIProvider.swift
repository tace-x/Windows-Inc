import Foundation
import DoomCore

public final class FreeLLMAPIProvider: AIProvider, Sendable {
    public let id: ProviderID = .freeLLMAPI
    public let displayName: String = "FreeLLMAPI"
    public let defaultBaseURL: URL = ProviderID.freeLLMAPI.defaultBaseURL

    private let client: OpenAICompatibleClient

    public static let fallbackModels: [ProviderModel] = [
        ProviderModel(id: "auto", displayName: "Automatic Routing (auto)", providerID: .freeLLMAPI),
        ProviderModel(id: "gpt-4o", displayName: "GPT-4o", providerID: .freeLLMAPI),
        ProviderModel(id: "claude-3-5-sonnet", displayName: "Claude 3.5 Sonnet", providerID: .freeLLMAPI),
        ProviderModel(id: "gemini-1.5-pro", displayName: "Gemini 1.5 Pro", providerID: .freeLLMAPI),
        ProviderModel(id: "deepseek-chat", displayName: "DeepSeek Chat", providerID: .freeLLMAPI)
    ]

    public init(client: OpenAICompatibleClient = OpenAICompatibleClient()) {
        self.client = client
    }

    public func fetchAvailableModels(
        apiKey: APIKey,
        baseURL: URL?
    ) async throws(GenerationError) -> [ProviderModel] {
        let url = baseURL ?? defaultBaseURL
        do {
            var fetched = try await client.fetchModels(baseURL: url, apiKey: apiKey, providerID: .freeLLMAPI)
            // Ensure 'auto' routing model is present and at the top
            if !fetched.contains(where: { $0.id == "auto" }) {
                fetched.insert(
                    ProviderModel(id: "auto", displayName: "Automatic Routing (auto)", providerID: .freeLLMAPI),
                    at: 0
                )
            }
            return fetched
        } catch {
            return Self.fallbackModels
        }
    }

    public func executeRequest(
        _ request: GenerationRequest,
        apiKey: APIKey,
        baseURL: URL?,
        model: String
    ) async throws(GenerationError) -> GenerationResult {
        let url = baseURL ?? defaultBaseURL
        let result = try await client.executeChatCompletion(
            baseURL: url,
            apiKey: apiKey,
            model: model,
            systemInstruction: request.systemInstruction,
            userPrompt: request.text.value,
            maxTokens: request.maxOutputTokens,
            temperature: request.temperature
        )

        return GenerationResult(
            text: result.text,
            isTruncated: result.isTruncated,
            usage: result.usage,
            providerID: .freeLLMAPI,
            requestedModel: model,
            actualServingModel: result.actualServingModel ?? model,
            durationSeconds: result.durationSeconds
        )
    }

    public func testConnection(
        apiKey: APIKey,
        baseURL: URL?,
        model: String?
    ) async -> (status: ProviderConnectionStatus, message: String) {
        let url = baseURL ?? defaultBaseURL
        let targetModel = model?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? model! : id.defaultModelID

        do {
            let result = try await client.executeChatCompletion(
                baseURL: url,
                apiKey: apiKey,
                model: targetModel,
                systemInstruction: "Ping",
                userPrompt: "ping",
                maxTokens: 5,
                temperature: 0.0
            )

            if !result.text.isEmpty {
                let via = result.actualServingModel.map { " (routed via \($0))" } ?? ""
                return (.connected, "Connection successful to FreeLLMAPI\(via).")
            } else {
                return (.serviceUnavailable, "FreeLLMAPI returned an empty response.")
            }
        } catch let err {
            return mapError(err, baseURL: url)
        }
    }

    private func mapError(_ error: GenerationError, baseURL: URL) -> (ProviderConnectionStatus, String) {
        switch error {
        case .offline:
            return (.networkUnavailable, "FreeLLMAPI gateway unreachable at \(baseURL.absoluteString). Is the app running?")
        case .timedOut:
            return (.networkUnavailable, "Connection to FreeLLMAPI timed out.")
        case .invalidAPIKey:
            return (.authenticationFailed, "Unified FreeLLMAPI API key is invalid.")
        case .permissionDenied:
            return (.authenticationFailed, "Permission denied by FreeLLMAPI.")
        case .rateLimited:
            return (.rateLimited, "Rate limit reached on FreeLLMAPI upstream provider.")
        case .quotaExceeded:
            return (.rateLimited, "Quota exceeded on FreeLLMAPI.")
        case .modelNotFound:
            return (.invalidConfiguration, "Selected model not supported by FreeLLMAPI.")
        case .server(let status, _, let msg):
            return (.serviceUnavailable, "FreeLLMAPI gateway error (\(status)): \(msg ?? "service unavailable")")
        default:
            return (.unknownError, "FreeLLMAPI error: \(error)")
        }
    }
}

