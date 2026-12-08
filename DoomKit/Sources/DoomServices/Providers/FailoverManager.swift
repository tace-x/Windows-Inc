import Foundation
import DoomCore
import OSLog

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "failover-manager")

public struct FailureAttemptReport: Equatable, Sendable {
    public let providerID: ProviderID
    public let error: GenerationError
    public let category: ProviderFailureCategory
    public let durationSeconds: Double

    public init(providerID: ProviderID, error: GenerationError, category: ProviderFailureCategory, durationSeconds: Double) {
        self.providerID = providerID
        self.error = error
        self.category = category
        self.durationSeconds = durationSeconds
    }
}

public protocol FailoverManaging: Sendable {
    func executeWithFailover(
        request: GenerationRequest,
        apiKey: APIKey
    ) async throws(GenerationError) -> GenerationResult

    func streamWithFailover(
        request: GenerationRequest,
        apiKey: APIKey
    ) -> AsyncThrowingStream<String, Error>

    func health(for providerID: ProviderID) -> ProviderHealth
}

public final class FailoverManager: FailoverManaging, Sendable {
    public let geminiProvider: GeminiProvider
    public let groqProvider: GroqProvider
    public let freeLLMAPIProvider: FreeLLMAPIProvider
    public let credentials: any ProviderCredentialStoring
    public let preferences: any PreferencesStoring
    public let analytics: (any OperationalAnalyticsTracking)?

    public init(
        geminiProvider: GeminiProvider = GeminiProvider(),
        groqProvider: GroqProvider = GroqProvider(),
        freeLLMAPIProvider: FreeLLMAPIProvider = FreeLLMAPIProvider(),
        credentials: any ProviderCredentialStoring,
        preferences: any PreferencesStoring,
        analytics: (any OperationalAnalyticsTracking)? = nil
    ) {
        self.geminiProvider = geminiProvider
        self.groqProvider = groqProvider
        self.freeLLMAPIProvider = freeLLMAPIProvider
        self.credentials = credentials
        self.preferences = preferences
        self.analytics = analytics
    }

    public func provider(for id: ProviderID) -> any AIProvider {
        switch id {
        case .gemini: return geminiProvider
        case .groq: return groqProvider
        case .freeLLMAPI: return freeLLMAPIProvider
        }
    }

    // MARK: - Health Snapshot

    public func health(for providerID: ProviderID) -> ProviderHealth {
        let config = preferences.providerConfiguration(for: providerID)
        let status: ProviderConnectionStatus
        if !config.isEnabled {
            status = .notConfigured
        } else if config.consecutiveFailures > 0 {
            if let err = config.lastErrorCategory?.lowercased() {
                if err.contains("auth") {
                    status = .authenticationFailed
                } else if err.contains("rate") {
                    status = .rateLimited
                } else if err.contains("network") || err.contains("offline") || err.contains("timeout") {
                    status = .networkUnavailable
                } else if err.contains("config") || err.contains("model") {
                    status = .invalidConfiguration
                } else {
                    status = .serviceUnavailable
                }
            } else {
                status = .serviceUnavailable
            }
        } else if config.lastConnectedAt != nil {
            status = .connected
        } else {
            status = .notConfigured
        }

        return ProviderHealth(
            providerID: providerID,
            lastSuccessAt: config.lastConnectedAt,
            lastFailureAt: config.lastFailedAt,
            consecutiveFailureCount: config.consecutiveFailures,
            lastErrorCategory: config.lastErrorCategory,
            lastDurationSeconds: config.lastLatencySeconds,
            connectionState: status
        )
    }

    // MARK: - Provider Eligibility

    public func resolveEffectiveKey(for providerID: ProviderID, fallbackKey: APIKey?) async throws(GenerationError) -> APIKey {
        if providerID == .gemini {
            if let key = try? await credentials.readAPIKey(for: .gemini), !key.accessKey().isEmpty {
                return key
            }
            if let fallback = fallbackKey, !fallback.accessKey().isEmpty {
                return fallback
            }
            throw GenerationError.missingAPIKey
        } else if providerID == .freeLLMAPI {
            if let key = try? await credentials.readAPIKey(for: .freeLLMAPI), !key.accessKey().isEmpty {
                return key
            }
            // FreeLLMAPI allows optional/unauthenticated local gateway access
            if let dummy = APIKey(validating: "freellmapi-local", minLength: 1) {
                return dummy
            }
            throw GenerationError.missingAPIKey
        } else {
            guard let key = try? await credentials.readAPIKey(for: providerID), !key.accessKey().isEmpty else {
                throw GenerationError.missingAPIKey
            }
            return key
        }
    }

