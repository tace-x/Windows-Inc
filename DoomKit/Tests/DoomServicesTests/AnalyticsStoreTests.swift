import Testing
import Foundation
@testable import DoomCore
@testable import DoomServices

@Suite("AnalyticsStore Tests")
struct AnalyticsStoreTests {

    @Test("AnalyticsStore records and fetches operational events in reverse chronological order")
    func testRecordAndFetchOperationalEvents() async {
        let store = AnalyticsStore(maxEventCount: 10, userDefaults: nil)

        let event1 = OperationalEvent(
            providerID: .gemini,
            requestedModel: "gemini-2.5-flash",
            actualServingModel: "gemini-2.5-flash",
            isSuccess: true,
            durationSeconds: 1.2
        )
        let event2 = OperationalEvent(
            providerID: .groq,
            requestedModel: "llama-3.3-70b-versatile",
            actualServingModel: "llama-3.3-70b-versatile",
            isSuccess: false,
            durationSeconds: 0.5,
            errorCategory: .rateLimit
        )

        await store.record(event: event1)
        await store.record(event: event2)

        let events = await store.fetchEvents()
        #expect(events.count == 2)
        #expect(events[0].id == event2.id)
        #expect(events[1].id == event1.id)
    }

    @Test("AnalyticsStore caps stored events at maxEventCount")
    func testCappingMaxEventCount() async {
        let store = AnalyticsStore(maxEventCount: 3, userDefaults: nil)

        for i in 1...5 {
            let event = OperationalEvent(
                providerID: .gemini,
                requestedModel: "model-\(i)",
                actualServingModel: "model-\(i)",
                isSuccess: true,
                durationSeconds: Double(i)
            )
            await store.record(event: event)
        }

        let events = await store.fetchEvents()
        #expect(events.count == 3)
        // Most recent 3 should be model-5, model-4, model-3
        #expect(events[0].requestedModel == "model-5")
        #expect(events[1].requestedModel == "model-4")
        #expect(events[2].requestedModel == "model-3")
    }

    @Test("AnalyticsStore computes summary metrics correctly")
    func testSummaryCalculation() async {
        let store = AnalyticsStore(maxEventCount: 50, userDefaults: nil)

        let event1 = OperationalEvent(
            providerID: .gemini,
            requestedModel: "gemini-2.5-flash",
            actualServingModel: "gemini-2.5-flash",
            isSuccess: true,
            durationSeconds: 1.0,
            tokenUsage: TokenUsage(totalInputTokens: 100, totalOutputTokens: 200, totalThoughtTokens: 0, totalTokens: 300)
        )
        let event2 = OperationalEvent(
            providerID: .groq,
            requestedModel: "llama-3.3-70b-versatile",
            actualServingModel: "llama-3.3-70b-versatile",
            isSuccess: true,
            durationSeconds: 2.0,
            failoverSequence: [.gemini],
            tokenUsage: TokenUsage(totalInputTokens: 50, totalOutputTokens: 150, totalThoughtTokens: 0, totalTokens: 200)
        )
        let event3 = OperationalEvent(
            providerID: .freeLLMAPI,
            requestedModel: "auto",
            actualServingModel: "unknown",
            isSuccess: false,
            durationSeconds: 3.0,
            errorCategory: .serviceUnavailable
        )

        await store.record(event: event1)
        await store.record(event: event2)
        await store.record(event: event3)

        let summary = await store.summary(for: .allTime)

        #expect(summary.totalRequests == 3)
        #expect(summary.successfulRequests == 2)
        #expect(summary.failedRequests == 1)
        #expect(summary.successRate == 2.0 / 3.0)
        #expect(summary.averageLatencySeconds == 2.0)
        #expect(summary.totalTokensUsed == 500)
        #expect(summary.failoverCount == 1)
        #expect(summary.failoverRate == 1.0 / 3.0)
        #expect(summary.providerDistribution[.gemini] == 1)
        #expect(summary.providerDistribution[.groq] == 1)
        #expect(summary.providerDistribution[.freeLLMAPI] == 1)
        #expect(summary.errorDistribution[.serviceUnavailable] == 1)
    }

