import SwiftUI
import DoomCore

/// Five premium holographic metrics cards matching the reference interface:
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

        HStack(spacing: 12) {
            HolographicKpiCard(
                title: "CONFIGURED PROVIDERS",
                value: "\(configuredCount) / \(ProviderID.allCases.count)",
                subtitle: "Stored in Keychain",
                icon: "square.stack.3d.up",
                accentColor: DoomCyberTheme.electricCyan
            )

            HolographicKpiCard(
                title: "ENABLED PROVIDERS",
                value: "\(enabledCount) Active",
                subtitle: "Ready in priority pool",
                icon: "bolt.fill",
                accentColor: DoomCyberTheme.electricCyan
            )

            HolographicKpiCard(
                title: "SUCCESSFUL REQUESTS",
                value: "\(successCount)",
                subtitle: totalCount > 0 ? "\(Int(Double(successCount) / Double(totalCount) * 100))% success rate" : "No requests yet",
                icon: "checkmark.circle",
                accentColor: DoomCyberTheme.operationalEmerald
            )

            HolographicKpiCard(
                title: "FAILED REQUESTS",
                value: "\(failedCount)",
                subtitle: failedCount > 0 ? "Network / limits" : "Zero errors",
                icon: "exclamationmark.circle",
                accentColor: failedCount > 0 ? DoomCyberTheme.errorCrimson : DoomCyberTheme.standbyAmber
            )

            HolographicKpiCard(
                title: "RECENT FAILOVERS",
                value: "\(failovers)",
                subtitle: "Automatic recoveries",
                icon: "arrow.triangle.2.circlepath",
                accentColor: DoomCyberTheme.electricCyan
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
            // Header: Icon on left, Title on right
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .shadow(color: accentColor.opacity(isHovered ? 0.7 : 0.25), radius: 4)

                Text(title)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(0.6)
                    .foregroundStyle(DoomCyberTheme.restrainedSilver)
                    .lineLimit(1)

                Spacer()
            }

            // Numerical Value
            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(Color.white)
                .contentTransition(.numericText())

            // Subtitle
            Text(subtitle)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(DoomCyberTheme.mutedSteel)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .holographicCard(cornerRadius: 10, isHovered: isHovered, accentColor: accentColor)
        .scaleEffect(isHovered ? 1.015 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
