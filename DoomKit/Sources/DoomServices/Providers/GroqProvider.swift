import Foundation
import DoomCore

public final class GroqProvider: AIProvider, Sendable {
    public let id: ProviderID = .groq
    public let displayName: String = "Groq"
    public let defaultBaseURL: URL = ProviderID.groq.defaultBaseURL

    private let client: OpenAICompatibleClient

    public static let fallbackModels: [ProviderModel] = [
        ProviderModel(id: "llama-3.3-70b-versatile", displayName: "Llama 3.3 70B Versatile (Default)", providerID: .groq),
        ProviderModel(id: "llama-3.1-8b-instant", displayName: "Llama 3.1 8B Instant (Fast)", providerID: .groq),
        ProviderModel(id: "mixtral-8x7b-32768", displayName: "Mixtral 8x7B (32k context)", providerID: .groq),
        ProviderModel(id: "gemma2-9b-it", displayName: "Gemma 2 9B IT", providerID: .groq),
        ProviderModel(id: "deepseek-r1-distill-llama-70b", displayName: "DeepSeek R1 Distill Llama 70B", providerID: .groq)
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
            let fetched = try await client.fetchModels(baseURL: url, apiKey: apiKey, providerID: .groq)
            // Filter to text chat models (exclude audio/whisper/embeddings if desirable, or sort)
            let chatModels = fetched.filter { model in
                !model.id.contains("whisper") && !model.id.contains("embedding")
            }
            if !chatModels.isEmpty {
                return chatModels
            }
            return Self.fallbackModels
        } catch {
            // Return fallback models on error so user can still select standard models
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
            providerID: .groq,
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
                systemInstruction: "You are a test ping bot.",
                userPrompt: "ping",
                maxTokens: 5,
                temperature: 0.0
            )

            if !result.text.isEmpty {
                return (.connected, "Connection successful to Groq (\(targetModel)).")
            } else {
                return (.serviceUnavailable, "Groq returned an empty response.")
            }
        } catch let err {
            return mapError(err)
        }
    }

    private func mapError(_ error: GenerationError) -> (ProviderConnectionStatus, String) {
        switch error {
        case .invalidAPIKey:
            return (.authenticationFailed, "Groq API key is invalid or expired.")
        case .rateLimited:
            return (.rateLimited, "Groq rate limit exceeded.")
        case .quotaExceeded:
            return (.rateLimited, "Groq quota limit reached.")
        case .permissionDenied:
            return (.authenticationFailed, "Access denied by Groq.")
        case .offline:
            return (.networkUnavailable, "Unable to reach Groq API. Check internet connection.")
        case .timedOut:
            return (.networkUnavailable, "Connection to Groq timed out.")
        case .modelNotFound:
            return (.invalidConfiguration, "Specified Groq model does not exist.")
        case .server(let status, _, let msg):
            return (.serviceUnavailable, "Groq service error (\(status)): \(msg ?? "unavailable")")
        default:
            return (.unknownError, "Groq error: \(error)")
        }
    }
}

