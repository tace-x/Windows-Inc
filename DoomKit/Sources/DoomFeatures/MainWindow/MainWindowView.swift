import SwiftUI
import DoomCore

@MainActor
public struct MainWindowView: View {
    @Bindable public var model: MainWindowModel
    public var onCopyReport: ((String) -> Void)?
    public var onOpenInSafari: (() -> Void)?

    @State private var replacingKeyProviders: Set<ProviderID> = []
    @State private var keyInputs: [ProviderID: String] = [:]
    @State private var freeLLMAPIBaseURL: String = "http://localhost:3001/v1"
    @State private var providerToRemoveKey: ProviderID? = nil
    @State private var isSystemSettingsExpanded: Bool = false
    @State private var isResetAllConfirmationPresented: Bool = false
    @State private var serviceToReset: ManagedPermissionItem? = nil

    public init(
        model: MainWindowModel,
        onCopyReport: ((String) -> Void)? = nil,
        onOpenInSafari: (() -> Void)? = nil
    ) {
        self.model = model
        self.onCopyReport = onCopyReport
        self.onOpenInSafari = onOpenInSafari
    }

    public var body: some View {
        ZStack {
            holographicGridBackground

            HStack(spacing: 0) {
                // 1. Futuristic Left Cyber Sidebar
                cyberSidebar

                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.border)
                    .frame(width: 1)

                // 2. Main Content Column
                VStack(spacing: 0) {
                    // Minimal Top Cyber Header
                    cyberTopHeader

                    Rectangle()
                        .fill(DoomCarbonEmeraldTheme.border)
                        .frame(height: 1)

                    // Active Section Scroll Area
                    ScrollView {
                        VStack(alignment: .leading, spacing: DoomTheme.Spacing.l) {
                            switch model.selectedSection {
                            case .overview:
                                CyberOverviewView(model: model)
                            case .providers:
                                providersSection
                            case .modelLibrary:
                                modelLibrarySection
                            case .intelligence, .autonomous:
                                autonomousSection
                            case .memory, .performance:
                                performanceSection
                            case .automation:
                                routingSection
                            case .diagnostics:
                                diagnosticsSection
                            case .permissions:
                                PermissionControlCenterView(
                                    model: model,
                                    onResetAll: {
                                        isResetAllConfirmationPresented = true
                                    },
                                    onResetSingle: { item in
                                        serviceToReset = item
                                    }
                                )
                            case .settings, .workspace:
                                DoomSettingsView(
                                    model: model,
                                    onOpenPrivacyNotice: {
                                        model.isPrivacySheetPresented = true
                                    }
                                )
                            case .routing:
                                routingSection
                            case .geminiWeb:
                                geminiWebSection
                            }
                        }
                        .padding(DoomTheme.Spacing.l)
                    }
                }
            }

            // Startup animation overlay
            if model.isStartupSequenceActive {
                DoomStartupSequenceView {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        model.isStartupSequenceActive = false
                    }
                }
                .transition(.opacity)
                .zIndex(100)
            }
        }
        .frame(minWidth: 780, minHeight: 560)
        // STRICT THEME ISOLATION: Main window is permanently dark
        .preferredColorScheme(.dark)
        .sheet(isPresented: $model.isPrivacySheetPresented) {
            PrivacyNoticeView(
                onUnderstand: {
                    model.acknowledgePrivacyNotice()
                },
                onDismiss: {
                    model.isPrivacySheetPresented = false
                }
            )
        }
        .sheet(isPresented: $model.isExportDiagnosticsSheetPresented) {
            diagnosticsExportSheet
        }
        .confirmationDialog(
            "Reset all \(BrandIdentity.appName) macOS permissions?",
            isPresented: $isResetAllConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Reset All Permissions", role: .destructive) {
                Task {
                    await model.resetAllPermissions()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will invoke macOS tccutil to reset Accessibility, Screen Recording, Input Monitoring, and Automation permissions for \(BrandIdentity.appName). You will need to re-grant permissions when requested by macOS. Application data, API keys, and preferences will NOT be deleted.")
        }
        .confirmationDialog(
            "Reset \(serviceToReset?.displayName ?? "Permission") for \(BrandIdentity.appName)?",
            isPresented: Binding(
                get: { serviceToReset != nil },
                set: { if !$0 { serviceToReset = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Reset \(serviceToReset?.displayName ?? "Permission")", role: .destructive) {
                if let item = serviceToReset {
                    Task {
                        await model.resetSinglePermission(item)
                        serviceToReset = nil
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                serviceToReset = nil
            }
        } message: {
            Text("This will invoke macOS tccutil to reset \(serviceToReset?.displayName ?? "this service") for \(BrandIdentity.appName). You will need to re-grant permission when requested by macOS. Application data will NOT be deleted.")
        }
        .confirmationDialog(
            "Remove the API key from this Mac?",
            isPresented: $model.isRemoveKeyAlertPresented,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                if let provider = providerToRemoveKey {
                    Task {
                        await model.removeAPIKey(for: provider)
                        providerToRemoveKey = nil
                    }
                } else {
                    Task {
                        await model.removeAPIKey()
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                providerToRemoveKey = nil
            }
        }
        .confirmationDialog(
            "Clear all operational analytics data?",
            isPresented: $model.isClearAnalyticsDialogPresented,
            titleVisibility: .visible
        ) {
            Button("Clear Analytics", role: .destructive) {
                Task {
                    await model.clearAnalytics()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently remove all local latency, token count, and routing telemetry records. This action cannot be undone.")
        }
        .confirmationDialog(
            "Clear Gemini Web session data?",
            isPresented: $model.isClearGeminiSessionAlertPresented,
            titleVisibility: .visible
        ) {
            Button("Clear Session", role: .destructive) {
                Task {
                    await model.clearGeminiSession()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove cookies and local website storage for gemini.google.com. You may need to sign in again.")
        }
        .task {
            await model.refresh()
            if let config = model.providerStates[.freeLLMAPI]?.config {
                freeLLMAPIBaseURL = config.customBaseURL ?? config.effectiveBaseURL.absoluteString
            }
        }
    }

    // MARK: - Holographic Background

    private var holographicGridBackground: some View {
        DoomCarbonEmeraldTheme.primaryBackground
            .ignoresSafeArea()
    }

    // MARK: - Carbon Black & Emerald Sidebar

    private var cyberSidebar: some View {
        VStack(spacing: 0) {
            // Brand Header matching centralized Windows Inc title
            HStack(spacing: 12) {
                DoomLogoView(size: 36, showGlow: false, cornerRadius: 8)

                if model.isSidebarExpanded {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DoomBrand.name)
                            .font(.system(size: 16, weight: .heavy))
                            .tracking(1.2)
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                        Text(DoomBrand.subtitle)
                            .font(.system(size: 7.5, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                    }
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                }

                Spacer()
            }
            .padding(.horizontal, model.isSidebarExpanded ? 16 : 8)
            .padding(.vertical, 14)

            // Navigation Items List
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(MainWindowModel.ControlCenterSection.sidebarSections) { section in
                        CyberSidebarItemButton(
                            section: section,
                            isSelected: model.selectedSection == section,
                            isExpanded: model.isSidebarExpanded,
                            action: {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    model.setControlCenterSection(section)
                                }
                            }
                        )
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, model.isSidebarExpanded ? 10 : 4)
            }

            Spacer()

            // Sidebar Footer: DOOM v1.0 / CYBER OS matching reference
            if model.isSidebarExpanded {
                HStack(spacing: 8) {
                    Circle()
                        .fill(DoomCarbonEmeraldTheme.primaryEmerald)
                        .frame(width: 7, height: 7)
                        .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.6), radius: 3)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(DoomBrand.systemVersion)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text(BrandIdentity.developerName)
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(DoomCarbonEmeraldTheme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .frame(width: model.isSidebarExpanded ? 210 : 56)
        .background(DoomCarbonEmeraldTheme.secondaryBackground)
    }

    // MARK: - Carbon Black & Emerald Top Header

    private var cyberTopHeader: some View {
        HStack(spacing: DoomTheme.Spacing.m) {
            // Breadcrumbs: // DOOM / OVERVIEW
            HStack(spacing: 6) {
                Text("// \(DoomBrand.name.uppercased()) /")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Text(model.selectedSection.rawValue.uppercased())
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
            }

            Spacer()

            // Active Provider Pill
            HStack(spacing: 6) {
                Circle()
                    .fill(DoomCarbonEmeraldTheme.primaryEmerald)
                    .frame(width: 6, height: 6)
                    .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.6), radius: 3)

                Text(model.activeProviderID.displayName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                if model.isFailoverEnabled {
                    Text("· Auto-Failover")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(DoomCarbonEmeraldTheme.cardSurface)
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
            )

            // Floating Panel Theme Switcher Button
            Button(action: {
                let nextTheme: AppTheme = (model.panelTheme == .dark ? .light : .dark)
                model.setPanelTheme(nextTheme)
            }) {
                Image(systemName: model.panelTheme == .dark ? "moon.fill" : "sun.max.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    .frame(width: 28, height: 28)
                    .background(DoomCarbonEmeraldTheme.cardSurface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Toggle Floating Panel Theme (Dark / Light)")
            .accessibilityLabel("Toggle Floating Panel Theme")

            // Settings Shortcut Button
            Button(action: {
                model.setControlCenterSection(.settings)
            }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    .frame(width: 28, height: 28)
                    .background(DoomCarbonEmeraldTheme.cardSurface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Open Settings")
            .accessibilityLabel("Open Settings")
        }
        .padding(.horizontal, DoomTheme.Spacing.l)
        .padding(.vertical, 8)
        .background(DoomCarbonEmeraldTheme.secondaryBackground)
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)

            Text(model.statusText)
                .font(.caption2)
                .foregroundStyle(statusTextColor)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Overall status: \(model.statusText)")
    }

    private var statusColor: Color {
        switch model.status {
        case .ready: return DoomCarbonEmeraldTheme.primaryEmerald
        case .setupNeeded: return DoomCarbonEmeraldTheme.warning
        case .degraded: return DoomCarbonEmeraldTheme.warning
        }
    }

    private var statusTextColor: Color {
        switch model.status {
        case .ready: return DoomCarbonEmeraldTheme.brightEmerald
        case .setupNeeded: return DoomCarbonEmeraldTheme.warning
        case .degraded: return DoomCarbonEmeraldTheme.warning
        }
    }

    // MARK: - 1. OVERVIEW SECTION

    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            // Top KPI Cards
            HStack(spacing: DoomTheme.Spacing.m) {
                let configuredCount = ProviderID.allCases.filter { model.providerStates[$0]?.hasKey == true }.count
                overviewKpiCard(
                    title: "Configured Providers",
                    value: "\(configuredCount) / \(ProviderID.allCases.count)",
                    subtitle: "Keys stored in Keychain",
                    icon: "key.fill",
                    accentColor: DoomCarbonEmeraldTheme.brightEmerald
                )

                overviewKpiCard(
                    title: "Active Primary",
                    value: model.activeProviderID.displayName,
                    subtitle: "Receives new requests first",
                    icon: "sparkles",
                    accentColor: DoomCarbonEmeraldTheme.brightEmerald
                )

                overviewKpiCard(
                    title: "Failover Engine",
                    value: model.isFailoverEnabled ? "Active" : "Disabled",
                    subtitle: model.isFailoverEnabled ? "Auto-failover enabled" : "Halts on first failure",
                    icon: "arrow.triangle.branch",
                    accentColor: model.isFailoverEnabled ? DoomCarbonEmeraldTheme.brightEmerald : DoomCarbonEmeraldTheme.warning
                )
            }

            // Active Priority Chain Card
            cardContainer {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                    Text("ACTIVE ROUTING SEQUENCE")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)

                    HStack(spacing: DoomTheme.Spacing.s) {
                        ForEach(Array(model.providerPriority.enumerated()), id: \.element) { index, provider in
                            let isPrimary = (index == 0)
                            let isEnabled = model.providerStates[provider]?.config.isEnabled ?? false

                            HStack(spacing: 6) {
                                Text("\(index + 1)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(isPrimary ? Color.black : DoomCarbonEmeraldTheme.primaryText)
                                    .frame(width: 16, height: 16)
                                    .background(isPrimary ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.elevatedSurface)
                                    .clipShape(Circle())

                                Text(provider.displayName)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(isEnabled ? DoomCarbonEmeraldTheme.primaryText : DoomCarbonEmeraldTheme.mutedText)

                                if !isEnabled {
                                    Text("OFF")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.warning)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(DoomCarbonEmeraldTheme.cardSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 6))

                            if index < model.providerPriority.count - 1 {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.border)
                            }
                        }
                        Spacer()
                    }
                }
            }

            // Real-Time Provider Health Matrix
            cardContainer {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                    Text("PROVIDER HEALTH & CONNECTIVITY")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)

                    VStack(spacing: DoomTheme.Spacing.s) {
                        ForEach(ProviderID.allCases, id: \.self) { provider in
                            let state = model.providerStates[provider] ?? ProviderCardState(config: .defaultConfiguration(for: provider))
                            HStack(spacing: DoomTheme.Spacing.m) {
                                Image(systemName: providerIconName(for: provider))
                                    .font(.system(size: 14))
                                    .foregroundStyle(provider == model.activeProviderID ? DoomCarbonEmeraldTheme.brightEmerald : DoomCarbonEmeraldTheme.secondaryText)
                                    .frame(width: 20)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(provider.displayName)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                                        if provider == model.activeProviderID {
                                            Text("PRIMARY")
                                                .font(.system(size: 9, weight: .bold))
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.2))
                                                .foregroundStyle(DoomCarbonEmeraldTheme.brightEmerald)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    Text("Selected: \(state.config.selectedModel)")
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                                }

                                Spacer()

                                if let latency = state.config.lastLatencySeconds {
                                    Text("\(String(format: "%.2f", latency))s")
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                                }

                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(connectionStatusColor(state.connectionStatus))
                                        .frame(width: 6, height: 6)
                                    Text(state.connectionStatus.displayName)
                                        .font(.caption2)
                                        .foregroundStyle(connectionStatusTextColor(state.connectionStatus))
                                }
                            }
                            .padding(.vertical, 4)
                            if provider != ProviderID.allCases.last {
                                Divider().background(DoomCarbonEmeraldTheme.border.opacity(0.4))
                            }
                        }
                    }
                }
            }

            // Quick Telemetry Summary
            if let summary = model.analyticsSummary, summary.totalRequests > 0 {
                cardContainer {
                    VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                        HStack {
                            Text("TELEMETRY SNAPSHOT")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                            Spacer()
                            Button("View Detailed Performance →") {
                                model.setControlCenterSection(.performance)
                            }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(DoomCarbonEmeraldTheme.brightEmerald)
                        }

                        HStack(spacing: DoomTheme.Spacing.l) {
                            statItem(title: "Total Requests", value: "\(summary.totalRequests)")
                            if let rate = summary.successRate {
                                statItem(title: "Success Rate", value: "\(String(format: "%.1f", rate * 100))%")
                            }
                            if let lat = summary.averageLatencySeconds {
                                statItem(title: "Avg Latency", value: "\(String(format: "%.2f", lat))s")
                            }
                            statItem(title: "Failover Events", value: "\(summary.failoverCount)")
                        }
                    }
                }
            }
        }
    }

    private func overviewKpiCard(title: String, value: String, subtitle: String, icon: String, accentColor: Color) -> some View {
        cardContainer {
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                HStack {
                    Image(systemName: icon)
                        .foregroundStyle(accentColor)
                    Spacer()
                }
                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                    .lineLimit(1)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
            }
        }
    }

    private func statItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
            Text(title)
                .font(.caption2)
                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
        }
    }

    // MARK: - 2. PROVIDERS SECTION

    private var providersSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.PROVIDERS",
                title: "AI PROVIDER CONFIGURATION",
                subtitle: "Manage API keys, custom endpoints, and active models across all neural providers."
            )

            // Individual Provider Cards in Priority Order
            ForEach(Array(model.providerPriority.enumerated()), id: \.element) { index, provider in
                providerCard(for: provider, priorityRank: index)
            }
        }
    }

    @ViewBuilder
    private func providerCard(for provider: ProviderID, priorityRank: Int) -> some View {
        let state = model.providerStates[provider] ?? ProviderCardState(config: ProviderConfiguration.defaultConfiguration(for: provider))
        let isActive = (provider == model.activeProviderID)
        let isReplacing = replacingKeyProviders.contains(provider)

        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            providerHeaderView(provider: provider, state: state, isActive: isActive, priorityRank: priorityRank)

            if !state.config.isEnabled {
                Text("\(provider.displayName) is disabled and will be skipped during request routing.")
                    .font(.footnote)
                    .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
            } else {
                if state.config.consecutiveFailures > 0 || state.config.lastLatencySeconds != nil {
                    HStack(spacing: DoomTheme.Spacing.s) {
                        if state.config.consecutiveFailures > 0 {
                            Text("⚠️ \(state.config.consecutiveFailures) consecutive failure\(state.config.consecutiveFailures == 1 ? "" : "s")")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(DoomCarbonEmeraldTheme.warning)
                        }
                        if let latency = state.config.lastLatencySeconds {
                            Text("Last response: \(String(format: "%.2f", latency))s")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                        }
                        if let lastErr = state.config.lastErrorCategory {
                            Text("(\(lastErr))")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                                .lineLimit(1)
                        }
                    }
                }

                if provider == .freeLLMAPI {
                    providerBaseURLView(provider: provider)
                }
                providerAPIKeyView(provider: provider, state: state, isReplacing: isReplacing)
                providerModelView(provider: provider, state: state)
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(
            cornerRadius: 10,
            isHighlighted: isActive,
            highlightColor: DoomCarbonEmeraldTheme.primaryEmerald
        )
    }

    @ViewBuilder
    private func providerHeaderView(provider: ProviderID, state: ProviderCardState, isActive: Bool, priorityRank: Int) -> some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            Image(systemName: providerIconName(for: provider))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(isActive ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText)
                .frame(width: 20)

            Text(provider.displayName)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

            priorityRankBadge(priorityRank)

            HStack(spacing: 4) {
                Button(action: { model.moveProviderUp(provider) }) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(priorityRank > 0 ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText.opacity(0.3))
                        .frame(width: 20, height: 20)
                        .background(DoomCarbonEmeraldTheme.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .disabled(priorityRank == 0)
                .accessibilityLabel("Move \(provider.displayName) up in priority")

                Button(action: { model.moveProviderDown(provider) }) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(priorityRank < model.providerPriority.count - 1 ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText.opacity(0.3))
                        .frame(width: 20, height: 20)
                        .background(DoomCarbonEmeraldTheme.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .disabled(priorityRank >= model.providerPriority.count - 1)
                .accessibilityLabel("Move \(provider.displayName) down in priority")
            }

            connectionStatusBadge(for: state.connectionStatus)

            Spacer()

            Toggle("", isOn: Binding(
                get: { state.config.isEnabled },
                set: { model.setProviderEnabled($0, for: provider) }
            ))
            .toggleStyle(.switch)
            .tint(DoomCarbonEmeraldTheme.primaryEmerald)
            .controlSize(.small)
        }
    }

    private func priorityRankBadge(_ rank: Int) -> some View {
        switch rank {
        case 0:
            return CyberStatusBadge("1ST CHOICE (PRIMARY)", status: .operational)
        case 1:
            return CyberStatusBadge("FALLBACK 1", status: .standby)
        case 2:
            return CyberStatusBadge("FALLBACK 2", status: .info)
        default:
            return CyberStatusBadge("FALLBACK \(rank)", status: .info)
        }
    }

    private func connectionStatusBadge(for status: ProviderConnectionStatus) -> some View {
        let badgeStatus: CyberBadgeStatus
        switch status {
        case .connected:
            badgeStatus = .operational
        case .connecting, .rateLimited:
            badgeStatus = .standby
        case .serviceUnavailable, .networkUnavailable, .authenticationFailed, .invalidConfiguration, .unknownError:
            badgeStatus = .error
        case .notConfigured:
            badgeStatus = .info
        }
        return CyberStatusBadge(status.displayName.uppercased(), status: badgeStatus)
    }

    private func priorityRankBadgeText(_ rank: Int) -> String {
        switch rank {
        case 0: return "1ST CHOICE (PRIMARY)"
        case 1: return "FALLBACK 1"
        case 2: return "FALLBACK 2"
        default: return "FALLBACK \(rank)"
        }
    }

    private func priorityRankBadgeBackground(_ rank: Int) -> Color {
        switch rank {
        case 0: return DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.2)
        default: return DoomCarbonEmeraldTheme.elevatedSurface
        }
    }

    private func priorityRankBadgeForeground(_ rank: Int) -> Color {
        switch rank {
        case 0: return DoomCarbonEmeraldTheme.primaryEmerald
        default: return DoomCarbonEmeraldTheme.secondaryText
        }
    }

    @ViewBuilder
    private func providerBaseURLView(provider: ProviderID) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("BASE URL")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

            HStack(spacing: 8) {
                CyberTextField(
                    placeholder: ProviderID.freeLLMAPI.defaultBaseURL.absoluteString,
                    text: $freeLLMAPIBaseURL,
                    icon: "link"
                )

                CyberButton(title: "SAVE", icon: "checkmark", style: .primary) {
                    model.setCustomBaseURL(freeLLMAPIBaseURL, for: .freeLLMAPI)
                }

                if freeLLMAPIBaseURL != ProviderID.freeLLMAPI.defaultBaseURL.absoluteString {
                    CyberButton(title: "RESET", icon: "arrow.counterclockwise", style: .secondary) {
                        freeLLMAPIBaseURL = ProviderID.freeLLMAPI.defaultBaseURL.absoluteString
                        model.setCustomBaseURL("", for: .freeLLMAPI)
                    }
                }
            }

            Text("Default: http://localhost:3001/v1 (compatible with OpenAI-compatible proxies, Ollama, LocalAI)")
                .font(.system(size: 9.5))
                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
        }
    }

    @ViewBuilder
    private func providerAPIKeyView(provider: ProviderID, state: ProviderCardState, isReplacing: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("API CREDENTIAL")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

            if state.hasKey && !isReplacing {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                        Text("SAVED ENCRYPTED IN KEYCHAIN")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.35), lineWidth: 1)
                    )

                    Spacer()

                    CyberButton(
                        title: state.isTestingConnection ? "TESTING…" : "TEST CONNECTION",
                        icon: "waveform.path.ecg",
                        style: .secondary
                    ) {
                        Task {
                            await model.testConnection(for: provider)
                        }
                    }

                    CyberButton(
                        title: "REPLACE…",
                        icon: "key.fill",
                        style: .secondary
                    ) {
                        replacingKeyProviders.insert(provider)
                    }

                    CyberButton(
                        title: "REMOVE",
                        icon: "trash",
                        style: .destructive
                    ) {
                        providerToRemoveKey = provider
                        model.isRemoveKeyAlertPresented = true
                    }
                }

                if state.isTestingConnection {
                    HStack(spacing: DoomTheme.Spacing.xs) {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text("Verifying connection to \(provider.displayName)…")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                    }
                } else if let result = state.statusMessage {
                    Text(result)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(state.connectionStatus.isConnected ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.error)
                }
            } else {
                HStack(spacing: 8) {
                    CyberTextField(
                        placeholder: provider == .freeLLMAPI ? "API Key (optional for local gateway)" : "Paste your \(provider.displayName) API key",
                        text: Binding(
                            get: { keyInputs[provider] ?? "" },
                            set: { keyInputs[provider] = $0 }
                        ),
                        isSecure: true,
                        icon: "key.fill"
                    )

                    CyberButton(
                        title: "SAVE KEY",
                        icon: "lock.fill",
                        style: .primary
                    ) {
                        let key = keyInputs[provider] ?? ""
                        Task {
                            await model.saveAPIKey(key, for: provider)
                            replacingKeyProviders.remove(provider)
                            keyInputs[provider] = ""
                        }
                    }

                    if isReplacing {
                        CyberButton(
                            title: "CANCEL",
                            icon: "xmark",
                            style: .secondary
                        ) {
                            replacingKeyProviders.remove(provider)
                            keyInputs[provider] = ""
                        }
                    }
                }

                if let error = state.statusMessage {
                    Text(error)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.error)
                }
            }
        }
    }

    @ViewBuilder
    private func providerModelView(provider: ProviderID, state: ProviderCardState) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("MODEL SELECTION")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

                Spacer()

                if state.isLoadingModels {
                    ProgressView()
                        .scaleEffect(0.6)
                } else {
                    CyberButton(
                        title: "REFRESH MODELS",
                        icon: "arrow.clockwise",
                        style: .secondary
                    ) {
                        Task {
                            await model.fetchModels(for: provider)
                        }
                    }
                }
            }

            if !state.availableModels.isEmpty {
                Picker("Model", selection: Binding(
                    get: { state.config.selectedModel },
                    set: { model.setSelectedModel($0, for: provider) }
                )) {
                    ForEach(state.availableModels) { m in
                        Text(m.displayName).tag(m.id)
                    }
                }
                .pickerStyle(.menu)
            } else {
                Text("Selected: \(state.config.selectedModel)")
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
            }
        }
    }

    // MARK: - 3. MODEL LIBRARY SECTION

    private var modelLibrarySection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.MODELS",
                title: "NEURAL MODEL CATALOGUE",
                subtitle: "Browse models across Gemini, Groq, and FreeLLMAPI. Inspect context windows, capabilities, and active selections."
            )

            // Search & Filters Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                HStack(spacing: DoomTheme.Spacing.m) {
                    CyberTextField(
                        placeholder: "Search models by name or identifier...",
                        text: $model.modelSearchText,
                        icon: "magnifyingglass"
                    )

                    // Provider Filter Segment
                    Picker("Provider", selection: $model.modelProviderFilter) {
                        Text("All").tag(ProviderID?.none)
                        ForEach(ProviderID.allCases, id: \.self) { p in
                            Text(p.displayName).tag(ProviderID?.some(p))
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 280)
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Models List
            let models = model.filteredModels
            if models.isEmpty {
                VStack(spacing: DoomTheme.Spacing.s) {
                    Image(systemName: "cpu")
                        .font(.system(size: 28))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                    Text(model.modelSearchText.isEmpty ? "No models loaded yet. Open Providers tab to refresh models." : "No models match your search.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DoomTheme.Spacing.l)
                .carbonCard(cornerRadius: 10)
            } else {
                VStack(spacing: DoomTheme.Spacing.s) {
                    ForEach(models, id: \.model.id) { item in
                        modelRowView(providerID: item.providerID, modelItem: item.model)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func modelRowView(providerID: ProviderID, modelItem: ProviderModel) -> some View {
        let isSelected = (model.providerStates[providerID]?.config.selectedModel == modelItem.id)

        HStack(spacing: DoomTheme.Spacing.m) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(modelItem.displayName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                    Text(providerID.displayName)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(DoomCarbonEmeraldTheme.elevatedSurface)
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1))

                    if isSelected {
                        CyberStatusBadge("ACTIVE PRIMARY", status: .operational)
                    }
                }

                Text(modelItem.id)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)

                // Capabilities tags
                HStack(spacing: 6) {
                    if let ctx = modelItem.contextWindow {
                        let kTokens = ctx >= 1000 ? "\(ctx / 1000)k" : "\(ctx)"
                        cyberCapabilityTag("Context: \(kTokens)", color: DoomCarbonEmeraldTheme.mutedText)
                    }
                    if let caps = modelItem.capabilities {
                        ForEach(caps, id: \.self) { cap in
                            cyberCapabilityTag(cap, color: DoomCarbonEmeraldTheme.primaryEmerald)
                        }
                    }
                }
                .padding(.top, 2)
            }

            Spacer()

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                    .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.6), radius: 6)
            } else {
                CyberButton(title: "SELECT MODEL", icon: "checkmark", style: .secondary) {
                    model.selectModel(modelItem.id, for: providerID)
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(
            cornerRadius: 8,
            isHighlighted: isSelected,
            highlightColor: DoomCarbonEmeraldTheme.primaryEmerald
        )
    }

    private func cyberCapabilityTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.12))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(color.opacity(0.35), lineWidth: 0.8)
            )
    }

    // MARK: - 4. ROUTING / AUTOMATION SECTION

    private var routingSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.AUTOMATION",
                title: "FAILOVER ENGINE & ROUTING",
                subtitle: "Define priority chain and automatic fallback behavior. Requests cascade down sequence on failures."
            )

            // Priority Reordering & Failover Engine Settings
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AUTOMATIC FAILOVER CASCADE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Requests always start at your 1st Choice provider and automatically fall back down the sequence on errors.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                    Spacer()

                    Toggle("Failover", isOn: Binding(
                        get: { model.isFailoverEnabled },
                        set: { model.setFailoverEnabled($0) }
                    ))
                    .toggleStyle(.switch)
                    .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                    .controlSize(.small)
                }

                Divider().background(DoomCarbonEmeraldTheme.border)

                // Reorder List
                VStack(spacing: DoomTheme.Spacing.s) {
                    ForEach(Array(model.providerPriority.enumerated()), id: \.element) { index, provider in
                        let isPrimary = (index == 0)
                        let isEnabled = model.providerStates[provider]?.config.isEnabled ?? false

                        HStack(spacing: DoomTheme.Spacing.m) {
                            Text("\(index + 1)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(isPrimary ? Color.black : DoomCarbonEmeraldTheme.primaryText)
                                .frame(width: 22, height: 22)
                                .background(isPrimary ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.elevatedSurface)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1))

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text(provider.displayName)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                                    priorityRankBadge(index)
                                }

                                let modelName = model.providerStates[provider]?.config.selectedModel ?? "Default"
                                Text("Model: \(modelName)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                            }

                            Spacer()

                            HStack(spacing: 4) {
                                Button(action: { model.moveProviderUp(provider) }) {
                                    Image(systemName: "arrow.up")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(index > 0 ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText.opacity(0.3))
                                        .frame(width: 22, height: 22)
                                        .background(DoomCarbonEmeraldTheme.elevatedSurface)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 4)
                                                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                                .disabled(index == 0)

                                Button(action: { model.moveProviderDown(provider) }) {
                                    Image(systemName: "arrow.down")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(index < model.providerPriority.count - 1 ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText.opacity(0.3))
                                        .frame(width: 22, height: 22)
                                        .background(DoomCarbonEmeraldTheme.elevatedSurface)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 4)
                                                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                                .disabled(index >= model.providerPriority.count - 1)
                            }

                            Toggle("", isOn: Binding(
                                get: { isEnabled },
                                set: { model.setProviderEnabled($0, for: provider) }
                            ))
                            .toggleStyle(.switch)
                            .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Real Execution History
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                HStack {
                    CyberSectionHeader(
                        tag: "// TELEMETRY.LOG",
                        title: "ROUTING EXECUTION HISTORY",
                        subtitle: "Recent failover events and query dispatch records."
                    )

                    Spacer()

                    CyberButton(title: "REFRESH", icon: "arrow.clockwise", style: .secondary) {
                        Task { await model.refreshAnalytics() }
                    }
                }

                if model.recentRoutingEvents.isEmpty {
                    Text("No routing events recorded yet. Requests made via the global shortcut will be logged here.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                        .padding(.vertical, DoomTheme.Spacing.s)
                } else {
                    VStack(spacing: DoomTheme.Spacing.xs) {
                        ForEach(model.recentRoutingEvents.prefix(15)) { event in
                            HStack(spacing: DoomTheme.Spacing.s) {
                                Image(systemName: event.isSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(event.isSuccess ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.error)
                                    .font(.system(size: 12))

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        if let winner = event.winningProvider {
                                            Text(winner.displayName)
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                                        } else {
                                            Text("All Providers Failed")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(DoomCarbonEmeraldTheme.error)
                                        }

                                        if event.didFailover {
                                            CyberStatusBadge("FAILOVER", status: .standby)
                                        }
                                    }

                                    let attempts = event.attemptedProviders.map(\.displayName).joined(separator: " → ")
                                    Text("Attempted: \(attempts)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                                }

                                Spacer()

                                Text("\(String(format: "%.2f", event.durationSeconds))s")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

                                let formatter = DateFormatter()
                                let _ = formatter.timeStyle = .medium
                                Text(formatter.string(from: event.timestamp))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                            }
                            .padding(.vertical, 4)
                            Divider().background(DoomCarbonEmeraldTheme.border)
                        }
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)
        }
    }

    // MARK: - 5. PERFORMANCE / MEMORY SECTION

    private var performanceSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.MEMORY",
                title: "TELEMETRY METRICS & CACHE",
                subtitle: "Real-time query latency, request throughput, and execution cache telemetry."
            )

            // Time Filter Bar & Clear Button
            HStack {
                Picker("Time Window", selection: Binding(
                    get: { model.analyticsTimeFilter },
                    set: { newFilter in
                        Task { await model.setAnalyticsTimeFilter(newFilter) }
                    }
                )) {
                    ForEach(AnalyticsTimeFilter.allCases, id: \.self) { filter in
                        Text(filter.displayName).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 360)

                Spacer()

                CyberButton(title: "CLEAR ANALYTICS", icon: "trash", style: .destructive) {
                    model.isClearAnalyticsDialogPresented = true
                }
            }

            // Stat Cards Grid
            let summary = model.analyticsSummary ?? AnalyticsSummary.compute(from: [], filter: model.analyticsTimeFilter)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: DoomTheme.Spacing.m) {
                HolographicKpiCard(
                    title: "TOTAL REQUESTS",
                    value: "\(summary.totalRequests)",
                    subtitle: "Processed across all providers",
                    icon: "arrow.up.arrow.down",
                    accentColor: DoomCarbonEmeraldTheme.primaryEmerald
                )

                let successText = summary.successRate.map { "\(String(format: "%.1f", $0 * 100))%" } ?? "N/A"
                HolographicKpiCard(
                    title: "SUCCESS RATE",
                    value: successText,
                    subtitle: "Completed without terminal error",
                    icon: "checkmark.circle",
                    accentColor: summary.successRate != nil ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText
                )

                let latencyText = summary.averageLatencySeconds.map { "\(String(format: "%.2f", $0))s" } ?? "—"
                HolographicKpiCard(
                    title: "AVERAGE LATENCY",
                    value: latencyText,
                    subtitle: "Mean end-to-end response time",
                    icon: "clock",
                    accentColor: DoomCarbonEmeraldTheme.brightEmerald
                )

                let ttftText = summary.averageTimeToFirstTokenSeconds.map { "\(String(format: "%.2f", $0))s" } ?? "—"
                HolographicKpiCard(
                    title: "AVG TIME-TO-FIRST-TOKEN",
                    value: ttftText,
                    subtitle: "Initial streaming packet arrival",
                    icon: "bolt.horizontal",
                    accentColor: DoomCarbonEmeraldTheme.primaryEmerald
                )

                let tokensText = summary.totalTokensUsed.map { "\($0)" } ?? "—"
                HolographicKpiCard(
                    title: "TOTAL TOKENS",
                    value: tokensText,
                    subtitle: "Combined input and output count",
                    icon: "number",
                    accentColor: DoomCarbonEmeraldTheme.secondaryText
                )

                let failoverText = summary.failoverRate.map { "\(String(format: "%.1f", $0 * 100))%" } ?? "0%"
                HolographicKpiCard(
                    title: "FAILOVER RATE",
                    value: failoverText,
                    subtitle: "Requests saved by fallback engine",
                    icon: "arrow.triangle.branch",
                    accentColor: summary.failoverCount > 0 ? DoomCarbonEmeraldTheme.warning : DoomCarbonEmeraldTheme.primaryEmerald
                )
            }

            // Provider Traffic Distribution
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("TRAFFIC DISTRIBUTION BY PROVIDER")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

                if summary.totalRequests == 0 {
                    Text("No telemetry data for the selected time window.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                } else {
                    VStack(spacing: DoomTheme.Spacing.s) {
                        ForEach(ProviderID.allCases, id: \.self) { p in
                            let count = summary.providerDistribution[p] ?? 0
                            let pct = summary.totalRequests > 0 ? (Double(count) / Double(summary.totalRequests)) : 0.0

                            HStack(spacing: DoomTheme.Spacing.s) {
                                Text(p.displayName)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                                    .frame(width: 110, alignment: .leading)

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(DoomCarbonEmeraldTheme.secondaryBackground)
                                            .frame(height: 8)

                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(
                                                LinearGradient(
                                                    colors: [DoomCarbonEmeraldTheme.primaryEmerald, DoomCarbonEmeraldTheme.brightEmerald],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(width: max(0, geo.size.width * CGFloat(pct)), height: 8)
                                            .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.35), radius: 4)
                                    }
                                }
                                .frame(height: 8)

                                Text("\(count) (\(Int(pct * 100))%)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                                    .frame(width: 85, alignment: .trailing)
                            }
                        }
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Privacy Assurance Card
            HStack(spacing: DoomTheme.Spacing.m) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                VStack(alignment: .leading, spacing: 3) {
                    Text("STRICT OPERATIONAL PRIVACY GUARANTEE")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                    Text("\(BrandIdentity.appName) records strictly operational timestamps, provider IDs, latencies, and token counts. User query text, generated answers, conversation context, window metadata, and API keys are NEVER logged or saved.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(
                cornerRadius: 10,
                isHighlighted: true,
                highlightColor: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.35)
            )
        }
    }

    private func kpiMetricCard(title: String, value: String, icon: String, color: Color) -> some View {
        cardContainer {
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                HStack {
                    Image(systemName: icon)
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                        .font(.system(size: 12))
                    Spacer()
                }

                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)

                Text(title)
                    .font(.caption)
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
            }
        }
    }

    // MARK: - 6. DIAGNOSTICS SECTION

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            HStack {
                CyberSectionHeader(
                    tag: "// SYS.DIAGNOSTICS",
                    title: "SYSTEM INTEGRITY MONITOR",
                    subtitle: "Live health checks for Keychain, network, and provider availability."
                )

                Spacer()

                CyberButton(
                    title: model.isRunningDiagnostics ? "RUNNING..." : "RUN DIAGNOSTICS",
                    icon: "waveform.path.ecg",
                    style: .primary
                ) {
                    Task { await model.runDiagnostics() }
                }

                CyberButton(
                    title: "EXPORT REDACTED REPORT",
                    icon: "square.and.arrow.up",
                    style: .secondary
                ) {
                    model.prepareExportDiagnostics()
                }
            }

            // Diagnostics Overview Card
            if let report = model.diagnosticsReport {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                    Text("ENVIRONMENT & RUNTIME")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                    HStack(spacing: DoomTheme.Spacing.l) {
                        diagnosticsLine(label: "\(BrandIdentity.appName) Version", value: "\(report.appVersion) (Build \(report.appBuild))")
                        diagnosticsLine(label: "macOS", value: report.operatingSystemVersion)
                        diagnosticsLine(label: "Bundle ID", value: report.bundleIdentifier)
                    }

                    Divider().background(DoomCarbonEmeraldTheme.border)

                    Text("ROUTING ENGINE")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                    HStack(spacing: DoomTheme.Spacing.l) {
                        diagnosticsLine(label: "Primary Provider", value: report.activeProvider.displayName)
                        diagnosticsLine(label: "Failover Engine", value: report.isFailoverEnabled ? "ENABLED" : "DISABLED")
                        diagnosticsLine(label: "Total Tracked", value: "\(report.totalRequestsTracked)")
                    }
                }
                .padding(DoomTheme.Spacing.m)
                .carbonCard(cornerRadius: 10)

                // Recent Issues Card
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                    Text("DIAGNOSTIC ISSUES LOG")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                    if report.recentIssues.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                            Text("All provider endpoints and routing mechanisms healthy. Zero active failure states.")
                                .font(.system(size: 11))
                                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(report.recentIssues, id: \.self) { issue in
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(DoomCarbonEmeraldTheme.warning)
                                    Text(issue)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                                }
                            }
                        }
                    }
                }
                .padding(DoomTheme.Spacing.m)
                .carbonCard(
                    cornerRadius: 10,
                    isHighlighted: true,
                    highlightColor: report.recentIssues.isEmpty ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.4) : DoomCarbonEmeraldTheme.warning
                )
            } else {
                VStack(spacing: DoomTheme.Spacing.s) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 28))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                    Text("Click \"RUN DIAGNOSTICS\" above to test all provider endpoints and verify system integrity.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DoomTheme.Spacing.l)
                .carbonCard(cornerRadius: 10)
            }
        }
    }

    private func diagnosticsLine(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
        }
    }

    private var diagnosticsExportSheet: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            HStack {
                CyberSectionHeader(
                    tag: "// SEC.REPORT",
                    title: "REDACTED DIAGNOSTICS REPORT",
                    subtitle: "Zero prompts, answers, or credentials included. Safe for technical support and audits."
                )

                Spacer()

                CyberButton(title: "CLOSE", icon: "xmark", style: .secondary) {
                    model.isExportDiagnosticsSheetPresented = false
                }
            }

            ScrollView {
                Text(model.exportedReportText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(DoomTheme.Spacing.m)
                    .background(DoomCarbonEmeraldTheme.secondaryBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                    )
            }
            .frame(minHeight: 280)

            HStack {
                Spacer()
                CyberButton(title: "COPY REPORT TO CLIPBOARD", icon: "doc.on.doc", style: .primary) {
                    onCopyReport?(model.exportedReportText)
                }
            }
        }
        .padding(DoomTheme.Spacing.l)
        .frame(minWidth: 540, minHeight: 440)
        .background(DoomCarbonEmeraldTheme.cardSurface)
    }

    // MARK: - 7. SYSTEM SETTINGS & PRIVACY (Collapsible)

    private var systemSettingsSection: some View {
        cardContainer {
            DisclosureGroup(
                isExpanded: $isSystemSettingsExpanded,
                content: {
                    VStack(alignment: .leading, spacing: DoomTheme.Spacing.l) {
                        Divider().background(DoomCarbonEmeraldTheme.border)

                        // Setup Checklist
                        setupChecklistSection

                        // Shortcuts
                        shortcutsSection

                        // Privacy
                        privacySection

                        // About DOOM
                        aboutSection
                    }
                    .padding(.top, DoomTheme.Spacing.m)
                },
                label: {
                    HStack {
                        Image(systemName: "gearshape")
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                        Text("System Settings, Shortcuts & Privacy Mode")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Spacer()
                    }
                }
            )
        }
    }

    // MARK: - Legacy / Base Subsections

    private var setupChecklistSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text("Setup Checklist")
                .font(.subheadline.bold())
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

            if model.isSetupComplete {
                HStack(spacing: DoomTheme.Spacing.xs) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DoomCarbonEmeraldTheme.brightEmerald)
                    Text("Setup complete")
                        .font(.body)
                        .foregroundStyle(DoomCarbonEmeraldTheme.brightEmerald)
                }
            } else {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                    checklistRow(
                        icon: "hand.raised.fill",
                        title: "Accessibility",
                        statusWord: model.isAccessibilityGranted ? "Granted" : "Not granted",
                        isOk: model.isAccessibilityGranted
                    ) {
                        if !model.isAccessibilityGranted {
                            HStack(spacing: DoomTheme.Spacing.xs) {
                                Button("Grant Access…") {
                                    model.requestAccessibility()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(DoomCarbonEmeraldTheme.primaryEmerald)

                                Button("Open Settings") {
                                    model.openAccessibilitySettings()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }

                    checklistRow(
                        icon: "key.fill",
                        title: "AI Provider API Key",
                        statusWord: model.hasAPIKey ? "Configured" : "Missing",
                        isOk: model.hasAPIKey
                    ) {
                        if !model.hasAPIKey {
                            Button("Configure in Providers tab") {
                                model.setControlCenterSection(.providers)
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    checklistRow(
                        icon: "lock.shield.fill",
                        title: "Privacy notice",
                        statusWord: model.isPrivacyReviewed ? "Reviewed" : "Not reviewed",
                        isOk: model.isPrivacyReviewed
                    ) {
                        Button("Review Notice…") {
                            model.isPrivacySheetPresented = true
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func checklistRow<Content: View>(
        icon: String,
        title: String,
        statusWord: String,
        isOk: Bool,
        @ViewBuilder actions: () -> Content
    ) -> some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            Image(systemName: isOk ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(isOk ? DoomCarbonEmeraldTheme.brightEmerald : DoomCarbonEmeraldTheme.warning)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                Text(statusWord)
                    .font(.caption)
                    .foregroundStyle(isOk ? DoomCarbonEmeraldTheme.brightEmerald : DoomCarbonEmeraldTheme.warning)
            }

            Spacer()

            actions()
        }
    }

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text("Global Shortcuts")
                .font(.subheadline.bold())
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ask AI Selection")
                        .font(.body)
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                    Text("Press & release Fn + Control + Option simultaneously within 2.0s")
                        .font(.caption)
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                }
                Spacer()
                Text("Fn ⌃ ⌥")
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(DoomCarbonEmeraldTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Toggle Floating Panel")
                        .font(.body)
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                    Text("Global hotkey to show/hide the last response overlay")
                        .font(.caption)
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                }
                Spacer()
                Text("⌥ ⌃ ␣")
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(DoomCarbonEmeraldTheme.elevatedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
            }
        }
    }

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text("Privacy & Screen Sharing Protection")
                .font(.subheadline.bold())
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

            Toggle("Privacy Mode (Exclude \(BrandIdentity.appName) from screen recordings)", isOn: $model.isPrivacyModeEnabled)
                .toggleStyle(.switch)
                .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

            Text("Prevents \(BrandIdentity.appName) overlays from appearing in screen shares, QuickTime recordings, and captured windows.")
                .font(.caption)
                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
            Text("About \(BrandIdentity.appName)")
                .font(.subheadline.bold())
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

            Text("\(BrandIdentity.appName) is a high-performance native macOS AI assistant built with Swift, SwiftUI, and AppKit by \(BrandIdentity.developerName). Designed for instant text processing with intelligent multi-provider failover and privacy-first architecture.")
                .font(.caption)
                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)

            Text(model.phaseNote)
                .font(.caption2)
                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                .padding(.top, 4)
        }
    }

    // MARK: - Helpers

    private func cardContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            content()
        }
        .padding(DoomTheme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .carbonCard(cornerRadius: 10)
    }

    private func providerIconName(for provider: ProviderID) -> String {
        switch provider {
        case .gemini: return "sparkles"
        case .groq: return "bolt.fill"
        case .freeLLMAPI: return "network"
        }
    }

    private func connectionStatusColor(_ status: ProviderConnectionStatus) -> Color {
        switch status {
        case .connected: return DoomCarbonEmeraldTheme.primaryEmerald
        case .connecting: return DoomCarbonEmeraldTheme.warning
        case .rateLimited: return DoomCarbonEmeraldTheme.warning
        case .serviceUnavailable, .networkUnavailable, .authenticationFailed, .invalidConfiguration, .unknownError:
            return DoomCarbonEmeraldTheme.error
        case .notConfigured:
            return DoomCarbonEmeraldTheme.border
        }
    }

    private func connectionStatusTextColor(_ status: ProviderConnectionStatus) -> Color {
        switch status {
        case .connected: return DoomCarbonEmeraldTheme.brightEmerald
        case .connecting, .rateLimited: return DoomCarbonEmeraldTheme.warning
        case .serviceUnavailable, .networkUnavailable, .authenticationFailed, .invalidConfiguration, .unknownError:
            return DoomCarbonEmeraldTheme.error
        case .notConfigured:
            return DoomCarbonEmeraldTheme.mutedText
        }
    }

    // MARK: - Gemini Web Section

    private var geminiWebSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.GEMINI",
                title: "GEMINI WEB EMBEDDED ENGINE",
                subtitle: "Genuine Google Gemini Web Application embedded directly inside \(BrandIdentity.appName)'s floating response panel using isolated Apple WebKit."
            )

            // Header card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("EMBEDDED BROWSER ENGINE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                        Text("Switch anytime using the DOOM | GEMINI segmented mode switcher in the panel header.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }

                    Spacer()

                    Toggle("Enable Gemini Web", isOn: Binding(
                        get: { model.isGeminiWebEnabled },
                        set: { model.setGeminiWebEnabled($0) }
                    ))
                    .toggleStyle(.switch)
                    .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                    .controlSize(.small)
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Security & Specifications Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("SECURITY & PRIVACY ARCHITECTURE")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                VStack(spacing: DoomTheme.Spacing.xs) {
                    HStack {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                        Text("Session Isolation")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Spacer()
                        Text("Isolated WKWebsiteDataStore")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }

                    HStack {
                        Image(systemName: "hand.raised.fill")
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                        Text("Zero Interception")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Spacer()
                        Text("No cookie or auth harvesting")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }

                    HStack {
                        Image(systemName: "globe")
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                        Text("Target URL")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Spacer()
                        Text("https://gemini.google.com/")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Maintenance & Session Management
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("SESSION & CACHE MANAGEMENT")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Text("If Google accounts or login states need to be reset, or if authentication becomes restricted, clear all embedded web storage or open Gemini in Safari.")
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack(spacing: DoomTheme.Spacing.m) {
                    CyberButton(
                        title: "CLEAR WEB SESSION DATA",
                        icon: "trash",
                        style: .destructive
                    ) {
                        model.isClearGeminiSessionAlertPresented = true
                    }

                    if let onOpenInSafari = onOpenInSafari {
                        CyberButton(
                            title: "OPEN GEMINI IN SAFARI",
                            icon: "safari",
                            style: .secondary,
                            action: onOpenInSafari
                        )
                    }

                    Spacer()

                    if let msg = model.geminiSessionStatusMessage {
                        Text(msg)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)
        }
    }

    // MARK: - Autonomous Section (Intelligence)

    private var autonomousSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.INTELLIGENCE",
                title: "AUTONOMOUS INTELLIGENCE CONFIG",
                subtitle: "Control multi-step task planning, local verified tool execution, and human-in-the-loop safeguards."
            )

            // Header card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AUTONOMOUS ENGINE STATUS")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                        Text("Decomposes complex requests into structured task plans, invokes verified local tools, and enforces 3-level safety permissions.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }

                    Spacer()

                    Toggle("Enable Autonomous Engine", isOn: Binding(
                        get: { model.isAutonomousEnabled },
                        set: { model.setAutonomousEnabled($0) }
                    ))
                    .toggleStyle(.switch)
                    .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                    .controlSize(.small)
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Safety & Limits Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                Text("EXECUTION LIMITS & SAFEGUARDS")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Maximum Sequential Steps")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Hard loop guard preventing uncontrolled recursive autonomous execution.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                    Spacer()
                    Stepper(
                        "\(model.autonomousLimits.maxSteps) steps",
                        value: Binding(
                            get: { model.autonomousLimits.maxSteps },
                            set: {
                                var current = model.autonomousLimits
                                current.maxSteps = max(1, min(20, $0))
                                model.updateAutonomousLimits(current)
                            }
                        ),
                        in: 1...20
                    )
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Step Timeout")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Maximum duration in seconds before aborting a single autonomous step.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                    Spacer()
                    Stepper(
                        "\(Int(model.autonomousLimits.timeoutSeconds)) s",
                        value: Binding(
                            get: { Int(model.autonomousLimits.timeoutSeconds) },
                            set: {
                                var current = model.autonomousLimits
                                current.timeoutSeconds = TimeInterval(max(5, min(300, $0)))
                                model.updateAutonomousLimits(current)
                            }
                        ),
                        in: 5...300,
                        step: 5
                    )
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Require Approval for Sensitive Tools")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Level 3 actions (modifying files, running shell commands) require explicit human confirmation.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { model.autonomousLimits.requireApprovalForSensitive },
                        set: {
                            var current = model.autonomousLimits
                            current.requireApprovalForSensitive = $0
                            model.updateAutonomousLimits(current)
                        }
                    ))
                    .toggleStyle(.switch)
                    .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                    .controlSize(.small)
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Tool Permission Levels Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("TOOL SAFETY HIERARCHY")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                VStack(spacing: DoomTheme.Spacing.xs) {
                    permissionLevelRow(
                        level: "Level 1: Read-Only",
                        color: DoomCarbonEmeraldTheme.primaryEmerald,
                        tools: "Code Analysis · Text Analysis · Math / Calculation",
                        policy: "Automatic execution (Completely Safe)"
                    )
                    permissionLevelRow(
                        level: "Level 2: Reversible",
                        color: DoomCarbonEmeraldTheme.warning,
                        tools: "Patch Preparation · Draft Preparation",
                        policy: "Staged / Sandboxed execution"
                    )
                    permissionLevelRow(
                        level: "Level 3: Sensitive",
                        color: DoomCarbonEmeraldTheme.error,
                        tools: "File Modification · Command Execution",
                        policy: "Strict Human Approval Required"
                    )
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)
        }
    }

    private func permissionLevelRow(level: String, color: Color, tools: String, policy: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                        .shadow(color: color.opacity(0.8), radius: 4)
                    Text(level)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                }
                Text(tools)
                    .font(.system(size: 10.5))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
            }
            Spacer()
            Text(policy)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(color.opacity(0.12))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(color.opacity(0.35), lineWidth: 1))
        }
        .padding(.vertical, 4)
    }

    private var workspaceSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.WORKSPACE",
                title: "WORKSPACE & APPEARANCE",
                subtitle: "Customize system-wide visual themes, floating panel geometry, layout memory, and keyboard shortcuts."
            )

            // Dynamic Theme Switcher Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("FLOATING PANEL THEME")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                    Text("Customize the theme for the floating assistant panel. The main application permanently retains its carbon-black design.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                }

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack(spacing: DoomTheme.Spacing.m) {
                    ForEach(AppTheme.allCases) { theme in
                        Button(action: {
                            model.setPanelTheme(theme)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: theme == .dark ? "moon.stars.fill" : "sun.max.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(model.panelTheme == theme ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(theme.displayName) Mode")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(model.panelTheme == theme ? DoomCarbonEmeraldTheme.primaryText : DoomCarbonEmeraldTheme.secondaryText)

                                    Text(theme == .dark ? "#080A09 carbon canvas" : "#F8FAFC crisp canvas")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                                }
                                Spacer()
                                if model.panelTheme == theme {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                                        .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.6), radius: 4)
                                }
                            }
                            .padding(DoomTheme.Spacing.m)
                            .background(model.panelTheme == theme ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.12) : DoomCarbonEmeraldTheme.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(model.panelTheme == theme ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.border, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Panel Geometry & Layout Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                Text("FLOATING PANEL DIMENSIONS & MEMORY")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Remember Panel Size & Position")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Preserves your preferred floating panel position and dimensions across launches and mode switches.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { model.restorePanelLayout },
                        set: { model.setRestorePanelLayout($0) }
                    ))
                    .toggleStyle(.switch)
                    .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                    .controlSize(.small)
                }

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack(spacing: DoomTheme.Spacing.m) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DOOM Mode Dimensions")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Default: 560 × 460 pt (Min: 380 × 300 pt)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Gemini Mode Dimensions")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Default: 900 × 700 pt (Min: 520 × 420 pt)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                    }
                }

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack {
                    Text("Boundary Clamping: Prevents panel from being lost off-screen when disconnecting displays.")
                        .font(.system(size: 10))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                    Spacer()
                    CyberButton(title: "RESET WINDOW LAYOUT", icon: "arrow.counterclockwise", style: .secondary) {
                        model.resetPanelLayout()
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)

            // Shortcuts Reference Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("DEDICATED KEYBOARD SHORTCUTS")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                VStack(spacing: DoomTheme.Spacing.xs) {
                    shortcutReferenceRow(
                        title: "Shortcut A: Multi-Provider AI Activation",
                        keys: "fn + ⌃ + ⌥",
                        description: "Acquires selected text in any app and queries the active AI provider in DOOM mode."
                    )
                    shortcutReferenceRow(
                        title: "Shortcut B: Smart Copy",
                        keys: "⌘ C",
                        description: "Acquires accessible selected text (multiline, Unicode & formatting when supported) to the system clipboard."
                    )
                    shortcutReferenceRow(
                        title: "Shortcut C: Smart Paste",
                        keys: "⌘ V",
                        description: "Pastes using your active Smart Paste mode cleanly without changing focus or disrupting other apps."
                    )
                    shortcutReferenceRow(
                        title: "Toggle Floating Panel",
                        keys: "⌃ + ⇧ + B",
                        description: "Toggles floating panel visibility while preserving conversation and web session."
                    )
                    shortcutReferenceRow(
                        title: "Full-Screen OCR to Clipboard",
                        keys: "⌃ + M",
                        description: "Captures the selected display, extracts text via Vision OCR, and copies it to the clipboard."
                    )
                    shortcutReferenceRow(
                        title: "Toggle AUTO Typing",
                        keys: "⌃ + X",
                        description: "Starts, immediately pauses without losing position, resumes, or restarts AUTO typing."
                    )
                }
            }
            .padding(DoomTheme.Spacing.m)
            .carbonCard(cornerRadius: 10)
        }
    }

    private func shortcutReferenceRow(title: String, keys: String, description: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                Text(description)
                    .font(.system(size: 10.5))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
            }
            Spacer()
            Text(keys)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(DoomCarbonEmeraldTheme.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                )
        }
        .padding(.vertical, 4)
    }
}

