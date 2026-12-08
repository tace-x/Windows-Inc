import Foundation
import DoomCore
import OSLog

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "multi-provider")

public final class MultiProviderManager: AIResponding, Sendable {
    public let geminiProvider: GeminiProvider
    public let groqProvider: GroqProvider
    public let freeLLMAPIProvider: FreeLLMAPIProvider
    public let credentials: any ProviderCredentialStoring
    public let preferences: any PreferencesStoring
    public let analytics: any OperationalAnalyticsTracking
    public let failoverManager: FailoverManager

    public var lastDiagnostics: RequestDiagnosticReport? {
        geminiProvider.client.lastDiagnostics
    }

    public init(
        geminiProvider: GeminiProvider = GeminiProvider(),
        groqProvider: GroqProvider = GroqProvider(),
        freeLLMAPIProvider: FreeLLMAPIProvider = FreeLLMAPIProvider(),
        credentials: any ProviderCredentialStoring,
        preferences: any PreferencesStoring,
        analytics: (any OperationalAnalyticsTracking)? = nil,
        failoverManager: FailoverManager? = nil
    ) {
        self.geminiProvider = geminiProvider
        self.groqProvider = groqProvider
        self.freeLLMAPIProvider = freeLLMAPIProvider
        self.credentials = credentials
        self.preferences = preferences
        let activeAnalytics = analytics ?? AnalyticsStore()
        self.analytics = activeAnalytics
        self.failoverManager = failoverManager ?? FailoverManager(
            geminiProvider: geminiProvider,
            groqProvider: groqProvider,
            freeLLMAPIProvider: freeLLMAPIProvider,
            credentials: credentials,
            preferences: preferences,
            analytics: activeAnalytics
        )
    }

    public func provider(for id: ProviderID) -> any AIProvider {
        switch id {
        case .gemini: return geminiProvider
        case .groq: return groqProvider
        case .freeLLMAPI: return freeLLMAPIProvider
        }
    }

    public var activeProviderID: ProviderID {
        preferences.activeProviderID
    }

    public var activeProvider: any AIProvider {
        provider(for: activeProviderID)
    }

    // MARK: - AIResponding

    public func respond(to request: GenerationRequest, apiKey: APIKey) async throws(GenerationError) -> GenerationResult {
        // If an explicit provider is specified on the request, route directly without failover
        if let explicit = request.providerID {
            return try await executeSingleProvider(explicit, request: request, apiKey: apiKey)
        }
        // Default: Execute through the intelligent Failover Engine
        return try await failoverManager.executeWithFailover(request: request, apiKey: apiKey)
    }

    public func executeSingleProvider(
        _ providerID: ProviderID,
        request: GenerationRequest,
        apiKey: APIKey
    ) async throws(GenerationError) -> GenerationResult {
        let selectedProvider = provider(for: providerID)
        var config = preferences.providerConfiguration(for: providerID)

        let effectiveKey: APIKey
        if providerID == .gemini {
            effectiveKey = apiKey
        } else {
            do {
                guard let key = try await credentials.readAPIKey(for: providerID) else {
                    logger.error("Missing API key for active provider: \(providerID.rawValue)")
                    throw GenerationError.missingAPIKey
                }
                effectiveKey = key
            } catch let error as GenerationError {
                throw error
            } catch {
                throw GenerationError.missingAPIKey
            }
        }

        let targetModel: String
        if providerID == .gemini, let override = preferences.modelIDOverride, !override.isEmpty {
            targetModel = override
        } else {
            targetModel = config.selectedModel
        }

        logger.notice("Dispatching request to single provider: \(providerID.rawValue, privacy: .public), model: \(targetModel, privacy: .public)")

        let t0 = Date()
        do {
            let result = try await selectedProvider.executeRequest(
                request,
                apiKey: effectiveKey,
                baseURL: config.effectiveBaseURL,
                model: targetModel
            )

            let duration = Date().timeIntervalSince(t0)
            config.lastConnectedAt = Date()
            config.lastErrorCategory = nil
            config.consecutiveFailures = 0
            config.lastLatencySeconds = duration
            preferences.saveProviderConfiguration(config)

            let effectiveServingModel = result.actualServingModel ?? targetModel
            let effectiveDuration = result.durationSeconds ?? duration

            let opEvent = OperationalEvent(
                providerID: providerID,
                requestedModel: targetModel,
                actualServingModel: effectiveServingModel,
                isSuccess: true,
                durationSeconds: effectiveDuration,
                timeToFirstTokenSeconds: nil,
                failoverSequence: [],
                errorCategory: nil,
                tokenUsage: result.usage
            )
            await analytics.record(event: opEvent)

            return GenerationResult(
                text: result.text,
                isTruncated: result.isTruncated,
                usage: result.usage,
                providerID: providerID,
                requestedModel: targetModel,
                actualServingModel: effectiveServingModel,
                durationSeconds: effectiveDuration
            )
        } catch let error {
            let duration = Date().timeIntervalSince(t0)
            config.lastFailedAt = Date()
            config.lastErrorCategory = "\(error)"
            config.consecutiveFailures += 1
            config.lastLatencySeconds = duration
            preferences.saveProviderConfiguration(config)

            let category = ProviderFailureCategory.classify(error)
            let opEvent = OperationalEvent(
                providerID: providerID,
                requestedModel: targetModel,
                actualServingModel: "unknown",
                isSuccess: false,
                durationSeconds: duration,
                timeToFirstTokenSeconds: nil,
                failoverSequence: [],
                errorCategory: category,
                tokenUsage: nil
            )
            await analytics.record(event: opEvent)

            throw error
        }
    }

