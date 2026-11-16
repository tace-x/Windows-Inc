import SwiftUI
import DoomCore

@MainActor
public struct CyberOverviewView: View {
    @Bindable public var model: MainWindowModel

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.l) {
            // 1. Intelligence Status Card
            intelligenceStatusCard

            // 2. System Overview Telemetry Grid
            systemOverviewGrid

            // 3. Quick Access Neural Grid
            quickAccessGrid

            // 4. Recent Operational Activity Timeline
            recentActivityCard
        }
    }

    private var intelligenceStatusCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(red: 0.06, green: 0.72, blue: 0.51))
                            .frame(width: 8, height: 8)

                        Text("INTELLIGENCE ENGINE STATUS")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(2.0)
                            .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))

                        Text("·")
                            .foregroundStyle(DoomTheme.steel)

                        Text(model.statusText.uppercased())
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(DoomTheme.textPrimary)
                    }

                    Text("Active Primary: \(model.activeProviderID.displayName) · Model: \(model.providerStates[model.activeProviderID]?.config.selectedModel ?? model.modelInput)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DoomTheme.textPrimary)
                }

                Spacer()

                // Failover Badge
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.branch")
                        .font(.system(size: 11))
                    Text(model.isFailoverEnabled ? "FAILOVER ENGINE ARMED" : "FAILOVER STANDBY")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(model.isFailoverEnabled ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    (model.isFailoverEnabled ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning).opacity(0.12)
                )
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            (model.isFailoverEnabled ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning).opacity(0.3),
                            lineWidth: 1
                        )
                )
            }

            Divider().background(DoomTheme.separator)

            // Current Priority Stack
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                Text("CURRENT PROVIDER PRIORITY STACK")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomTheme.textTertiary)

                HStack(spacing: DoomTheme.Spacing.s) {
                    ForEach(Array(model.providerPriority.enumerated()), id: \.element) { index, provider in
                        let isPrimary = (index == 0)
                        let hasKey = model.providerStates[provider]?.hasKey ?? false

                        HStack(spacing: 6) {
                            Text("\(index + 1)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(isPrimary ? DoomTheme.primaryButtonText : DoomTheme.textPrimary)
                                .frame(width: 16, height: 16)
                                .background(isPrimary ? DoomTheme.accent : DoomTheme.control)
                                .clipShape(Circle())

                            Text(provider.displayName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(hasKey ? DoomTheme.textPrimary : DoomTheme.textTertiary)

                            Circle()
                                .fill(hasKey ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning)
                                .frame(width: 6, height: 6)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(DoomTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))

                        if index < model.providerPriority.count - 1 {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(DoomTheme.steel)
                        }
                    }
                    Spacer()
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
        )
    }

    private var systemOverviewGrid: some View {
        let configuredCount = ProviderID.allCases.filter { model.providerStates[$0]?.hasKey == true }.count
        let enabledCount = ProviderID.allCases.filter { model.providerStates[$0]?.config.isEnabled == true }.count
        let successCount = model.analyticsSummary?.successfulRequests ?? 0
        let totalCount = model.analyticsSummary?.totalRequests ?? 0
        let failedCount = max(0, totalCount - successCount)
        let failovers = model.recentRoutingEvents.filter { $0.didFailover }.count

        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: DoomTheme.Spacing.m)], spacing: DoomTheme.Spacing.m) {
            overviewKpiCard(
                title: "Configured Providers",
                value: "\(configuredCount) / \(ProviderID.allCases.count)",
                subtitle: "Stored in Keychain",
                icon: "server.rack",
                accentColor: Color(red: 0.06, green: 0.72, blue: 0.51)
            )

            overviewKpiCard(
                title: "Enabled Providers",
                value: "\(enabledCount) Active",
                subtitle: "Ready in priority pool",
                icon: "bolt.fill",
                accentColor: Color(red: 0.06, green: 0.72, blue: 0.51)
            )

            overviewKpiCard(
                title: "Successful Requests",
                value: "\(successCount)",
                subtitle: totalCount > 0 ? "\(Int(Double(successCount) / Double(totalCount) * 100))% success rate" : "No requests yet",
                icon: "checkmark.shield.fill",
                accentColor: Color(red: 0.06, green: 0.72, blue: 0.51)
            )

            overviewKpiCard(
                title: "Failed Requests",
                value: "\(failedCount)",
                subtitle: failedCount > 0 ? "Rate limits / network" : "Zero errors",
                icon: "exclamationmark.octagon.fill",
                accentColor: failedCount > 0 ? DoomTheme.warning : DoomTheme.steel
            )

            overviewKpiCard(
                title: "Recent Failovers",
                value: "\(failovers)",
                subtitle: "Automatic recoveries",
                icon: "arrow.triangle.branch",
                accentColor: failovers > 0 ? Color(red: 0.25, green: 0.60, blue: 0.95) : DoomTheme.steel
            )
        }
    }

    private func overviewKpiCard(
        title: String,
        value: String,
        subtitle: String,
        icon: String,
        accentColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomTheme.textTertiary)
                    .lineLimit(1)

                Spacer()

                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(accentColor)
            }

            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(DoomTheme.textPrimary)

            Text(subtitle)
                .font(.system(size: 10))
                .foregroundStyle(DoomTheme.textSecondary)
                .lineLimit(1)
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.25), lineWidth: 1)
        )
    }

    private var quickAccessGrid: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
            Text("QUICK ACCESS COMMANDS")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.textTertiary)

            HStack(spacing: DoomTheme.Spacing.s) {
                quickActionButton(
                    title: "Manage Providers",
                    icon: "server.rack",
                    section: .providers
                )

                quickActionButton(
                    title: "Model Library",
                    icon: "cpu",
                    section: .modelLibrary
                )

                quickActionButton(
                    title: "Permissions",
                    icon: "lock.shield",
                    section: .permissions
                )

                quickActionButton(
                    title: "Diagnostics",
                    icon: "stethoscope",
                    section: .diagnostics
                )

                quickActionButton(
                    title: "Shortcuts",
                    icon: "command",
                    section: .settings
                )
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surface.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.2), lineWidth: 1)
        )
    }

    private func quickActionButton(
        title: String,
        icon: String,
        section: MainWindowModel.ControlCenterSection
    ) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                model.setControlCenterSection(section)
            }
        }) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))

                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DoomTheme.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 8)
            .background(DoomTheme.control)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Go to \(title)")
    }

    private var recentActivityCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            HStack {
                Text("RECENT OPERATIONAL ACTIVITY")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomTheme.textTertiary)

                Spacer()

                Text("STRICT PRIVACY: TELEMETRY ONLY")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))
            }

            if model.recentRoutingEvents.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 20))
                        .foregroundStyle(DoomTheme.steel)
                    Text("No operational telemetry recorded yet.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DoomTheme.textSecondary)
                    Text("Routing decisions, latency records, and failover actions will appear here in real-time.")
                        .font(.system(size: 10))
                        .foregroundStyle(DoomTheme.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DoomTheme.Spacing.l)
            } else {
                VStack(spacing: 6) {
                    ForEach(model.recentRoutingEvents.prefix(5)) { event in
                        let providerName = event.winningProvider?.displayName ?? event.initialProvider.displayName
                        let description = event.didFailover ? "Recovered via Failover" : (event.isSuccess ? "Direct Request" : "Halted / Unavailable")
                        let latency = Int(event.durationSeconds * 1000)

                        HStack {
                            Circle()
                                .fill(event.isSuccess ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning)
                                .frame(width: 6, height: 6)

                            Text(providerName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(DoomTheme.textPrimary)

                            Text("·")
                                .foregroundStyle(DoomTheme.steel)

                            Text(description)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(DoomTheme.textSecondary)

                            Spacer()

                            Text("\(latency) ms")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(DoomTheme.textTertiary)
                        }
                        .padding(.vertical, 4)
                        .padding(.horizontal, 8)
                        .background(DoomTheme.surface.opacity(0.4))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.25), lineWidth: 1)
        )
    }
}