private struct CyberSidebarItemButton: View {
    let section: MainWindowModel.ControlCenterSection
    let isSelected: Bool
    let isExpanded: Bool
    let action: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: iconForSection(section))
                    .font(.system(size: 13.5, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(
                        isSelected
                            ? Color.white
                            : (isHovered ? DoomCarbonEmeraldTheme.primaryText : DoomCarbonEmeraldTheme.secondaryText)
                    )
                    .frame(width: 20)

                if isExpanded {
                    Text(section.rawValue)
                        .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(
                            isSelected
                                ? Color.white
                                : (isHovered ? DoomCarbonEmeraldTheme.primaryText : DoomCarbonEmeraldTheme.secondaryText)
                        )
                        .lineLimit(1)
                    Spacer()
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, isExpanded ? 12 : 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        isSelected
                            ? LinearGradient(
                                colors: [
                                    DoomCarbonEmeraldTheme.primaryEmerald,
                                    Color(red: 0x00 / 255.0, green: 0x9E / 255.0, blue: 0x5E / 255.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            : LinearGradient(
                                colors: [
                                    isHovered ? DoomCarbonEmeraldTheme.cardSurface : Color.clear,
                                    isHovered ? DoomCarbonEmeraldTheme.cardSurface : Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected
                            ? DoomCarbonEmeraldTheme.brightEmerald.opacity(0.8)
                            : (isHovered ? DoomCarbonEmeraldTheme.border : Color.clear),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: isSelected ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.35) : Color.clear,
                radius: 6
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .help(section.rawValue)
        .accessibilityLabel(section.rawValue)
    }

    private func iconForSection(_ section: MainWindowModel.ControlCenterSection) -> String {
        switch section {
        case .overview: return "house.fill"
        case .providers: return "circle.circle"
        case .modelLibrary: return "cube"
        case .intelligence, .autonomous: return "brain.head.profile"
        case .memory, .performance: return "doc.text"
        case .automation: return "bolt"
        case .diagnostics: return "waveform.path.ecg"
        case .permissions: return "checkmark.shield"
        case .settings, .workspace: return "gearshape"
        default: return section.iconName
        }
    }
}
