import SwiftUI
import DoomCore

/// Complete Cinematic Cyber Intelligence Dashboard for DOOM OS.
/// Features a holographic central intelligence core, horizontal provider pipeline,
/// 5 holographic metrics cards, 5 quick access command buttons, and real-time operational telemetry.
@MainActor
public struct CyberOverviewView: View {
    @Bindable public var model: MainWindowModel

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            // 1. Centerpiece: Holographic Central Intelligence Core & Engine Status
            centralIntelligenceHUD

            // 2. Futuristic Provider Priority Routing Pipeline
            ProviderPriorityPipelineView(model: model)

            // 3. Five Holographic Metrics Cards
            CyberMetricsGrid(model: model)

            // 4. Five Quick Access Command Buttons
            quickAccessCommandsBar

            // 5. Large Operational Telemetry & Activity Monitor
            operationalActivitySection
        }
    }

    // MARK: - 1. Central Intelligence Core HUD

    private var centralIntelligenceHUD: some View {
        HStack(spacing: DoomTheme.Spacing.l) {
            // Rotating Holographic Core
            HolographicIntelligenceCoreView(diameter: 180)
                .padding(.vertical, 4)

            // Intelligence Status Specifications
            VStack(alignment: .leading, spacing: 10) {
                // Header Tag
                HStack(spacing: 6) {
                    Text("// SYS.CORE.01")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.electricCyan)

                    Text("·")
                        .foregroundStyle(DoomCyberTheme.mutedSteel)

                    Text("DOOM INTELLIGENCE ENGINE")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(2.0)
                        .foregroundStyle(Color.white)
                }

                // Status Badge & Failover Arm Status
                HStack(spacing: 8) {
                    // System Status
                    HStack(spacing: 5) {
                        Circle()
                            .fill(model.status == .ready ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber)
                            .frame(width: 6, height: 6)
                            .shadow(
                                color: (model.status == .ready ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber).opacity(0.8),
                                radius: 4
                            )

                        Text("SYSTEM STATUS: \(model.status == .ready ? "OPERATIONAL" : "ATTENTION NEEDED")")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(model.status == .ready ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        (model.status == .ready ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber).opacity(0.12)
                    )
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(
                                (model.status == .ready ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber).opacity(0.35),
                                lineWidth: 1
                            )
                    )

                    // Failover Badge
                    HStack(spacing: 5) {
                        Image(systemName: "shield.checkered")
                            .font(.system(size: 10))

                        Text(model.isFailoverEnabled ? "FAILOVER ENGINE: ARMED" : "FAILOVER: STANDBY")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                    }
                    .foregroundStyle(model.isFailoverEnabled ? DoomCyberTheme.electricCyan : DoomCyberTheme.mutedSteel)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        (model.isFailoverEnabled ? DoomCyberTheme.electricCyan : DoomCyberTheme.mutedSteel).opacity(0.12)
                    )
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(
                                (model.isFailoverEnabled ? DoomCyberTheme.electricCyan : DoomCyberTheme.mutedSteel).opacity(0.3),
                                lineWidth: 1
                            )
                    )
                }

                Divider().background(DoomCyberTheme.electricCyan.opacity(0.2))

                // Provider and Model Readout
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("ACTIVE PRIMARY:")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCyberTheme.restrainedSilver)

                        Text(model.activeProviderID.displayName.uppercased())
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .foregroundStyle(DoomCyberTheme.electricCyan)
                    }

                    HStack(spacing: 6) {
                        Text("DEPLOYED MODEL:")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCyberTheme.restrainedSilver)

                        let activeModel = model.providerStates[model.activeProviderID]?.config.selectedModel ?? model.activeProviderID.defaultModelID
                        Text(activeModel)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.white)
                    }
                }

                // Security & Privacy Telemetry Tags
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(DoomCyberTheme.operationalEmerald)
                        Text("ZERO PROMPT RETENTION")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
                    }

                    HStack(spacing: 4) {
                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(DoomCyberTheme.electricCyan)
                        Text("WINDOW EXCLUSION ARMED")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
                    }
                }
            }

            Spacer()
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 12, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }

    // MARK: - 4. Quick Access Commands

    private var quickAccessCommandsBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("QUICK ACCESS COMMANDS // NEURAL ROUTING")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(DoomCyberTheme.restrainedSilver)

                Spacer()
            }

            HStack(spacing: DoomTheme.Spacing.s) {
                quickAccessButton(
                    title: "Manage Providers",
                    icon: "server.rack",
                    section: .providers
                )

                quickAccessButton(
                    title: "Model Library",
                    icon: "cpu",
                    section: .modelLibrary
                )

                quickAccessButton(
                    title: "Permissions",
                    icon: "lock.shield",
                    section: .permissions
                )

                quickAccessButton(
                    title: "Diagnostics",
                    icon: "waveform.path.ecg",
                    section: .diagnostics
                )

                quickAccessButton(
                    title: "Shortcuts",
                    icon: "command",
                    section: .settings
                )
            }
        }
    }

    private func quickAccessButton(
        title: String,
        icon: String,
        section: MainWindowModel.ControlCenterSection
    ) -> some View {
        QuickCommandButton(
            title: title,
            icon: icon,
            action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    model.setControlCenterSection(section)
                }
            }
        )
    }

    // MARK: - 5. Operational Activity Monitor

    private var operationalActivitySection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            // Header with Waveform Visualizer
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(DoomCyberTheme.electricCyan)
                            .frame(width: 5, height: 5)
                            .shadow(color: DoomCyberTheme.electricCyan, radius: 3)

                        Text("OPERATIONAL ACTIVITY // TELEMETRY STREAM")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.8)
                            .foregroundStyle(Color.white)
                    }

                    Text("STRICT PRIVACY: SYSTEM METRICS & ROUTING LATENCY ONLY")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)
                }

                Spacer()

                // Animated Holographic Waveform
                HolographicWaveformView(height: 26, isTransmitting: true)
                    .frame(width: 140)
            }

            Divider().background(DoomCyberTheme.electricCyan.opacity(0.18))

            // Routing Events Stream
            if model.recentRoutingEvents.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 24))
                        .foregroundStyle(DoomCyberTheme.mutedSteel.opacity(0.6))

                    Text("NO OPERATIONAL EVENTS LOGGED")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)

                    Text("Live neural routing decisions, latency logs, and automatic failovers will stream here in real time.")
                        .font(.system(size: 10))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DoomTheme.Spacing.l)
            } else {
                VStack(spacing: 6) {
                    ForEach(model.recentRoutingEvents.prefix(5)) { event in
                        let providerName = event.winningProvider?.displayName ?? event.initialProvider.displayName
                        let statusText = event.didFailover ? "FAILOVER RECOVERED" : (event.isSuccess ? "DIRECT ROUTE" : "HALTED")
                        let latencyMs = Int(event.durationSeconds * 1000)
                        let statusColor = event.didFailover ? DoomCyberTheme.icyBlue : (event.isSuccess ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.errorCrimson)

                        HStack(spacing: 10) {
                            // Status LED
                            Circle()
                                .fill(statusColor)
                                .frame(width: 6, height: 6)
                                .shadow(color: statusColor.opacity(0.8), radius: 3)

                            // Provider Target
                            Text(providerName.uppercased())
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color.white)
                                .frame(width: 120, alignment: .leading)

                            // Routing Type Badge
                            Text(statusText)
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(statusColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(statusColor.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 3))

                            Spacer()

                            // Latency Indicator
                            HStack(spacing: 4) {
                                Image(systemName: "timer")
                                    .font(.system(size: 9))
                                    .foregroundStyle(DoomCyberTheme.icyBlue)

                                Text("\(latencyMs) ms")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(DoomCyberTheme.restrainedSilver)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(DoomCyberTheme.darkGraphite.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(DoomCyberTheme.electricCyan.opacity(0.12), lineWidth: 1)
                        )
                    }
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }
}

/// A futuristic command button with subtle hover illumination and cyan line icon.
private struct QuickCommandButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isHovered ? DoomCyberTheme.electricCyan : DoomCyberTheme.icyBlue)
                    .shadow(color: isHovered ? DoomCyberTheme.electricCyan.opacity(0.8) : Color.clear, radius: 4)

                Text(title)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(isHovered ? Color.white : DoomCyberTheme.restrainedSilver)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isHovered ? DoomCyberTheme.elevatedGraphite : DoomCyberTheme.darkGraphite.opacity(0.8))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(
                        isHovered ? DoomCyberTheme.electricCyan.opacity(0.7) : DoomCyberTheme.electricCyan.opacity(0.2),
                        lineWidth: isHovered ? 1.5 : 1
                    )
            )
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.8), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .accessibilityLabel("Go to \(title)")
    }
}
