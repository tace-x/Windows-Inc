import SwiftUI
import DoomCore

/// Horizontal provider-routing pipeline matching the reference interface:
/// "● Active Primary" header, Google Gemini with glowing emerald border, Groq, FreeLLMAPI,
/// and emerald double-arrow connection chevrons ">>".
@MainActor
public struct ProviderPriorityPipelineView: View {
    @Bindable public var model: MainWindowModel

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header: "● Active Primary"
            HStack(spacing: 6) {
                Circle()
                    .fill(DoomCarbonEmeraldTheme.primaryEmerald)
                    .frame(width: 6, height: 6)
                    .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.6), radius: 3)

                Text("Active Primary")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
            }
            .padding(.leading, 2)

            // Horizontal Pipeline of Provider Cards
            HStack(spacing: 0) {
                let priorityList = model.providerPriority

                ForEach(Array(priorityList.enumerated()), id: \.element) { index, provider in
                    providerCardView(provider: provider)

                    if index < priorityList.count - 1 {
                        let nextProvider = priorityList[index + 1]
                        let isSourceActive = (model.activeProviderID == provider)
                        let isSourceReady = (model.providerStates[provider]?.hasKey == true && model.providerStates[provider]?.config.isEnabled == true)
                        let isTargetEnabled = (model.providerStates[nextProvider]?.config.isEnabled == true)
                        let isFailoverRoute = model.isFailoverEnabled && isSourceActive && isSourceReady && isTargetEnabled

                        TravellingChevronConnector(isActiveRoute: isFailoverRoute)
                            .frame(width: 40)
                    }
                }

                Spacer()
            }
        }
    }

    // MARK: - Provider Card

    private func providerCardView(provider: ProviderID) -> some View {
        ProviderCardButton(
            provider: provider,
            isActive: model.activeProviderID == provider,
            cardState: model.providerStates[provider],
            onSelect: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    model.setActiveProvider(provider)
                }
            }
        )
    }

    // MARK: - Brand Icons

    @ViewBuilder
    private func providerBrandIcon(for provider: ProviderID) -> some View {
        switch provider {
        case .gemini:
            // Google G stylized icon with signature brand colors
            ZStack {
                Circle()
                    .fill(Color(red: 0.10, green: 0.12, blue: 0.11))
                    .frame(width: 24, height: 24)

                Text("G")
                    .font(.system(size: 13.5, weight: .black, design: .rounded))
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
                .foregroundStyle(Color(red: 0.96, green: 0.33, blue: 0.13))
                .frame(width: 24, height: 24)

        case .freeLLMAPI:
            // Stacked Layers
            Image(systemName: "square.3.layers.3d")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                .frame(width: 24, height: 24)
        }
    }
}

/// Dedicated provider card button with interactive hover, smooth spring sizing, and distinct active vs fallback states.
private struct ProviderCardButton: View {
    let provider: ProviderID
    let isActive: Bool
    let cardState: ProviderCardState?
    let onSelect: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        let hasKey = cardState?.hasKey ?? false
        let isEnabled = cardState?.config.isEnabled ?? true
        let selectedModel = cardState?.config.selectedModel ?? provider.defaultModelID

        let statusColor: Color = {
            if !isEnabled { return DoomCarbonEmeraldTheme.mutedText }
            if !hasKey { return DoomCarbonEmeraldTheme.warning }
            return isActive ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.warning
        }()

        Button(action: onSelect) {
            HStack(spacing: 12) {
                // Provider Brand Icon
                providerBrandIcon(for: provider)

                // Provider Name & Model
                VStack(alignment: .leading, spacing: 2) {
                    Text(provider.displayName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        .lineLimit(1)

                    if isActive {
                        Text(selectedModel.replacingOccurrences(of: "models/", with: ""))
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer()

                // Status Indicator Dot with subtle pulse when active
                Circle()
                    .fill(statusColor)
                    .frame(width: 6, height: 6)
                    .shadow(color: statusColor.opacity(isActive ? 0.8 : 0.4), radius: isActive ? 4 : 2)
            }
            .padding(.horizontal, 14)
            .frame(width: isActive ? 210 : 175, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isHovered ? DoomCarbonEmeraldTheme.elevatedSurface : DoomCarbonEmeraldTheme.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(
                        isActive
                            ? DoomCarbonEmeraldTheme.primaryEmerald
                            : (isHovered ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.4) : DoomCarbonEmeraldTheme.border),
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
            .shadow(
                color: isActive
                    ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.35)
                    : (isHovered ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.10) : Color.clear),
                radius: isActive ? 8 : 4
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .help("Click to set \(provider.displayName) as active primary")
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isActive)
        .animation(.easeInOut(duration: 0.2), value: isHovered)
    }

    @ViewBuilder
    private func providerBrandIcon(for provider: ProviderID) -> some View {
        switch provider {
        case .gemini:
            ZStack {
                Circle()
                    .fill(Color(red: 0.10, green: 0.12, blue: 0.11))
                    .frame(width: 24, height: 24)

                Text("G")
                    .font(.system(size: 13.5, weight: .black, design: .rounded))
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
            Image(systemName: "infinity")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color(red: 0.96, green: 0.33, blue: 0.13))
                .frame(width: 24, height: 24)

        case .freeLLMAPI:
            Image(systemName: "square.3.layers.3d")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                .frame(width: 24, height: 24)
        }
    }
}

/// Travelling double-chevron connector indicating active failover routing.
/// When active, a subtle green indicator flows along the connection.
private struct TravellingChevronConnector: View {
    let isActiveRoute: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if isActiveRoute && !reduceMotion {
            TimelineView(.animation) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let progress = (time.truncatingRemainder(dividingBy: 1.6)) / 1.6

                ZStack {
                    // Double chevron with bright emerald styling
                    Image(systemName: "chevron.right.2")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                        .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.4), radius: 2)

                    // Small travelling green indicator dot moving left to right
                    Circle()
                        .fill(DoomCarbonEmeraldTheme.brightEmerald)
                        .frame(width: 3.5, height: 3.5)
                        .shadow(color: DoomCarbonEmeraldTheme.brightEmerald, radius: 3)
                        .offset(x: -14.0 + 28.0 * progress)
                        .opacity(sin(progress * .pi)) // gentle fade-in and fade-out at edges
                }
            }
        } else {
            // Static chevron
            Image(systemName: "chevron.right.2")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(isActiveRoute ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.border)
                .shadow(color: isActiveRoute ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.3) : Color.clear, radius: 2)
        }
    }
}
