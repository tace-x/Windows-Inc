import Foundation

public struct AnalyticsSummary: Equatable, Sendable {
    public let timeFilter: AnalyticsTimeFilter
    public let totalRequests: Int
    public let successfulRequests: Int
    public let failedRequests: Int
    public let successRate: Double?
    public let averageLatencySeconds: Double?
    public let averageTimeToFirstTokenSeconds: Double?
    public let totalTokensUsed: Int?
    public let failoverCount: Int
    public let failoverRate: Double?
    public let providerDistribution: [ProviderID: Int]
    public let errorDistribution: [ProviderFailureCategory: Int]

    public init(
        timeFilter: AnalyticsTimeFilter = .allTime,
        totalRequests: Int,
        successfulRequests: Int,
        failedRequests: Int,
        successRate: Double?,
        averageLatencySeconds: Double?,
        averageTimeToFirstTokenSeconds: Double?,
        totalTokensUsed: Int?,
        failoverCount: Int,
        failoverRate: Double?,
        providerDistribution: [ProviderID: Int],
        errorDistribution: [ProviderFailureCategory: Int]
    ) {
        self.timeFilter = timeFilter
        self.totalRequests = totalRequests
        self.successfulRequests = successfulRequests
        self.failedRequests = failedRequests
        self.successRate = successRate
        self.averageLatencySeconds = averageLatencySeconds
        self.averageTimeToFirstTokenSeconds = averageTimeToFirstTokenSeconds
        self.totalTokensUsed = totalTokensUsed
        self.failoverCount = failoverCount
        self.failoverRate = failoverRate
        self.providerDistribution = providerDistribution
        self.errorDistribution = errorDistribution
    }

    public static func compute(from events: [OperationalEvent], filter: AnalyticsTimeFilter, now: Date = Date()) -> AnalyticsSummary {
        let filtered = events.filter { filter.includes(date: $0.timestamp, relativeTo: now) }
        let total = filtered.count
        guard total > 0 else {
            return AnalyticsSummary(
                timeFilter: filter,
                totalRequests: 0,
                successfulRequests: 0,
                failedRequests: 0,
                successRate: nil,
                averageLatencySeconds: nil,
                averageTimeToFirstTokenSeconds: nil,
                totalTokensUsed: nil,
                failoverCount: 0,
                failoverRate: nil,
                providerDistribution: [:],
                errorDistribution: [:]
            )
        }

        let successes = filtered.filter(\.isSuccess).count
        let failures = total - successes
        let rate = Double(successes) / Double(total)

        let totalLatency = filtered.map(\.durationSeconds).reduce(0.0, +)
        let avgLatency = totalLatency / Double(total)

        let ttftValues = filtered.compactMap(\.timeToFirstTokenSeconds)
        let avgTTFT = ttftValues.isEmpty ? nil : (ttftValues.reduce(0.0, +) / Double(ttftValues.count))

        let tokenValues = filtered.compactMap(\.tokenUsage?.totalTokens)
        let totalTokens = tokenValues.isEmpty ? nil : tokenValues.reduce(0, +)

        let failoverEvents = filtered.filter { !$0.failoverSequence.isEmpty }.count
        let failRate = Double(failoverEvents) / Double(total)

        var providerDist: [ProviderID: Int] = [:]
        for event in filtered {
            providerDist[event.providerID, default: 0] += 1
        }

        var errorDist: [ProviderFailureCategory: Int] = [:]
        for event in filtered where !event.isSuccess {
            if let err = event.errorCategory {
                errorDist[err, default: 0] += 1
            }
        }

        return AnalyticsSummary(
            timeFilter: filter,
            totalRequests: total,
            successfulRequests: successes,
            failedRequests: failures,
            successRate: rate,
            averageLatencySeconds: avgLatency,
            averageTimeToFirstTokenSeconds: avgTTFT,
            totalTokensUsed: totalTokens,
            failoverCount: failoverEvents,
            failoverRate: failRate,
            providerDistribution: providerDist,
            errorDistribution: errorDist
        )
    }
}

