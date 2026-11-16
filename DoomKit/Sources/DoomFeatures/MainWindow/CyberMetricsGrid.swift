import SwiftUI
import DoomCore

/// Five premium holographic metrics cards displaying real operational telemetry:
/// Configured Providers, Enabled Providers, Successful Requests, Failed Requests, Recent Failovers.
@MainActor
public struct CyberMetricsGrid: View {
    @Bindable public var model: MainWindowModel

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        let configuredCount = ProviderID.allCases.filter { model.providerStates[$0]?.hasKey == true }.count
        let enabledCount = ProviderID.allCases.filter { model.providerStates[$0]?.config.isEnabled == true }.count
        let successCount = model.analyticsSummary?.successfulRequests ?? 0
        let totalCount = model.analyticsSummary?.totalRequests ?? 0
        let failedCount = max(0, totalCount - successCount)
        let failovers = model.recentRoutingEvents.filter { $0.didFailover }.count

        LazyVGrid(
            columns: [
                GridItem(.adaptive(minimum: 140, maximum: 200), spacing: DoomTheme.Spacing.s)
            ],
            spacing: DoomTheme.Spacing.s
        ) {
            HolographicKpiCard(
                title: "CONFIGURED PROVIDERS",
                value: "\(configuredCount) / \(ProviderID.allCases.count)",
                subtitle: "Stored in Keychain",
                icon: "server.rack",
                accentColor: DoomCyberTheme.electricCyan
            )

            HolographicKpiCard(
                title: "ENABLED PROVIDERS",
                value: "\(enabledCount) ACTIVE",
                subtitle: "In Priority Pool",
                icon: "bolt.fill",
                accentColor: DoomCyberTheme.operationalEmerald
            )

            HolographicKpiCard(
                title: "SUCCESSFUL REQUESTS",
                value: "\(successCount)",
                subtitle: totalCount > 0 ? "\(Int(Double(successCount) / Double(totalCount) * 100))% Reliability" : "Zero Requests",
                icon: "checkmark.shield.fill",
                accentColor: DoomCyberTheme.electricCyan
            )

            HolographicKpiCard(
                title: "FAILED REQUESTS",
                value: "\(failedCount)",
                subtitle: failedCount > 0 ? "Rate Limits / Outages" : "Zero Failures",
                icon: "exclamationmark.octagon.fill",
                accentColor: failedCount > 0 ? DoomCyberTheme.errorCrimson : DoomCyberTheme.mutedSteel
            )

            HolographicKpiCard(
                title: "RECENT FAILOVERS",
                value: "\(failovers)",
                subtitle: "Seamless Recoveries",
                icon: "arrow.triangle.branch",
                accentColor: failovers > 0 ? DoomCyberTheme.icyBlue : DoomCyberTheme.mutedSteel
            )
        }
    }
}

/// A single holographic KPI card with hover scale, illuminated border, and corner HUD brackets.
public struct HolographicKpiCard: View {
    public let title: String
    public let value: String
    public let subtitle: String
    public let icon: String
    public let accentColor: Color

    @State private var isHovered: Bool = false

    public init(
        title: String,
        value: String,
        subtitle: String,
        icon: String,
        accentColor: Color
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.icon = icon
        self.accentColor = accentColor
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header: Title & Icon
            HStack {
                Text(title)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(DoomCyberTheme.restrainedSilver)
                    .lineLimit(1)

                Spacer()

                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .shadow(color: accentColor.opacity(isHovered ? 0.7 : 0.3), radius: 4)
            }

            // Numerical Value
            Text(value)
                .font(.system(size: 19, weight: .heavy, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(Color.white)
                .contentTransition(.numericText())

            // Subtitle
            Text(subtitle)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(DoomCyberTheme.mutedSteel)
                .lineLimit(1)
        }
        .padding(10)
        .holographicCard(cornerRadius: 8, isHovered: isHovered, accentColor: accentColor)
        .scaleEffect(isHovered ? 1.015 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
