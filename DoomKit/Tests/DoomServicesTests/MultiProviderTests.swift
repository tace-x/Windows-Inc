import Testing
import Foundation
@testable import DoomCore
@testable import DoomServices

private final class MultiProviderMockURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var requestHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            let res = HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: res, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data())
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private func makeTestSession() -> URLSession {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MultiProviderMockURLProtocol.self]
    return URLSession(configuration: config)
}

private func makeSampleRequest(text: String = "Explain Swift actors") -> GenerationRequest {
    let selectedText = SelectedText(
        value: text,
        characterCount: text.count,
        source: SourceApplication(localizedName: "Xcode", bundleIdentifier: "com.apple.dt.Xcode"),
        method: .accessibility
    )
    return GenerationRequest.make(text: selectedText)
}

private final class MemoryKeychainRawProvider: KeychainRawProviding, @unchecked Sendable {
    var storedData: [String: Data] = [:]

    func key(service: String?, account: String?) -> String {
        "\(service ?? ""):\(account ?? "")"
    }

    func itemCopyMatching(_ query: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
        let dict = query as? [CFString: Any] ?? [:]
        let svc = dict[kSecAttrService] as? String
        let acc = dict[kSecAttrAccount] as? String
        let lookupKey = key(service: svc, account: acc)

        guard let data = storedData[lookupKey] else {
            return errSecItemNotFound
        }

        if let returnAttrs = dict[kSecReturnAttributes] as? Bool, returnAttrs {
            let attrs: [CFString: Any] = [
                kSecAttrService: (svc ?? "") as CFString,
                kSecAttrAccount: (acc ?? "") as CFString
            ]
            result?.pointee = attrs as CFTypeRef
            return errSecSuccess
        }

        if let returnData = dict[kSecReturnData] as? Bool, returnData {
            result?.pointee = data as CFTypeRef
            return errSecSuccess
        }

        return errSecSuccess
    }

    func itemAdd(_ attributes: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
        let dict = attributes as? [CFString: Any] ?? [:]
        let svc = dict[kSecAttrService] as? String
        let acc = dict[kSecAttrAccount] as? String
        let lookupKey = key(service: svc, account: acc)

        if storedData[lookupKey] != nil {
            return errSecDuplicateItem
        }
        if let data = dict[kSecValueData] as? Data {
            storedData[lookupKey] = data
        }
        return errSecSuccess
    }

    func itemUpdate(_ query: CFDictionary, _ attributesToUpdate: CFDictionary) -> OSStatus {
        let queryDict = query as? [CFString: Any] ?? [:]
        let updateDict = attributesToUpdate as? [CFString: Any] ?? [:]
        let svc = queryDict[kSecAttrService] as? String
        let acc = queryDict[kSecAttrAccount] as? String
        let lookupKey = key(service: svc, account: acc)

        guard storedData[lookupKey] != nil else {
            return errSecItemNotFound
        }
        if let data = updateDict[kSecValueData] as? Data {
            storedData[lookupKey] = data
        }
        return errSecSuccess
    }

    func itemDelete(_ query: CFDictionary) -> OSStatus {
        let dict = query as? [CFString: Any] ?? [:]
        let svc = dict[kSecAttrService] as? String
        let acc = dict[kSecAttrAccount] as? String
        let lookupKey = key(service: svc, account: acc)

        guard storedData[lookupKey] != nil else {
            return errSecItemNotFound
        }
        storedData.removeValue(forKey: lookupKey)
        return errSecSuccess
    }
}

private final class MemoryPreferences: PreferencesStoring, @unchecked Sendable {
    var privacyNoticeAcknowledgedVersion: Int = 0
    var copyFallbackEnabled: Bool = false
    var modelIDOverride: String? = nil
    var activeProviderID: ProviderID = .gemini
    private var configs: [ProviderID: ProviderConfiguration] = [:]

    func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        configs[providerID] ?? ProviderConfiguration.defaultConfiguration(for: providerID)
    }

    func saveProviderConfiguration(_ configuration: ProviderConfiguration) {
        configs[configuration.providerID] = configuration
    }
}

@Suite("Multi-Provider Tests", .serialized)
struct MultiProviderTests {

    // MARK: - GroqProvider Tests

    @Test("GroqProvider executes chat completion successfully")
    func testGroqExecutionSuccess() async throws {
        let session = makeTestSession()
        let openAIClient = OpenAICompatibleClient(session: session)
        let provider = GroqProvider(client: openAIClient)

        let jsonResponse = """
        {
            "id": "chatcmpl-123",
            "model": "llama-3.3-70b-versatile",
            "choices": [
                {
                    "index": 0,
                    "message": {
                        "role": "assistant",
                        "content": "Actors in Swift protect mutable state from data races."
                    },
                    "finish_reason": "stop"
                }
            ],
            "usage": {
                "prompt_tokens": 15,
                "completion_tokens": 12,
                "total_tokens": 27
            }
        }
        """

        MultiProviderMockURLProtocol.requestHandler = { req in
            #expect(req.url?.absoluteString == "https://api.groq.com/openai/v1/chat/completions")
            #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer gsk_test1234567890abcdef")
            let response = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, jsonResponse.data(using: .utf8)!)
        }

