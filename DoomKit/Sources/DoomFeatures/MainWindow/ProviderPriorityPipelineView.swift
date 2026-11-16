import SwiftUI
import DoomCore

/// Futuristic horizontal provider-routing visualization matching the reference interface.
/// Features the `▲ ACTIVE PRIMARY` badge, glowing cyan active card, provider icons (Gemini, Groq, FreeLLMAPI),
/// selected models, and animated `>>>` connection chevrons.
@MainActor
public struct ProviderPriorityPipelineView: View {
    @Bindable public var model: MainWindowModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chevronPhase: Int = 0

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        HStack(spacing: 0) {
            let priorityList = model.providerPriority

            ForEach(Array(priorityList.enumerated()), id: \.element) { index, provider in
                VStack(alignment: .leading, spacing: 3) {
                    // Active Primary Marker Label
                    if model.activeProviderID == provider {
                        HStack(spacing: 3) {
                            Image(systemName: "arrowtriangle.up.fill")
                                .font(.system(size: 7))
                            Text("ACTIVE PRIMARY")
                                .font(.system(size: 8, weight: .black, design: .monospaced))
                                .tracking(1.0)
                        }
                        .foregroundStyle(DoomCyberTheme.electricCyan)
                        .padding(.leading, 6)
                        .transition(.opacity)
                    } else {
                        // Invisible placeholder for height alignment
                        Text(" ")
                            .font(.system(size: 8, weight: .black, design: .monospaced))
                    }

                    providerCardView(provider: provider, index: index)
                }

                if index < priorityList.count - 1 {
                    VStack {
                        Spacer().frame(height: 14)
                        chevronConnector
                            .frame(width: 48)
                    }
                }
            }

            Spacer()
        }
        .padding(.horizontal, 4)
        .onAppear {
            if !reduceMotion {
                withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) {
                    chevronPhase = 1
                }
            }
        }
    }

    // MARK: - Provider Card

    private func providerCardView(provider: ProviderID, index: Int) -> some View {
        let isActive = (model.activeProviderID == provider)
        let cardState = model.providerStates[provider]
        let hasKey = cardState?.hasKey ?? false
        let isEnabled = cardState?.config.isEnabled ?? true
        let selectedModel = cardState?.config.selectedModel ?? provider.defaultModelID

        let statusColor: Color = {
            if !isEnabled { return DoomCyberTheme.mutedSteel }
            if !hasKey { return DoomCyberTheme.standbyAmber }
            return isActive ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.electricCyan
        }()

        return Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                model.setActiveProvider(provider)
            }
        }) {
            HStack(spacing: 10) {
                // Provider Brand Icon
                providerBrandIcon(for: provider)

                // Provider Name & Model
                VStack(alignment: .leading, spacing: 2) {
                    Text(provider.displayName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isActive ? Color.white : DoomCyberTheme.restrainedSilver)
                        .lineLimit(1)

                    if isActive {
                        Text(selectedModel)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(DoomCyberTheme.icyBlue.opacity(0.85))
                            .lineLimit(1)
                    }
                }

                Spacer()

                // Status Indicator Dot or Active Badge
                if isActive {
                    Image(systemName: "arrowtriangle.up.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(DoomCyberTheme.operationalEmerald)
                        .padding(.trailing, 2)
                } else {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                        .shadow(color: statusColor.opacity(0.7), radius: 3)
                }
            }
            .frame(width: isActive ? 200 : 165, height: 46)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        isActive
                            ? DoomCyberTheme.elevatedGraphite.opacity(0.95)
                            : DoomCyberTheme.darkGraphite.opacity(0.75)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(
                        isActive
                            ? DoomCyberTheme.electricCyan
                            : DoomCyberTheme.electricCyan.opacity(0.2),
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
            .shadow(
                color: isActive ? DoomCyberTheme.electricCyan.opacity(0.4) : Color.clear,
                radius: 10
            )
        }
        .buttonStyle(.plain)
        .help("Click to set \(provider.displayName) as active primary")
    }

    // MARK: - Brand Icons

    @ViewBuilder
    private func providerBrandIcon(for provider: ProviderID) -> some View {
        switch provider {
        case .gemini:
            // Google G stylized icon
            ZStack {
                Circle()
                    .fill(Color(red: 0.12, green: 0.16, blue: 0.24))
                    .frame(width: 24, height: 24)

                Text("G")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.26, green: 0.52, blue: 0.96),
                                Color(red: 0.92, green: 0.26, blue: 0.21),
                                Color(red: 0.98, green: 0.73, blue: 0.01),
                                Color(red: 0.20, green: 0.66, blue: 0.33)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }

        case .groq:
            // Orange Infinity Loop
            Image(systemName: "infinity")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(DoomCyberTheme.groqOrange)
                .frame(width: 24, height: 24)

        case .freeLLMAPI:
            // Stacked Layers
            Image(systemName: "square.3.layers.3d")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DoomCyberTheme.electricCyan)
                .frame(width: 24, height: 24)
        }
    }

    // MARK: - Animated Chevron Connector

    private var chevronConnector: some View {
        HStack(spacing: 2) {
            ForEach(0..<3) { i in
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(
                        reduceMotion
                            ? DoomCyberTheme.electricCyan.opacity(0.6)
                            : DoomCyberTheme.electricCyan.opacity(i == chevronPhase ? 1.0 : 0.4)
                    )
            }
        }
        .shadow(color: DoomCyberTheme.electricCyan.opacity(0.4), radius: 3)
    }
}
