import Testing
import Foundation
@testable import DoomCore
@testable import DoomServices

private final class CallTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var callCount: Int = 0
    private var calledHosts: [String] = []

    func record(host: String?) {
        lock.lock()
        defer { lock.unlock() }
        callCount += 1
        if let h = host {
            calledHosts.append(h)
        }
    }

    func getCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return callCount
    }

    func didCall(substring: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return calledHosts.contains { $0.contains(substring) }
    }
}

private final class FailoverMockURLProtocol: URLProtocol, @unchecked Sendable {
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

private func makeFailoverSession() -> URLSession {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [FailoverMockURLProtocol.self]
    return URLSession(configuration: config)
}

private func makeSampleRequest(text: String = "Explain failover routing") -> GenerationRequest {
    let selectedText = SelectedText(
        value: text,
        characterCount: text.count,
        source: SourceApplication(localizedName: "Xcode", bundleIdentifier: "com.apple.dt.Xcode"),
        method: .accessibility
    )
    return GenerationRequest.make(text: selectedText)
}

private final class FailoverMemoryKeychain: KeychainRawProviding, @unchecked Sendable {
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
        let data = dict[kSecValueData] as? Data
        let lookupKey = key(service: svc, account: acc)
        storedData[lookupKey] = data
        return errSecSuccess
    }

    func itemUpdate(_ query: CFDictionary, _ attributesToUpdate: CFDictionary) -> OSStatus {
        let dict = query as? [CFString: Any] ?? [:]
        let svc = dict[kSecAttrService] as? String
        let acc = dict[kSecAttrAccount] as? String
        let updateDict = attributesToUpdate as? [CFString: Any] ?? [:]
        let data = updateDict[kSecValueData] as? Data
        let lookupKey = key(service: svc, account: acc)
        storedData[lookupKey] = data
        return errSecSuccess
    }

    func itemDelete(_ query: CFDictionary) -> OSStatus {
        let dict = query as? [CFString: Any] ?? [:]
        let svc = dict[kSecAttrService] as? String
        let acc = dict[kSecAttrAccount] as? String
        let lookupKey = key(service: svc, account: acc)
        storedData.removeValue(forKey: lookupKey)
        return errSecSuccess
    }
}

private final class FailoverTestPreferences: PreferencesStoring, @unchecked Sendable {
    var privacyNoticeAcknowledgedVersion: Int = 1
    var copyFallbackEnabled: Bool = false
    var modelIDOverride: String? = nil
    var activeProviderID: ProviderID = .gemini
    var providerPriority: [ProviderID] = ProviderID.defaultPriority
    var isFailoverEnabled: Bool = true
    var storedConfigs: [ProviderID: ProviderConfiguration] = [:]

    func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        storedConfigs[providerID] ?? ProviderConfiguration.defaultConfiguration(for: providerID)
    }

    func saveProviderConfiguration(_ configuration: ProviderConfiguration) {
        storedConfigs[configuration.providerID] = configuration
    }
}

private func makeGeminiSuccessResponse(text: String) -> (HTTPURLResponse, Data) {
    let json = """
    {
        "id": "int-test-123",
        "status": "completed",
        "steps": [
            {
                "type": "model_output",
                "content": [
                    { "type": "text", "text": "\(text)" }
                ]
            }
        ],
        "usage": {
            "total_input_tokens": 20,
            "total_output_tokens": 50,
            "total_tokens": 70
        }
    }
    """
    let res = HTTPURLResponse(
        url: URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions")!,
        statusCode: 200,
        httpVersion: nil,
        headerFields: ["Content-Type": "application/json"]
    )!
    return (res, json.data(using: .utf8)!)
}

private func makeOpenAISuccessResponse(url: URL, text: String, model: String, routedVia: String? = nil) -> (HTTPURLResponse, Data) {
    let json = """
    {
        "id": "chatcmpl-test",
        "model": "\(model)",
        "choices": [
            {
                "index": 0,
                "message": {
                    "role": "assistant",
                    "content": "\(text)"
                },
                "finish_reason": "stop"
            }
        ],
        "usage": {
            "prompt_tokens": 15,
            "completion_tokens": 45,
            "total_tokens": 60
        }
    }
    """
    var headers = ["Content-Type": "application/json"]
    if let via = routedVia {
        headers["X-Routed-Via"] = via
    }
    let res = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: headers)!
    return (res, json.data(using: .utf8)!)
}

