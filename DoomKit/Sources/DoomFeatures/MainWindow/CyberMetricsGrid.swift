import SwiftUI
import DoomCore

/// Five compact metrics cards matching the reference interface:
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
                title: "Configured Providers",
                value: "\(configuredCount) / \(ProviderID.allCases.count)",
                subtitle: "Stored in Keychain",
                icon: "square.3.layers.3d",
                accentColor: DoomCarbonEmeraldTheme.primaryEmerald
            )

            HolographicKpiCard(
                title: "Enabled Providers",
                value: "\(enabledCount) Active",
                subtitle: "Ready in priority pool",
                icon: "bolt.fill",
                accentColor: DoomCarbonEmeraldTheme.primaryEmerald
            )

            HolographicKpiCard(
                title: "Successful Requests",
                value: "\(successCount)",
                subtitle: totalCount > 0 ? "\(Int(Double(successCount) / Double(totalCount) * 100))% success rate" : "No requests yet",
                icon: "checkmark.circle.fill",
                accentColor: DoomCarbonEmeraldTheme.primaryEmerald
            )

            HolographicKpiCard(
                title: "Failed Requests",
                value: "\(failedCount)",
                subtitle: failedCount > 0 ? "Errors logged" : "Zero errors",
                icon: "exclamationmark.circle.fill",
                accentColor: DoomCarbonEmeraldTheme.warning
            )

            HolographicKpiCard(
                title: "Recent Failovers",
                value: "\(failovers)",
                subtitle: "Automatic recoveries",
                icon: "arrow.triangle.2.circlepath",
                accentColor: DoomCarbonEmeraldTheme.primaryEmerald
            )
        }
    }
}

/// A single KPI card matching the reference interface:
/// Charcoal surface #141715, fine border #292F2C, high-contrast numbers and emerald icons.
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
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accentColor)

                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    .lineLimit(1)

                Spacer()
            }

            // Numerical Value with animated transition
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: value)

            // Subtitle
            Text(subtitle)
                .font(.system(size: 9.5, weight: .regular))
                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isHovered ? DoomCarbonEmeraldTheme.elevatedSurface : DoomCarbonEmeraldTheme.cardSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    isHovered ? accentColor.opacity(0.5) : DoomCarbonEmeraldTheme.border,
                    lineWidth: 1
                )
        )
        .shadow(
            color: isHovered ? accentColor.opacity(0.15) : Color.clear,
            radius: 6,
            y: 2
        )
        .onHover { hovering in
            isHovered = hovering
        }
        .animation(.easeInOut(duration: 0.2), value: isHovered)
    }
}