    @Test("Time filter accurately filters past events")
    func testTimeFilter() {
        let now = Date()
        let recentEvent = OperationalEvent(
            timestamp: now.addingTimeInterval(-3600), // 1 hour ago
            providerID: .gemini,
            requestedModel: "gemini",
            actualServingModel: "gemini",
            isSuccess: true,
            durationSeconds: 1.0
        )
        let twoDaysAgoEvent = OperationalEvent(
            timestamp: now.addingTimeInterval(-48 * 3600), // 2 days ago
            providerID: .gemini,
            requestedModel: "gemini",
            actualServingModel: "gemini",
            isSuccess: true,
            durationSeconds: 1.0
        )
        let twoWeeksAgoEvent = OperationalEvent(
            timestamp: now.addingTimeInterval(-14 * 24 * 3600), // 14 days ago
            providerID: .gemini,
            requestedModel: "gemini",
            actualServingModel: "gemini",
            isSuccess: true,
            durationSeconds: 1.0
        )
        let twoMonthsAgoEvent = OperationalEvent(
            timestamp: now.addingTimeInterval(-60 * 24 * 3600), // 60 days ago
            providerID: .gemini,
            requestedModel: "gemini",
            actualServingModel: "gemini",
            isSuccess: true,
            durationSeconds: 1.0
        )

        let events = [recentEvent, twoDaysAgoEvent, twoWeeksAgoEvent, twoMonthsAgoEvent]

        let summary24h = AnalyticsSummary.compute(from: events, filter: .last24Hours, now: now)
        #expect(summary24h.totalRequests == 1)

        let summary7d = AnalyticsSummary.compute(from: events, filter: .last7Days, now: now)
        #expect(summary7d.totalRequests == 2)

        let summary30d = AnalyticsSummary.compute(from: events, filter: .last30Days, now: now)
        #expect(summary30d.totalRequests == 3)

        let summaryAll = AnalyticsSummary.compute(from: events, filter: .allTime, now: now)
        #expect(summaryAll.totalRequests == 4)
    }

    @Test("Clear action purges both operational and routing telemetry")
    func testClearAction() async {
        let store = AnalyticsStore(maxEventCount: 10, userDefaults: nil)

        await store.record(event: OperationalEvent(
            providerID: .gemini,
            requestedModel: "m",
            actualServingModel: "m",
            isSuccess: true,
            durationSeconds: 1.0
        ))
        await store.recordRouting(event: RoutingEvent(
            initialProvider: .gemini,
            attemptedProviders: [.gemini],
            winningProvider: .gemini,
            isSuccess: true,
            durationSeconds: 1.0
        ))

        #expect((await store.fetchEvents()).count == 1)
        #expect((await store.fetchRoutingEvents()).count == 1)

        await store.clear()

        #expect((await store.fetchEvents()).isEmpty)
        #expect((await store.fetchRoutingEvents()).isEmpty)
    }

    @Test("STRICT PRIVACY: Operational and Routing events strictly exclude prompt and response text")
    func testStrictZeroTextTelemetry() {
        let opEvent = OperationalEvent(
            providerID: .gemini,
            requestedModel: "gemini-2.5-flash",
            actualServingModel: "gemini-2.5-flash",
            isSuccess: true,
            durationSeconds: 1.2
        )
        let routingEvent = RoutingEvent(
            initialProvider: .gemini,
            attemptedProviders: [.gemini, .groq],
            winningProvider: .groq,
            isSuccess: true,
            durationSeconds: 1.8
        )

        let opMirror = Mirror(reflecting: opEvent)
        for child in opMirror.children {
            let label = child.label ?? ""
            #expect(!label.lowercased().contains("text"))
            #expect(!label.lowercased().contains("prompt"))
            #expect(!label.lowercased().contains("response"))
            #expect(!label.lowercased().contains("answer"))
            #expect(!label.lowercased().contains("content"))
            #expect(!label.lowercased().contains("query"))
        }

        let routingMirror = Mirror(reflecting: routingEvent)
        for child in routingMirror.children {
            let label = child.label ?? ""
            #expect(!label.lowercased().contains("text"))
            #expect(!label.lowercased().contains("prompt"))
            #expect(!label.lowercased().contains("response"))
            #expect(!label.lowercased().contains("answer"))
            #expect(!label.lowercased().contains("content"))
            #expect(!label.lowercased().contains("query"))
        }
    }
}

