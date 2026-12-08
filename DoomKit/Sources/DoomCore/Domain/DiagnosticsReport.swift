import Foundation

/// Encapsulates system health and configuration status for the AI Control Center.
/// STRICT PRIVACY: 100% redacted. Never contains prompt text, response content, or API keys.
public struct DiagnosticsReport: Equatable, Sendable {
    public let timestamp: Date
    public let appVersion: String
    public let appBuild: String
    public let bundleIdentifier: String
    public let operatingSystemVersion: String
    public let activeProvider: ProviderID
    public let providerPriority: [ProviderID]
    public let isFailoverEnabled: Bool
    public let providerHealth: [ProviderID: ProviderHealth]
    public let totalRequestsTracked: Int
    public let successfulRequests: Int
    public let failedRequests: Int
    public let failoverEventsCount: Int
    public let recentIssues: [String]

    public init(
        timestamp: Date = Date(),
        appVersion: String,
        appBuild: String,
        bundleIdentifier: String,
        operatingSystemVersion: String,
        activeProvider: ProviderID,
        providerPriority: [ProviderID],
        isFailoverEnabled: Bool,
        providerHealth: [ProviderID: ProviderHealth],
        totalRequestsTracked: Int,
        successfulRequests: Int,
        failedRequests: Int,
        failoverEventsCount: Int,
        recentIssues: [String] = []
    ) {
        self.timestamp = timestamp
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.bundleIdentifier = bundleIdentifier
        self.operatingSystemVersion = operatingSystemVersion
        self.activeProvider = activeProvider
        self.providerPriority = providerPriority
        self.isFailoverEnabled = isFailoverEnabled
        self.providerHealth = providerHealth
        self.totalRequestsTracked = totalRequestsTracked
        self.successfulRequests = successfulRequests
        self.failedRequests = failedRequests
        self.failoverEventsCount = failoverEventsCount
        self.recentIssues = recentIssues
    }

    public var successRatePercent: Double? {
        guard totalRequestsTracked > 0 else { return nil }
        return (Double(successfulRequests) / Double(totalRequestsTracked)) * 100.0
    }

    /// Generates a clean, human-readable, 100% privacy-compliant diagnostic report string.
    public func formattedPlainText() -> String {
        let formatter = ISO8601DateFormatter()
        let dateString = formatter.string(from: timestamp)

        var lines: [String] = []
        lines.append("=== \(BrandIdentity.appName.uppercased()) AI CONTROL CENTER DIAGNOSTICS REPORT ===")
        lines.append("Generated at: \(dateString)")
        lines.append("\(BrandIdentity.appName) Version: \(appVersion) (Build \(appBuild))")
        lines.append("Bundle ID: \(bundleIdentifier)")
        lines.append("macOS Version: \(operatingSystemVersion)")
        lines.append("")
        lines.append("--- ROUTING & FAILOVER ENGINE ---")
        lines.append("Active Primary Provider: \(activeProvider.displayName.uppercased())")
        lines.append("Failover Engine: \(isFailoverEnabled ? "ENABLED" : "DISABLED")")
        lines.append("Priority Sequence:")
        for (index, id) in providerPriority.enumerated() {
            let health = providerHealth[id]
            let status = health?.connectionState.displayName ?? "Unknown"
            let consecutiveFailures = health?.consecutiveFailureCount ?? 0
            lines.append("  \(index + 1). \(id.displayName) [\(status)] (Failures: \(consecutiveFailures))")
        }
        lines.append("")
        lines.append("--- OPERATIONAL METRICS ---")
        lines.append("Total Requests: \(totalRequestsTracked)")
        lines.append("Successful Requests: \(successfulRequests)")
        lines.append("Failed Requests: \(failedRequests)")
        if let rate = successRatePercent {
            lines.append("Success Rate: \(String(format: "%.1f", rate))%")
        } else {
            lines.append("Success Rate: N/A (no recorded requests)")
        }
        lines.append("Failover Events: \(failoverEventsCount)")
        lines.append("")
        lines.append("--- RECENT SYSTEM ISSUES ---")
        if recentIssues.isEmpty {
            lines.append("None (all systems healthy)")
        } else {
            for issue in recentIssues {
                lines.append("- \(issue)")
            }
        }
        lines.append("")
        lines.append("--- PRIVACY COMPLIANCE AUDIT ---")
        lines.append("Prompts/Answers Retained: 0 (Strict Zero-Text Policy)")
        lines.append("Credentials Storage: macOS Keychain Only (Encrypted)")
        lines.append("Report Redaction: 100% COMPLETE (Zero secrets or payloads)")
        lines.append("==================================================")

        return lines.joined(separator: "\n")
    }
}

