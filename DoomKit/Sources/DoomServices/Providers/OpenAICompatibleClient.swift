import Foundation
import DoomCore
import OSLog

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "openai-client")

private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        // SEC-10: Disallow all redirects to prevent credential leakage to unintended hosts
        completionHandler(nil)
    }
}

public final class OpenAICompatibleClient: Sendable {
    public static let maxResponseBodyBytes = 2 * 1024 * 1024 // 2 MB ceiling
    private let session: URLSession

    public init(session: URLSession? = nil) {
        if let session = session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.urlCache = nil
            config.httpCookieStorage = nil
            config.urlCredentialStorage = nil
            config.httpShouldSetCookies = false
            config.timeoutIntervalForRequest = 60.0
            config.timeoutIntervalForResource = 60.0
            config.waitsForConnectivity = false
            self.session = URLSession(configuration: config, delegate: NoRedirectDelegate(), delegateQueue: nil)
        }
    }

    public func executeChatCompletion(
        baseURL: URL,
        apiKey: APIKey,
        model: String,
        systemInstruction: String,
        userPrompt: String,
        maxTokens: Int = 4096,
        temperature: Double? = nil
    ) async throws(GenerationError) -> GenerationResult {
        let t0 = Date()

        if Task.isCancelled {
            throw GenerationError.cancelled
        }

        let endpoint = baseURL.appendingPathComponent("chat/completions")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey.accessKey())", forHTTPHeaderField: "Authorization")

        let wirePayload = OpenAIChatCompletionRequest(
            model: model,
            messages: [
                .init(role: "system", content: systemInstruction),
                .init(role: "user", content: userPrompt)
            ],
            max_tokens: maxTokens,
            temperature: temperature,
            stream: false
        )

        let bodyData: Data
        do {
            bodyData = try JSONEncoder().encode(wirePayload)
        } catch {
            throw GenerationError.badRequest(code: "encoding_failed")
        }
        request.httpBody = bodyData

        let (data, rawResponse) = try await performRequest(request, t0: t0)
        guard let http = rawResponse as? HTTPURLResponse else {
            throw GenerationError.transport(code: -1)
        }

        if data.count > Self.maxResponseBodyBytes {
            throw GenerationError.malformedResponse
        }

        if Task.isCancelled {
            throw GenerationError.cancelled
        }

        let actualServingModel = http.value(forHTTPHeaderField: "X-Routed-Via")
            ?? http.value(forHTTPHeaderField: "x-routed-via")
            ?? http.value(forHTTPHeaderField: "X-Model-Used")
            ?? http.value(forHTTPHeaderField: "x-model-used")
        let retryAfterSeconds = http.value(forHTTPHeaderField: "Retry-After").flatMap { Int($0) }
        let retryAfterDuration = retryAfterSeconds.map { Duration.seconds($0) }
        let duration = Date().timeIntervalSince(t0)

        if http.statusCode == 200 {
            do {
                let responseObj = try JSONDecoder().decode(OpenAIChatCompletionResponse.self, from: data)

                if let err = responseObj.error {
                    throw mapErrorStatus(http.statusCode, code: err.code, message: err.message, retryAfter: retryAfterDuration)
                }

                guard let choices = responseObj.choices, let firstChoice = choices.first else {
                    throw GenerationError.emptyResponse
                }

                guard let content = firstChoice.message?.content else {
                    throw GenerationError.emptyResponse
                }

                let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    throw GenerationError.emptyResponse
                }

                let isTruncated = (firstChoice.finish_reason == "length")
                let usage = responseObj.usage.map {
                    TokenUsage(
                        totalInputTokens: $0.prompt_tokens ?? 0,
                        totalOutputTokens: $0.completion_tokens ?? 0,
                        totalThoughtTokens: 0,
                        totalTokens: $0.total_tokens ?? 0
                    )
                }

                return GenerationResult(
                    text: trimmed,
                    isTruncated: isTruncated,
                    usage: usage,
                    requestedModel: model,
                    actualServingModel: actualServingModel ?? responseObj.model,
                    durationSeconds: duration
                )
            } catch let genErr as GenerationError {
                throw genErr
            } catch {
                throw GenerationError.malformedResponse
            }
        } else {
            let errorMsg = extractErrorMessage(from: data)
            throw mapErrorStatus(http.statusCode, code: nil, message: errorMsg, retryAfter: retryAfterDuration)
        }
    }

    public func fetchModels(
        baseURL: URL,
        apiKey: APIKey,
        providerID: ProviderID
    ) async throws(GenerationError) -> [ProviderModel] {
        let endpoint = baseURL.appendingPathComponent("models")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey.accessKey())", forHTTPHeaderField: "Authorization")

        let (data, rawResponse) = try await performRequest(request, t0: Date())
        guard let http = rawResponse as? HTTPURLResponse else {
            throw GenerationError.transport(code: -1)
        }

        guard http.statusCode == 200 else {
            throw mapErrorStatus(http.statusCode, code: nil, message: extractErrorMessage(from: data))
        }

        do {
            let response = try JSONDecoder().decode(OpenAIModelListResponse.self, from: data)
            let entries = response.data ?? []
            return entries.map { entry in
                ProviderModel(
                    id: entry.id,
                    displayName: entry.id,
                    providerID: providerID
                )
            }
        } catch {
            throw GenerationError.malformedResponse
        }
    }

    private func performRequest(_ request: URLRequest, t0: Date) async throws(GenerationError) -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch let urlError as URLError {
            switch urlError.code {
            case .cancelled:
                throw GenerationError.cancelled
            case .timedOut:
                throw GenerationError.timedOut
            case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost:
                throw GenerationError.offline
            default:
                throw GenerationError.transport(code: urlError.errorCode)
            }
        } catch {
            throw GenerationError.transport(code: -1)
        }
    }

    private func mapErrorStatus(_ statusCode: Int, code: String?, message: String?, retryAfter: Duration? = nil) -> GenerationError {
        switch statusCode {
        case 400:
            return .badRequest(code: code)
        case 401:
            return .invalidAPIKey
        case 402:
            return .paymentRequired
        case 403:
            return .permissionDenied
        case 404:
            return .modelNotFound
        case 429:
            return .rateLimited(retryAfter: retryAfter)
        case 500, 502, 503, 504:
            return .server(status: statusCode, code: code, message: message)
        default:
            return .server(status: statusCode, code: code, message: message)
        }
    }

    private func extractErrorMessage(from data: Data) -> String? {
        if let obj = try? JSONDecoder().decode(OpenAIChatCompletionResponse.self, from: data),
           let msg = obj.error?.message {
            return msg
        }
        if let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let err = dict["error"] as? [String: Any], let msg = err["message"] as? String {
                return msg
            }
            if let msg = dict["message"] as? String {
                return msg
            }
        }
        return nil
    }
}

// Wire structures for OpenAI-compatible APIs
private struct OpenAIChatCompletionRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }
    let model: String
    let messages: [Message]
    let max_tokens: Int?
    let temperature: Double?
    let stream: Bool
}

private struct OpenAIChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            let role: String?
            let content: String?
        }
        let index: Int?
        let message: Message?
        let finish_reason: String?
    }
    struct Usage: Decodable {
        let prompt_tokens: Int?
        let completion_tokens: Int?
        let total_tokens: Int?
    }
    struct ErrorPayload: Decodable {
        let message: String?
        let type: String?
        let code: String?
    }
    let id: String?
    let model: String?
    let choices: [Choice]?
    let usage: Usage?
    let error: ErrorPayload?
}

private struct OpenAIModelListResponse: Decodable {
    struct ModelEntry: Decodable {
        let id: String
        let owned_by: String?
    }
    let data: [ModelEntry]?
}