        let key = APIKey(validating: "gsk_test1234567890abcdef", minLength: 10)!
        let request = makeSampleRequest()
        let result = try await provider.executeRequest(request, apiKey: key, baseURL: nil, model: "llama-3.3-70b-versatile")

        #expect(result.text == "Actors in Swift protect mutable state from data races.")
        #expect(result.providerID == .groq)
        #expect(result.actualServingModel == "llama-3.3-70b-versatile")
        #expect(!result.isTruncated)
    }

    @Test("GroqProvider testConnection succeeds on valid response")
    func testGroqConnectionTestSuccess() async {
        let session = makeTestSession()
        let openAIClient = OpenAICompatibleClient(session: session)
        let provider = GroqProvider(client: openAIClient)

        let jsonResponse = """
        {
            "choices": [
                {
                    "message": {
                        "role": "assistant",
                        "content": "pong"
                    }
                }
            ]
        }
        """

        MultiProviderMockURLProtocol.requestHandler = { req in
            let response = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, jsonResponse.data(using: .utf8)!)
        }

        let key = APIKey(validating: "gsk_test1234567890abcdef", minLength: 10)!
        let (status, message) = await provider.testConnection(apiKey: key, baseURL: nil, model: "llama-3.3-70b-versatile")

        #expect(status == .connected)
        #expect(message.contains("successful"))
    }

    @Test("GroqProvider testConnection maps 401 to authenticationFailed")
    func testGroqAuthFailure() async {
        let session = makeTestSession()
        let openAIClient = OpenAICompatibleClient(session: session)
        let provider = GroqProvider(client: openAIClient)

        let errResponse = """
        {
            "error": {
                "message": "Invalid API key provided",
                "type": "invalid_request_error",
                "code": "invalid_api_key"
            }
        }
        """

        MultiProviderMockURLProtocol.requestHandler = { req in
            let response = HTTPURLResponse(url: req.url!, statusCode: 401, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, errResponse.data(using: .utf8)!)
        }

        let key = APIKey(validating: "gsk_test1234567890abcdef", minLength: 10)!
        let (status, message) = await provider.testConnection(apiKey: key, baseURL: nil, model: "llama-3.3-70b-versatile")

        #expect(status == .authenticationFailed)
        #expect(message.lowercased().contains("invalid") || message.lowercased().contains("auth"))
    }

    @Test("GroqProvider fetchAvailableModels discovers models from /models")
    func testGroqModelDiscovery() async throws {
        let session = makeTestSession()
        let openAIClient = OpenAICompatibleClient(session: session)
        let provider = GroqProvider(client: openAIClient)

        let jsonResponse = """
        {
            "data": [
                {"id": "llama-3.3-70b-versatile"},
                {"id": "llama-3.1-8b-instant"},
                {"id": "whisper-large-v3"}
            ]
        }
        """

        MultiProviderMockURLProtocol.requestHandler = { req in
            #expect(req.url?.absoluteString == "https://api.groq.com/openai/v1/models")
            let response = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, jsonResponse.data(using: .utf8)!)
        }

        let key = APIKey(validating: "gsk_test1234567890abcdef", minLength: 10)!
        let models = try await provider.fetchAvailableModels(apiKey: key, baseURL: nil)

        // Should include discovered chat models, filtering out whisper
        #expect(models.contains(where: { $0.id == "llama-3.3-70b-versatile" }))
        #expect(models.contains(where: { $0.id == "llama-3.1-8b-instant" }))
        #expect(!models.contains(where: { $0.id == "whisper-large-v3" }))
    }

    // MARK: - FreeLLMAPIProvider Tests

    @Test("FreeLLMAPIProvider executes chat completion with custom baseURL and routed headers")
    func testFreeLLMAPIExecutionSuccess() async throws {
        let session = makeTestSession()
        let openAIClient = OpenAICompatibleClient(session: session)
        let provider = FreeLLMAPIProvider(client: openAIClient)

        let jsonResponse = """
        {
            "id": "gateway-456",
            "model": "deepseek-coder",
            "choices": [
                {
                    "message": {
                        "role": "assistant",
                        "content": "FreeLLMAPI routed answer."
                    }
                }
            ]
        }
        """

        MultiProviderMockURLProtocol.requestHandler = { req in
            #expect(req.url?.absoluteString == "http://127.0.0.1:8080/v1/chat/completions")
            let headers = [
                "Content-Type": "application/json",
                "X-Routed-Via": "deepseek-cluster-3"
            ]
            let response = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: headers)!
            return (response, jsonResponse.data(using: .utf8)!)
        }

        let customURL = URL(string: "http://127.0.0.1:8080/v1")!
        let key = APIKey(validating: "sk-optional-key", minLength: 1)!
        let request = makeSampleRequest()
        let result = try await provider.executeRequest(request, apiKey: key, baseURL: customURL, model: "auto")

        #expect(result.text == "FreeLLMAPI routed answer.")
        #expect(result.providerID == .freeLLMAPI)
        #expect(result.actualServingModel == "deepseek-cluster-3")
    }

    // MARK: - MultiProviderManager Tests

    @Test("MultiProviderManager routes to active provider based on preferences")
    func testMultiProviderManagerRouting() async throws {
        let session = makeTestSession()
        let openAIClient = OpenAICompatibleClient(session: session)
        let groq = GroqProvider(client: openAIClient)

        let rawProvider = MemoryKeychainRawProvider()
        let keyStore = KeychainCredentialStore(service: "com.test.doom", provider: rawProvider)
        let groqKey = APIKey(validating: "gsk_test1234567890abcdef", minLength: 10)!
        try await keyStore.saveAPIKey(groqKey, for: .groq)

        let prefs = MemoryPreferences()
        prefs.activeProviderID = .groq

        let manager = MultiProviderManager(
            groqProvider: groq,
            credentials: keyStore,
            preferences: prefs
        )

        let jsonResponse = """
        {
            "choices": [
                {
                    "message": {
                        "role": "assistant",
                        "content": "Groq active provider response."
                    }
                }
            ]
        }
        """

        MultiProviderMockURLProtocol.requestHandler = { req in
            #expect(req.url?.absoluteString.contains("api.groq.com") == true)
            let response = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, jsonResponse.data(using: .utf8)!)
        }

        let dummyKey = APIKey(validating: "dummy-key-for-call", minLength: 1)!
        let request = makeSampleRequest()
        let result = try await manager.respond(to: request, apiKey: dummyKey)

        #expect(result.text == "Groq active provider response.")
        #expect(result.providerID == .groq)

        // Verify configuration timestamp was updated
        let updatedConfig = prefs.providerConfiguration(for: .groq)
        #expect(updatedConfig.lastConnectedAt != nil)
        #expect(updatedConfig.lastErrorCategory == nil)
    }

    // MARK: - Keychain Multi-Provider Isolation Tests

    @Test("KeychainCredentialStore maintains independent keys per provider without collision")
    func testKeychainPerProviderIsolation() async throws {
        let rawProvider = MemoryKeychainRawProvider()
        let keyStore = KeychainCredentialStore(service: "com.test.doom", provider: rawProvider)

        let geminiKey = APIKey(validating: "AIzaSyGeminiKey12345678901234567890123", minLength: 20)!
        let groqKey = APIKey(validating: "gsk_GroqSecretKey1234567890abcdef", minLength: 10)!
        let freeKey = APIKey(validating: "free-llm-token-abc", minLength: 1)!

        // Save keys for all three providers
        try await keyStore.saveAPIKey(geminiKey, for: .gemini)
        try await keyStore.saveAPIKey(groqKey, for: .groq)
        try await keyStore.saveAPIKey(freeKey, for: .freeLLMAPI)

        // Verify all three are present
        #expect(try await keyStore.hasAPIKey(for: .gemini))
        #expect(try await keyStore.hasAPIKey(for: .groq))
        #expect(try await keyStore.hasAPIKey(for: .freeLLMAPI))

        // Read and verify values
        let readGemini = try await keyStore.readAPIKey(for: .gemini)
        let readGroq = try await keyStore.readAPIKey(for: .groq)
        let readFree = try await keyStore.readAPIKey(for: .freeLLMAPI)

        #expect(readGemini == geminiKey)
        #expect(readGroq == groqKey)
        #expect(readFree == freeKey)

        // Delete Groq key and verify Gemini and FreeLLMAPI are unaffected
        try await keyStore.deleteAPIKey(for: .groq)
        #expect(try await keyStore.hasAPIKey(for: .gemini))
        #expect(try await !keyStore.hasAPIKey(for: .groq))
        #expect(try await keyStore.hasAPIKey(for: .freeLLMAPI))

        // Delete Gemini key and verify FreeLLMAPI remains
        try await keyStore.deleteAPIKey(for: .gemini)
        #expect(try await !keyStore.hasAPIKey(for: .gemini))
        #expect(try await keyStore.hasAPIKey(for: .freeLLMAPI))
    }
}
