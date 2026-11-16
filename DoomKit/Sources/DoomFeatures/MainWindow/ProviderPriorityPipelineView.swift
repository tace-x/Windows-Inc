import SwiftUI
import DoomCore

/// Futuristic horizontal provider-routing visualization showing active provider,
/// availability, priority order, selected models, and animated failover data conduits.
@MainActor
public struct ProviderPriorityPipelineView: View {
    @Bindable public var model: MainWindowModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var conduitPhase: CGFloat = 0

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            // Header Bar
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.branch")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DoomCyberTheme.electricCyan)

                    Text("PROVIDER ROUTING PIPELINE // PRIORITY STACK")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.8)
                        .foregroundStyle(DoomCyberTheme.electricCyan)
                }

                Spacer()

                // Failover Status Badge
                HStack(spacing: 5) {
                    Circle()
                        .fill(model.isFailoverEnabled ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber)
                        .frame(width: 6, height: 6)
                        .shadow(
                            color: (model.isFailoverEnabled ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber).opacity(0.8),
                            radius: 4
                        )

                    Text(model.isFailoverEnabled ? "AUTO-FAILOVER: ARMED" : "AUTO-FAILOVER: STANDBY")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(model.isFailoverEnabled ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    (model.isFailoverEnabled ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber).opacity(0.12)
                )
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            (model.isFailoverEnabled ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber).opacity(0.3),
                            lineWidth: 1
                        )
                )
            }

            // Horizontal Node Chain
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    let priorityList = model.providerPriority

                    ForEach(Array(priorityList.enumerated()), id: \.element) { index, provider in
                        providerNodeCard(provider: provider, index: index)

                        if index < priorityList.count - 1 {
                            animatedConduitLine(isArmed: model.isFailoverEnabled)
                                .frame(width: 44)
                        }
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 2)
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
        .onAppear {
            if !reduceMotion {
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    conduitPhase = 1.0
                }
            }
        }
    }

    // MARK: - Node Card

    private func providerNodeCard(provider: ProviderID, index: Int) -> some View {
        let isActive = (model.activeProviderID == provider)
        let cardState = model.providerStates[provider]
        let hasKey = cardState?.hasKey ?? false
        let isEnabled = cardState?.config.isEnabled ?? true
        let currentModel = cardState?.config.selectedModel ?? provider.defaultModelID

        let statusColor: Color = {
            if !isEnabled { return DoomCyberTheme.mutedSteel }
            if !hasKey { return DoomCyberTheme.standbyAmber }
            return isActive ? DoomCyberTheme.electricCyan : DoomCyberTheme.operationalEmerald
        }()

        let statusText: String = {
            if !isEnabled { return "DISABLED" }
            if !hasKey { return "KEY NEEDED" }
            return isActive ? "ACTIVE ROUTE" : "HOT STANDBY"
        }()

        return Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                model.setActiveProvider(provider)
            }
        }) {
            VStack(alignment: .leading, spacing: 6) {
                // Top Tag: Priority Rank & Status Dot
                HStack {
                    Text(String(format: "#%02d", index + 1))
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundStyle(isActive ? DoomCyberTheme.electricCyan : DoomCyberTheme.restrainedSilver)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(
                            (isActive ? DoomCyberTheme.electricCyan : DoomCyberTheme.darkGraphite).opacity(0.25)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 3))

                    Spacer()

                    HStack(spacing: 4) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 5, height: 5)
                            .shadow(color: statusColor.opacity(0.8), radius: 3)

                        Text(statusText)
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(statusColor)
                    }
                }

                // Provider Name
                Text(provider.displayName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(isActive ? Color.white : DoomCyberTheme.restrainedSilver)
                    .lineLimit(1)

                // Selected Model Pill
                HStack(spacing: 4) {
                    Image(systemName: "cpu")
                        .font(.system(size: 9))
                        .foregroundStyle(DoomCyberTheme.icyBlue)

                    Text(currentModel)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)
                        .lineLimit(1)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(Color.black.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .frame(width: 172)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        isActive
                            ? DoomCyberTheme.elevatedGraphite.opacity(0.95)
                            : DoomCyberTheme.darkGraphite.opacity(0.7)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isActive
                            ? DoomCyberTheme.electricCyan.opacity(0.75)
                            : DoomCyberTheme.icyBlue.opacity(0.2),
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
            .shadow(
                color: isActive ? DoomCyberTheme.electricCyan.opacity(0.2) : Color.clear,
                radius: 8
            )
        }
        .buttonStyle(.plain)
        .help("Click to select \(provider.displayName) as active provider")
    }

    // MARK: - Animated Conduit Line

    private func animatedConduitLine(isArmed: Bool) -> some View {
        ZStack {
            // Static background conduit track
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            DoomCyberTheme.electricCyan.opacity(0.4),
                            DoomCyberTheme.icyBlue.opacity(0.2),
                            DoomCyberTheme.electricCyan.opacity(0.4)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 2)

            // Flowing cyan energy pulse
            if isArmed && !reduceMotion {
                Circle()
                    .fill(DoomCyberTheme.electricCyan)
                    .frame(width: 6, height: 6)
                    .shadow(color: DoomCyberTheme.electricCyan, radius: 4)
                    .offset(x: -20 + (40 * conduitPhase))

                // Direction chevron
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(DoomCyberTheme.electricCyan.opacity(0.8))
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(DoomCyberTheme.mutedSteel)
            }
        }
    }
}