private func makeErrorResponse(url: URL, statusCode: Int, message: String) -> (HTTPURLResponse, Data) {
    let json = """
    {
        "error": {
            "message": "\(message)",
            "code": "\(statusCode)"
        }
    }
    """
    let res = HTTPURLResponse(
        url: url,
        statusCode: statusCode,
        httpVersion: nil,
        headerFields: ["Content-Type": "application/json"]
    )!
    return (res, json.data(using: .utf8)!)
}

@Suite("FailoverManager Tests", .serialized)
struct FailoverManagerTests {

    private func setupHarness() async -> (
        manager: FailoverManager,
        prefs: FailoverTestPreferences,
        credentials: KeychainCredentialStore,
        geminiKey: APIKey,
        groqKey: APIKey,
        freeLLMKey: APIKey
    ) {
        let mem = FailoverMemoryKeychain()
        let creds = KeychainCredentialStore(service: "com.example.doom", account: "test", provider: mem)
        let prefs = FailoverTestPreferences()

        let gKey = APIKey(validating: "AIzaSyTestGeminiKey1234567890abcdef")!
        let grKey = APIKey(validating: "gsk_testGroqKey1234567890abcdef12")!
        let fKey = APIKey(validating: "free-llm-api-key-test")!

        try! await creds.saveAPIKey(gKey, for: .gemini)
        try! await creds.saveAPIKey(grKey, for: .groq)
        try! await creds.saveAPIKey(fKey, for: .freeLLMAPI)

        let session = makeFailoverSession()
        let geminiClient = GeminiClient(session: session)
        let openAIClient = OpenAICompatibleClient(session: session)

        let geminiProvider = GeminiProvider(client: geminiClient)
        let groqProvider = GroqProvider(client: openAIClient)
        let freeLLMAPIProvider = FreeLLMAPIProvider(client: openAIClient)

        let manager = FailoverManager(
            geminiProvider: geminiProvider,
            groqProvider: groqProvider,
            freeLLMAPIProvider: freeLLMAPIProvider,
            credentials: creds,
            preferences: prefs
        )

        return (manager, prefs, creds, gKey, grKey, fKey)
    }

    @Test("Default priority happy path: primary Gemini succeeds without failover")
    func testPrimarySuccess() async throws {
        let (manager, _, _, geminiKey, _, _) = await setupHarness()

        FailoverMockURLProtocol.requestHandler = { req in
            guard req.url?.host?.contains("google") == true else {
                Issue.record("Unexpected host called: \(req.url?.absoluteString ?? "")")
                throw URLError(.badURL)
            }
            return makeGeminiSuccessResponse(text: "Gemini direct answer")
        }

        let request = makeSampleRequest()
        let result = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        #expect(result.text == "Gemini direct answer")
        #expect(result.providerID == .gemini)

        let health = manager.health(for: .gemini)
        #expect(health.consecutiveFailureCount == 0)
        #expect(health.connectionState == .connected)
        #expect(health.lastErrorCategory == nil)
    }

    @Test("Gemini HTTP 401 auth failure automatically falls over to Groq")
    func testAuthFailureFailover() async throws {
        let (manager, _, _, geminiKey, _, _) = await setupHarness()

        FailoverMockURLProtocol.requestHandler = { req in
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 401, message: "Invalid API Key")
            } else if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Groq fallback answer", model: "llama-3.3-70b-versatile")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        let result = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        #expect(result.text == "Groq fallback answer")
        #expect(result.providerID == .groq)
        #expect(result.actualServingModel == "llama-3.3-70b-versatile")

        let geminiHealth = manager.health(for: .gemini)
        #expect(geminiHealth.consecutiveFailureCount == 1)
        #expect(geminiHealth.connectionState == .authenticationFailed)

