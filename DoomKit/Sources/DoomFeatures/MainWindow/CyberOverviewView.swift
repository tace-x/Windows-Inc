import SwiftUI
import DoomCore

/// Complete Cinematic Cyber Intelligence Dashboard for DOOM OS,
/// meticulously composed to match the reference interface.
@MainActor
public struct CyberOverviewView: View {
    @Bindable public var model: MainWindowModel

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 1. Centerpiece: Holographic AI Core & Stage
            centralStageHUD

            // 2. Horizontal Provider Routing Pipeline
            ProviderPriorityPipelineView(model: model)

            // 3. Five Metrics Cards
            CyberMetricsGrid(model: model)

            // 4. Quick Access Commands
            quickAccessCommandsSection

            // 5. Recent Operational Activity with Holographic Waveform
            recentOperationalActivitySection
        }
    }

    // MARK: - 1. Centerpiece: Holographic Stage HUD

    private var centralStageHUD: some View {
        HStack(alignment: .center) {
            // Left Column: DOOM Intelligence Engine & Waveform
            VStack(alignment: .leading, spacing: 6) {
                Text(DoomBrand.name)
                    .font(.system(size: 26, weight: .black, design: .monospaced))
                    .tracking(3.5)
                    .foregroundStyle(Color.white)

                Text("INTELLIGENCE ENGINE")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundStyle(DoomCyberTheme.electricCyan)

                // Horizontal ECG/pulse accent line
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(DoomCyberTheme.electricCyan.opacity(0.4))
                        .frame(width: 40, height: 1.5)

                    // Small pulse wave
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 7.5))
                        path.addLine(to: CGPoint(x: 10, y: 7.5))
                        path.addLine(to: CGPoint(x: 15, y: 0))
                        path.addLine(to: CGPoint(x: 22, y: 15))
                        path.addLine(to: CGPoint(x: 28, y: 7.5))
                        path.addLine(to: CGPoint(x: 40, y: 7.5))
                    }
                    .stroke(DoomCyberTheme.electricCyan, lineWidth: 1.5)
                    .frame(width: 40, height: 15)

                    Rectangle()
                        .fill(DoomCyberTheme.electricCyan.opacity(0.4))
                        .frame(width: 50, height: 1.5)
                }
                .padding(.top, 4)
            }
            .frame(width: 220, alignment: .leading)
            .padding(.leading, 16)

            Spacer()

            // Center Column: Rotating Holographic Core with Pedestal Rings
            HolographicIntelligenceCoreView(diameter: 165)
                .padding(.vertical, 8)

            Spacer()

            // Right Column: System Status
            VStack(alignment: .trailing, spacing: 6) {
                Text("SYSTEM STATUS")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(DoomCyberTheme.restrainedSilver)

                Text(model.status == .ready ? "OPERATIONAL" : "ATTENTION NEEDED")
                    .font(.system(size: 19, weight: .black, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(
                        model.status == .ready
                            ? DoomCyberTheme.operationalEmerald
                            : DoomCyberTheme.standbyAmber
                    )
                    .shadow(
                        color: (model.status == .ready ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber).opacity(0.6),
                        radius: 8
                    )

                // Cyan horizontal status bar with terminal tick
                HStack(spacing: 2) {
                    Rectangle()
                        .fill(DoomCyberTheme.electricCyan.opacity(0.3))
                        .frame(width: 80, height: 1.5)
                    Rectangle()
                        .fill(DoomCyberTheme.electricCyan)
                        .frame(width: 30, height: 1.5)
                }
                .padding(.top, 4)
            }
            .frame(width: 220, alignment: .trailing)
            .padding(.trailing, 16)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .holographicCard(cornerRadius: 12, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }

    // MARK: - 4. Quick Access Commands

    private var quickAccessCommandsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(DoomCyberTheme.electricCyan)

                Text("QUICK ACCESS COMMANDS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(DoomCyberTheme.electricCyan)
            }
            .padding(.leading, 2)

            HStack(spacing: 12) {
                quickAccessButton(
                    title: "Manage Providers",
                    icon: "server.rack",
                    section: .providers,
                    isHighlighted: true
                )

                quickAccessButton(
                    title: "Model Library",
                    icon: "cube.fill",
                    section: .modelLibrary,
                    isHighlighted: false
                )

                quickAccessButton(
                    title: "Permissions",
                    icon: "shield",
                    section: .permissions,
                    isHighlighted: false
                )

                quickAccessButton(
                    title: "Diagnostics",
                    icon: "waveform.path.ecg",
                    section: .diagnostics,
                    isHighlighted: false
                )

                quickAccessButton(
                    title: "Shortcuts",
                    icon: "command",
                    section: .settings,
                    isHighlighted: false
                )
            }
        }
    }

    private func quickAccessButton(
        title: String,
        icon: String,
        section: MainWindowModel.ControlCenterSection,
        isHighlighted: Bool
    ) -> some View {
        QuickCommandButton(
            title: title,
            icon: icon,
            isHighlighted: isHighlighted,
            action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    model.setControlCenterSection(section)
                }
            }
        )
    }

    // MARK: - 5. Recent Operational Activity

    private var recentOperationalActivitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header Bar
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DoomCyberTheme.electricCyan)

                    Text("RECENT OPERATIONAL ACTIVITY")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                }

                Spacer()

                HStack(spacing: 5) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9))
                    Text("STRICT PRIVACY: TELEMETRY ONLY")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(DoomCyberTheme.electricCyan)
            }

            // Body Container with Holographic 3D Waveform Mesh
            ZStack {
                // Background Holographic Undulating Waveform
                HolographicWaveformView(height: 85, isTransmitting: true)
                    .padding(.horizontal, 24)

                // Left & Right Cyber HUD Bracket Accents
                HStack {
                    Text("[")
                        .font(.system(size: 32, weight: .ultraLight, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.electricCyan.opacity(0.6))
                        .padding(.leading, 12)

                    Spacer()

                    Text("]")
                        .font(.system(size: 32, weight: .ultraLight, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.electricCyan.opacity(0.6))
                        .padding(.trailing, 12)
                }

                // Centered Message or Real Telemetry Overlay
                if model.recentRoutingEvents.isEmpty {
                    VStack(spacing: 4) {
                        Text("No operational telemetry recorded yet.")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.white)

                        Text("Routing decisions, latency records, and failover actions will appear here in real-time.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
                    }
                } else {
                    HStack(spacing: 12) {
                        ForEach(model.recentRoutingEvents.prefix(4)) { event in
                            let providerName = event.winningProvider?.displayName ?? event.initialProvider.displayName
                            let latencyMs = Int(event.durationSeconds * 1000)

                            HStack(spacing: 6) {
                                Circle()
                                    .fill(event.isSuccess ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.errorCrimson)
                                    .frame(width: 6, height: 6)

                                Text(providerName.uppercased())
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(Color.white)

                                Text("\(latencyMs)ms")
                                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                                    .foregroundStyle(DoomCyberTheme.icyBlue)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(DoomCyberTheme.darkGraphite.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(DoomCyberTheme.electricCyan.opacity(0.25), lineWidth: 1)
                            )
                        }
                    }
                }
            }
            .frame(height: 95)
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }
}

/// A futuristic quick access command button with hover illumination.
private struct QuickCommandButton: View {
    let title: String
    let icon: String
    let isHighlighted: Bool
    let action: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(
                        isHighlighted || isHovered
                            ? DoomCyberTheme.electricCyan
                            : DoomCyberTheme.restrainedSilver
                    )
                    .shadow(
                        color: (isHighlighted || isHovered) ? DoomCyberTheme.electricCyan.opacity(0.8) : Color.clear,
                        radius: 5
                    )

                Text(title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(
                        isHighlighted || isHovered
                            ? Color.white
                            : DoomCyberTheme.restrainedSilver
                    )
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        isHighlighted
                            ? DoomCyberTheme.elevatedGraphite.opacity(0.95)
                            : (isHovered ? DoomCyberTheme.elevatedGraphite.opacity(0.8) : DoomCyberTheme.darkGraphite.opacity(0.75))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(
                        isHighlighted
                            ? DoomCyberTheme.electricCyan
                            : (isHovered ? DoomCyberTheme.electricCyan.opacity(0.75) : DoomCyberTheme.electricCyan.opacity(0.2)),
                        lineWidth: isHighlighted ? 1.5 : 1
                    )
            )
            .shadow(
                color: isHighlighted ? DoomCyberTheme.electricCyan.opacity(0.35) : Color.clear,
                radius: 8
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