    public func isProviderConfigured(for providerID: ProviderID, fallbackKey: APIKey?) async -> Bool {
        if providerID == .gemini {
            if (try? await credentials.hasAPIKey(for: .gemini)) == true {
                return true
            }
            return fallbackKey != nil
        } else if providerID == .freeLLMAPI {
            // FreeLLMAPI is configured if it has a key or customBaseURL or default
            return true
        } else {
            return (try? await credentials.hasAPIKey(for: providerID)) == true
        }
    }

    public func eligibleProviders(fallbackKey: APIKey?) async -> [ProviderID] {
        let savedPriority = preferences.providerPriority
        var candidates: [ProviderID] = []

        for providerID in savedPriority {
            let config = preferences.providerConfiguration(for: providerID)
            guard config.isEnabled else {
                logger.notice("Provider \(providerID.rawValue, privacy: .public) is disabled; skipping.")
                continue
            }
            let isConfigured = await isProviderConfigured(for: providerID, fallbackKey: fallbackKey)
            guard isConfigured else {
                logger.notice("Provider \(providerID.rawValue, privacy: .public) is unconfigured (missing key); skipping.")
                continue
            }
            candidates.append(providerID)
        }
        return candidates
    }

    // MARK: - Failover Request Execution

    public func executeWithFailover(
        request: GenerationRequest,
        apiKey: APIKey
    ) async throws(GenerationError) -> GenerationResult {
        if Task.isCancelled {
            throw GenerationError.cancelled
        }

        let candidates = await eligibleProviders(fallbackKey: apiKey)
        guard !candidates.isEmpty else {
            logger.error("No eligible AI providers available (all disabled or unconfigured).")
            throw GenerationError.allProvidersFailed(summary: "No enabled AI providers are configured with valid credentials.")
        }

        let isFailoverEnabled = preferences.isFailoverEnabled
        var failureReports: [FailureAttemptReport] = []

        for providerID in candidates {
            if Task.isCancelled {
                throw GenerationError.cancelled
            }

            let providerInstance = provider(for: providerID)
            var config = preferences.providerConfiguration(for: providerID)

            let effectiveKey: APIKey
            do {
                effectiveKey = try await resolveEffectiveKey(for: providerID, fallbackKey: apiKey)
            } catch let err {
                failureReports.append(FailureAttemptReport(
                    providerID: providerID,
                    error: err,
                    category: .configuration,
                    durationSeconds: 0
                ))
                if !isFailoverEnabled {
                    throw err
                }
                continue
            }

            // Determine target model
            let targetModel: String
            if providerID == .gemini, let override = preferences.modelIDOverride, !override.isEmpty {
                targetModel = override
            } else {
                targetModel = config.selectedModel
            }

            logger.notice("Attempting provider \(providerID.rawValue, privacy: .public) with model \(targetModel, privacy: .public)...")

            let t0 = Date()
            do {
                let result = try await providerInstance.executeRequest(
                    request,
                    apiKey: effectiveKey,
                    baseURL: config.effectiveBaseURL,
                    model: targetModel
                )

                let duration = Date().timeIntervalSince(t0)

                // Record success in configuration and health diagnostics
                config.lastConnectedAt = Date()
                config.lastErrorCategory = nil
                config.consecutiveFailures = 0
                config.lastLatencySeconds = duration
                preferences.saveProviderConfiguration(config)

                logger.notice("Provider \(providerID.rawValue, privacy: .public) succeeded in \(String(format: "%.2f", duration))s")

                let effectiveServingModel = result.actualServingModel ?? targetModel
                let effectiveDuration = result.durationSeconds ?? duration

                var failureReasonsDict: [ProviderID: ProviderFailureCategory] = [:]
                for rep in failureReports {
                    failureReasonsDict[rep.providerID] = rep.category
                }

                let routingEvent = RoutingEvent(
                    initialProvider: candidates.first ?? providerID,
                    attemptedProviders: failureReports.map(\.providerID) + [providerID],
                    winningProvider: providerID,
                    isSuccess: true,
                    durationSeconds: effectiveDuration,
                    failureReasons: failureReasonsDict
                )
                await analytics?.recordRouting(event: routingEvent)

                let opEvent = OperationalEvent(
                    providerID: providerID,
                    requestedModel: targetModel,
                    actualServingModel: effectiveServingModel,
                    isSuccess: true,
                    durationSeconds: effectiveDuration,
                    timeToFirstTokenSeconds: nil,
                    failoverSequence: failureReports.map(\.providerID),
                    errorCategory: nil,
                    tokenUsage: result.usage
                )
                await analytics?.record(event: opEvent)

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

                if error == .cancelled || Task.isCancelled {
                    logger.notice("Request cancelled during execution on \(providerID.rawValue, privacy: .public)")
                    throw GenerationError.cancelled
                }

                let category = ProviderFailureCategory.classify(error)

                // Record failure in configuration and health diagnostics
                config.lastFailedAt = Date()
                config.lastErrorCategory = "\(category.rawValue): \(error)"
                config.consecutiveFailures += 1
                config.lastLatencySeconds = duration
                preferences.saveProviderConfiguration(config)

                failureReports.append(FailureAttemptReport(
                    providerID: providerID,
                    error: error,
                    category: category,
                    durationSeconds: duration
                ))

                logger.warning("Provider \(providerID.rawValue, privacy: .public) failed with [\(category.rawValue, privacy: .public)]: \(String(describing: error), privacy: .public)")

                if !isFailoverEnabled {
                    logger.notice("Automatic failover is disabled; halting after first provider failure.")

                    var failureReasonsDict: [ProviderID: ProviderFailureCategory] = [:]
                    for rep in failureReports {
                        failureReasonsDict[rep.providerID] = rep.category
                    }

                    let routingEvent = RoutingEvent(
                        initialProvider: candidates.first ?? providerID,
                        attemptedProviders: failureReports.map(\.providerID),
                        winningProvider: nil,
                        isSuccess: false,
                        durationSeconds: failureReports.map(\.durationSeconds).reduce(0.0, +),
                        failureReasons: failureReasonsDict
                    )
                    await analytics?.recordRouting(event: routingEvent)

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
                    await analytics?.record(event: opEvent)

                    throw error
                }
                // Otherwise continue to next provider in priority order
            }
        }

        // All eligible providers failed
        let summary = failureReports.map {
            "\($0.providerID.displayName): \($0.category.rawValue)"
        }.joined(separator: ", ")

        var failureReasonsDict: [ProviderID: ProviderFailureCategory] = [:]
        for rep in failureReports {
            failureReasonsDict[rep.providerID] = rep.category
        }

        let routingEvent = RoutingEvent(
            initialProvider: candidates.first ?? .gemini,
            attemptedProviders: failureReports.map(\.providerID),
            winningProvider: nil,
            isSuccess: false,
            durationSeconds: failureReports.map(\.durationSeconds).reduce(0.0, +),
            failureReasons: failureReasonsDict
        )
        await analytics?.recordRouting(event: routingEvent)

        let lastReport = failureReports.last
        let opEvent = OperationalEvent(
            providerID: lastReport?.providerID ?? candidates.first ?? .gemini,
            requestedModel: "unknown",
            actualServingModel: "unknown",
            isSuccess: false,
            durationSeconds: failureReports.map(\.durationSeconds).reduce(0.0, +),
            timeToFirstTokenSeconds: nil,
            failoverSequence: failureReports.dropLast().map(\.providerID),
            errorCategory: lastReport?.category ?? .other,
            tokenUsage: nil
        )
        await analytics?.record(event: opEvent)

        logger.error("All eligible AI providers failed: \(summary, privacy: .public)")
        throw GenerationError.allProvidersFailed(summary: "All attempted providers failed (\(summary)).")
    }

    // MARK: - Safe Streaming Failover

    public func streamWithFailover(
        request: GenerationRequest,
        apiKey: APIKey
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    // Safe streaming failover guarantees that if a provider fails mid-stream,
                    // any partial output buffer is discarded and the next provider starts fresh.
                    // When the final provider completes, the full verified response is yielded cleanly.
                    let result = try await executeWithFailover(request: request, apiKey: apiKey)
                    continuation.yield(result.text)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}