    // MARK: - Connection Testing

    public func testConnection(for providerID: ProviderID) async -> (status: ProviderConnectionStatus, message: String) {
        let selectedProvider = provider(for: providerID)
        let config = preferences.providerConfiguration(for: providerID)

        let key: APIKey?
        do {
            key = try await credentials.readAPIKey(for: providerID)
        } catch {
            return (.notConfigured, "Keychain error: \(error)")
        }

        guard let validKey = key else {
            return (.notConfigured, "No API key configured for \(selectedProvider.displayName).")
        }

        let (status, message) = await selectedProvider.testConnection(
            apiKey: validKey,
            baseURL: config.effectiveBaseURL,
            model: config.selectedModel
        )

        var updatedConfig = config
        if status.isConnected {
            updatedConfig.lastConnectedAt = Date()
            updatedConfig.lastErrorCategory = nil
            updatedConfig.consecutiveFailures = 0
        } else {
            updatedConfig.lastFailedAt = Date()
            updatedConfig.lastErrorCategory = message
            updatedConfig.consecutiveFailures += 1
        }
        preferences.saveProviderConfiguration(updatedConfig)

        return (status, message)
    }

    // MARK: - Model Discovery

    public func fetchModels(for providerID: ProviderID) async -> [ProviderModel] {
        let selectedProvider = provider(for: providerID)
        let config = preferences.providerConfiguration(for: providerID)

        guard let key = try? await credentials.readAPIKey(for: providerID) else {
            switch providerID {
            case .gemini:
                return (try? await selectedProvider.fetchAvailableModels(apiKey: APIKey(validating: "dummy-key-for-listing-models-1234")!, baseURL: config.effectiveBaseURL)) ?? []
            case .groq:
                return GroqProvider.fallbackModels
            case .freeLLMAPI:
                return FreeLLMAPIProvider.fallbackModels
            }
        }

        do {
            return try await selectedProvider.fetchAvailableModels(apiKey: key, baseURL: config.effectiveBaseURL)
        } catch {
            switch providerID {
            case .gemini:
                return (try? await selectedProvider.fetchAvailableModels(apiKey: key, baseURL: config.effectiveBaseURL)) ?? []
            case .groq:
                return GroqProvider.fallbackModels
            case .freeLLMAPI:
                return FreeLLMAPIProvider.fallbackModels
            }
        }
    }

    // MARK: - Diagnostics

    public func runDiagnostics(
        appVersion: String,
        appBuild: String,
        bundleIdentifier: String,
        operatingSystemVersion: String
    ) async -> DiagnosticsReport {
        var healthDict: [ProviderID: ProviderHealth] = [:]
        for id in ProviderID.allCases {
            healthDict[id] = failoverManager.health(for: id)
        }

        let events = await analytics.fetchEvents()
        let routingEvents = await analytics.fetchRoutingEvents()

        let totalRequests = events.count
        let successfulRequests = events.filter(\.isSuccess).count
        let failedRequests = totalRequests - successfulRequests
        let failoverEventsCount = routingEvents.filter(\.didFailover).count

        var issues: [String] = []
        for (id, health) in healthDict {
            if let err = health.lastErrorCategory, health.consecutiveFailureCount > 0 {
                issues.append("\(id.displayName): \(err) (\(health.consecutiveFailureCount) consecutive failures)")
            }
        }

        return DiagnosticsReport(
            appVersion: appVersion,
            appBuild: appBuild,
            bundleIdentifier: bundleIdentifier,
            operatingSystemVersion: operatingSystemVersion,
            activeProvider: activeProviderID,
            providerPriority: preferences.providerPriority,
            isFailoverEnabled: preferences.isFailoverEnabled,
            providerHealth: healthDict,
            totalRequestsTracked: totalRequests,
            successfulRequests: successfulRequests,
            failedRequests: failedRequests,
            failoverEventsCount: failoverEventsCount,
            recentIssues: issues
        )
    }
}