        let groqHealth = manager.health(for: .groq)
        #expect(groqHealth.consecutiveFailureCount == 0)
        #expect(groqHealth.connectionState == .connected)
    }

    @Test("Gemini HTTP 429 rate limit automatically falls over to Groq")
    func testRateLimitFailover() async throws {
        let (manager, _, _, geminiKey, _, _) = await setupHarness()

        FailoverMockURLProtocol.requestHandler = { req in
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 429, message: "Resource exhausted")
            } else if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Groq recovered answer", model: "llama-3.3-70b-versatile")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        let result = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        #expect(result.text == "Groq recovered answer")
        #expect(result.providerID == .groq)

        let geminiHealth = manager.health(for: .gemini)
        #expect(geminiHealth.consecutiveFailureCount == 1)
        #expect(geminiHealth.connectionState == .rateLimited)
    }

    @Test("Gemini 503 service failure automatically falls over to Groq")
    func testServiceUnavailableFailover() async throws {
        let (manager, _, _, geminiKey, _, _) = await setupHarness()

        FailoverMockURLProtocol.requestHandler = { req in
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 503, message: "Service Unavailable")
            } else if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Groq answered for 503", model: "llama-3.3-70b-versatile")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        let result = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        #expect(result.text == "Groq answered for 503")
        #expect(result.providerID == .groq)

        let geminiHealth = manager.health(for: .gemini)
        #expect(geminiHealth.consecutiveFailureCount == 1)
        #expect(geminiHealth.connectionState == .serviceUnavailable)
    }

    @Test("Gemini failure and Groq failure cascades to FreeLLMAPI with actual serving model attribution")
    func testCascadingFailoverToFreeLLMAPI() async throws {
        let (manager, _, _, geminiKey, _, _) = await setupHarness()

        FailoverMockURLProtocol.requestHandler = { req in
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 500, message: "Internal Server Error")
            } else if req.url?.host?.contains("groq") == true {
                return makeErrorResponse(url: req.url!, statusCode: 429, message: "Rate limit reached")
            } else if req.url?.host?.contains("localhost") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "FreeLLMAPI aggregated response", model: "auto", routedVia: "deepseek-chat")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        let result = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        #expect(result.text == "FreeLLMAPI aggregated response")
        #expect(result.providerID == .freeLLMAPI)
        #expect(result.actualServingModel == "deepseek-chat")

        #expect(manager.health(for: .gemini).consecutiveFailureCount == 1)
        #expect(manager.health(for: .groq).consecutiveFailureCount == 1)
        #expect(manager.health(for: .freeLLMAPI).consecutiveFailureCount == 0)
    }

    @Test("All providers failing throws allProvidersFailed with comprehensive summary")
    func testAllProvidersFailing() async throws {
        let (manager, _, _, geminiKey, _, _) = await setupHarness()

        FailoverMockURLProtocol.requestHandler = { req in
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 500, message: "Gemini server crash")
            } else if req.url?.host?.contains("groq") == true {
                return makeErrorResponse(url: req.url!, statusCode: 401, message: "Groq auth fail")
            } else if req.url?.host?.contains("localhost") == true {
                return makeErrorResponse(url: req.url!, statusCode: 503, message: "Gateway down")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        do {
            _ = try await manager.executeWithFailover(request: request, apiKey: geminiKey)
            Issue.record("Expected allProvidersFailed error")
        } catch {
            guard case .allProvidersFailed(let summary) = error else {
                Issue.record("Expected .allProvidersFailed error, got: \(error)")
                return
            }
            #expect(summary.contains("Google Gemini"))
            #expect(summary.contains("Groq"))
            #expect(summary.contains("FreeLLMAPI"))
        }
    }

    @Test("Failover disabled executes first provider only and does not attempt fallback")
    func testFailoverDisabledHaltsOnFirstError() async throws {
        let (manager, prefs, _, geminiKey, _, _) = await setupHarness()
        prefs.isFailoverEnabled = false

        let tracker = CallTracker()
        FailoverMockURLProtocol.requestHandler = { req in
            tracker.record(host: req.url?.host)
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 503, message: "Gemini Down")
            } else if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Should not be called", model: "llama")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        do {
            _ = try await manager.executeWithFailover(request: request, apiKey: geminiKey)
            Issue.record("Expected error")
        } catch {
            let calledGroq = tracker.didCall(substring: "groq")
            #expect(!calledGroq, "Groq must NOT be called when automatic failover is disabled")
        }
    }

    @Test("Disabled provider is skipped in priority order")
    func testDisabledProviderSkipping() async throws {
        let (manager, prefs, _, geminiKey, _, _) = await setupHarness()

        // Disable Gemini
        var geminiConfig = prefs.providerConfiguration(for: .gemini)
        geminiConfig.isEnabled = false
        prefs.saveProviderConfiguration(geminiConfig)

        let tracker = CallTracker()
        FailoverMockURLProtocol.requestHandler = { req in
            tracker.record(host: req.url?.host)
            if req.url?.host?.contains("google") == true {
                return makeGeminiSuccessResponse(text: "Unreachable")
            } else if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Groq direct because Gemini disabled", model: "llama-3.3-70b-versatile")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        let result = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        let calledGemini = tracker.didCall(substring: "google")
        #expect(!calledGemini, "Disabled Gemini must not be called")
        #expect(result.text == "Groq direct because Gemini disabled")
        #expect(result.providerID == .groq)
    }

    @Test("Custom priority order is strictly respected")
    func testCustomPriorityOrder() async throws {
        let (manager, prefs, _, geminiKey, _, _) = await setupHarness()

        // Reorder priority: Groq -> FreeLLMAPI -> Gemini
        prefs.providerPriority = [.groq, .freeLLMAPI, .gemini]

        let tracker = CallTracker()
        FailoverMockURLProtocol.requestHandler = { req in
            tracker.record(host: req.url?.host)
            if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Groq first choice answer", model: "llama-3.3-70b-versatile")
            } else if req.url?.host?.contains("google") == true {
                return makeGeminiSuccessResponse(text: "Gemini fallback")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        let result = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        let calledGemini = tracker.didCall(substring: "google")
        #expect(!calledGemini, "Gemini should not be called when Groq is first choice and succeeds")
        #expect(result.text == "Groq first choice answer")
        #expect(result.providerID == .groq)
    }

    @Test("Temporary failure does not alter saved priority order")
    func testTemporaryFailureDoesNotAlterSavedPriority() async throws {
        let (manager, prefs, _, geminiKey, _, _) = await setupHarness()
        prefs.providerPriority = [.gemini, .groq, .freeLLMAPI]

        FailoverMockURLProtocol.requestHandler = { req in
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 503, message: "Transient 503")
            } else if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Groq fallback", model: "llama")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        _ = try await manager.executeWithFailover(request: request, apiKey: geminiKey)

        // Saved priority must remain unchanged
        #expect(prefs.providerPriority == [.gemini, .groq, .freeLLMAPI])

        // Next request starts with Gemini again
        let secondTracker = CallTracker()
        FailoverMockURLProtocol.requestHandler = { req in
            secondTracker.record(host: req.url?.host)
            if req.url?.host?.contains("google") == true {
                return makeGeminiSuccessResponse(text: "Gemini recovered")
            }
            throw URLError(.badURL)
        }

        let secondResult = try await manager.executeWithFailover(request: request, apiKey: geminiKey)
        let calledGeminiSecondTime = secondTracker.didCall(substring: "google")
        #expect(calledGeminiSecondTime, "Second request must re-attempt Gemini as first choice")
        #expect(secondResult.text == "Gemini recovered")
        #expect(secondResult.providerID == .gemini)
    }

    @Test("Streaming failover yields pure second-provider response with zero mixed tokens")
    func testSafeStreamingFailover() async throws {
        let (manager, _, _, geminiKey, _, _) = await setupHarness()

        FailoverMockURLProtocol.requestHandler = { req in
            if req.url?.host?.contains("google") == true {
                return makeErrorResponse(url: req.url!, statusCode: 500, message: "Interrupted mid-stream")
            } else if req.url?.host?.contains("groq") == true {
                return makeOpenAISuccessResponse(url: req.url!, text: "Clean Groq stream response", model: "llama-3.3-70b-versatile")
            }
            throw URLError(.badURL)
        }

        let request = makeSampleRequest()
        let stream = manager.streamWithFailover(request: request, apiKey: geminiKey)

        var chunks: [String] = []
        for try await chunk in stream {
            chunks.append(chunk)
        }

        let fullText = chunks.joined()
        #expect(fullText == "Clean Groq stream response")
        #expect(!fullText.contains("Interrupted"))
    }
}
