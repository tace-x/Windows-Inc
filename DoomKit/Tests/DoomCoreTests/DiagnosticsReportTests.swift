import Testing
import Foundation
@testable import DoomCore

@Suite("DiagnosticsReport Tests")
struct DiagnosticsReportTests {

    @Test("DiagnosticsReport computes success rate accurately")
    func testSuccessRateCalculation() {
        let emptyReport = DiagnosticsReport(
            appVersion: "1.0.0",
            appBuild: "1",
            bundleIdentifier: "com.tace.doom",
            operatingSystemVersion: "macOS 14.0",
            activeProvider: .gemini,
            providerPriority: ProviderID.defaultPriority,
            isFailoverEnabled: true,
            providerHealth: [:],
            totalRequestsTracked: 0,
            successfulRequests: 0,
            failedRequests: 0,
            failoverEventsCount: 0
        )
        #expect(emptyReport.successRatePercent == nil)

        let populatedReport = DiagnosticsReport(
            appVersion: "1.0.0",
            appBuild: "1",
            bundleIdentifier: "com.tace.doom",
            operatingSystemVersion: "macOS 14.0",
            activeProvider: .gemini,
            providerPriority: ProviderID.defaultPriority,
            isFailoverEnabled: true,
            providerHealth: [:],
            totalRequestsTracked: 100,
            successfulRequests: 95,
            failedRequests: 5,
            failoverEventsCount: 2
        )
        #expect(populatedReport.successRatePercent == 95.0)
    }

    @Test("DiagnosticsReport formatted text is completely redacted and structured")
    func testFormattedPlainTextRedaction() {
        let health: [ProviderID: ProviderHealth] = [
            .gemini: ProviderHealth(providerID: .gemini, connectionState: .connected),
            .groq: ProviderHealth(providerID: .groq, connectionState: .connected),
            .freeLLMAPI: ProviderHealth(providerID: .freeLLMAPI, connectionState: .notConfigured)
        ]

        let report = DiagnosticsReport(
            appVersion: "1.0.0",
            appBuild: "42",
            bundleIdentifier: "com.tace.doom",
            operatingSystemVersion: "macOS 14.5 (23F79)",
            activeProvider: .gemini,
            providerPriority: [.gemini, .groq, .freeLLMAPI],
            isFailoverEnabled: true,
            providerHealth: health,
            totalRequestsTracked: 50,
            successfulRequests: 48,
            failedRequests: 2,
            failoverEventsCount: 3,
            recentIssues: ["Rate limit on Gemini at 12:00"]
        )

        let text = report.formattedPlainText()

        #expect(text.contains("=== WINDOWS INC AI CONTROL CENTER DIAGNOSTICS REPORT ==="))
        #expect(text.contains("Windows Inc Version: 1.0.0 (Build 42)"))
        #expect(text.contains("macOS Version: macOS 14.5 (23F79)"))
        #expect(text.contains("Bundle ID: com.tace.doom"))
        #expect(text.contains("Active Primary Provider: GOOGLE GEMINI"))
        #expect(text.contains("Failover Engine: ENABLED"))
        #expect(text.contains("Total Requests: 50"))
        #expect(text.contains("Successful Requests: 48"))
        #expect(text.contains("Success Rate: 96.0%"))
        #expect(text.contains("Failover Events: 3"))
        #expect(text.contains("Rate limit on Gemini at 12:00"))
        #expect(text.contains("Strict Zero-Text Policy"))
        #expect(text.contains("Report Redaction: 100% COMPLETE"))

        // Must never leak secrets or prompt placeholders
        #expect(!text.contains("AIzaSy"))
        #expect(!text.contains("gsk_"))
        #expect(!text.contains("Bearer"))
        #expect(!text.contains("Authorization"))
    }
}
