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
                    .fill(DoomCyberTheme.electricCyan.opacity(0.18))
                    .frame(width: 1)

                // 2. Main Content Column
                VStack(spacing: 0) {
                    // Minimal Top Cyber Header
                    cyberTopHeader

                    Rectangle()
                        .fill(DoomCyberTheme.electricCyan.opacity(0.18))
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
        .preferredColorScheme(model.appTheme == .dark ? .dark : .light)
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
            "Reset all DOOM macOS permissions?",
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
            Text("This will invoke macOS tccutil to reset Accessibility, Screen Recording, Input Monitoring, and Automation permissions for DOOM. You will need to re-grant permissions when requested by macOS. Application data, API keys, and preferences will NOT be deleted.")
        }
        .confirmationDialog(
            "Reset \(serviceToReset?.displayName ?? "Permission") for DOOM?",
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
            Text("This will invoke macOS tccutil to reset \(serviceToReset?.displayName ?? "this service") for DOOM. You will need to re-grant permission when requested by macOS. Application data will NOT be deleted.")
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
        ZStack {
            DoomCyberTheme.holographicBackground
                .ignoresSafeArea()

            // Subtle cybernetic coordinate grid
            Canvas { context, size in
                let step: CGFloat = 36
                var x: CGFloat = 0
                while x < size.width {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(path, with: .color(DoomCyberTheme.electricCyan.opacity(0.025)), lineWidth: 0.5)
                    x += step
                }
                var y: CGFloat = 0
                while y < size.height {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(path, with: .color(DoomCyberTheme.electricCyan.opacity(0.025)), lineWidth: 0.5)
                    y += step
                }
            }
            .ignoresSafeArea()
        }
    }

    // MARK: - Futuristic Cyber Sidebar

    private var cyberSidebar: some View {
        VStack(spacing: 0) {
            // DOOM Brand Header
            HStack(spacing: 10) {
                DoomLogoView(
                    size: model.isSidebarExpanded ? 34 : 26,
                    showGlow: true,
                    glowColor: DoomCyberTheme.electricCyan
                )

                if model.isSidebarExpanded {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DoomBrand.name)
                            .font(.system(size: 16, weight: .heavy, design: .monospaced))
                            .tracking(2.5)
                            .foregroundStyle(Color.white)

                        Text("CYBER OPERATING SYSTEM")
                            .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
                    }
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                }

                Spacer()
            }
            .padding(.horizontal, model.isSidebarExpanded ? DoomTheme.Spacing.m : 8)
            .padding(.vertical, 14)

            // Navigation Items List with Faint Circular Radar HUD
            ZStack(alignment: .bottom) {
                // Subtle circular HUD radar/reticle graphic in lower sidebar
                if model.isSidebarExpanded {
                    Canvas { context, size in
                        let center = CGPoint(x: size.width / 2, y: size.height * 0.72)
                        let r: CGFloat = 65
                        for circleR in [r * 0.35, r * 0.7, r] {
                            var path = Path()
                            path.addArc(center: center, radius: circleR, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
                            context.stroke(path, with: .color(DoomCyberTheme.electricCyan.opacity(0.08)), lineWidth: 0.8)
                        }
                        // Crosshairs
                        var crosshair = Path()
                        crosshair.move(to: CGPoint(x: center.x - r, y: center.y))
                        crosshair.addLine(to: CGPoint(x: center.x + r, y: center.y))
                        crosshair.move(to: CGPoint(x: center.x, y: center.y - r))
                        crosshair.addLine(to: CGPoint(x: center.x, y: center.y + r))
                        context.stroke(crosshair, with: .color(DoomCyberTheme.electricCyan.opacity(0.08)), lineWidth: 0.8)
                    }
                    .frame(height: 200)
                    .allowsHitTesting(false)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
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
            }

            Spacer()

            // Sidebar Footer: Tech Framed Badge & Collapse Toggle
            if model.isSidebarExpanded {
                VStack(alignment: .leading, spacing: 2) {
                    Text("DOOM v1.0")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white)
                    Text("CYBER OS")
                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(DoomCyberTheme.darkGraphite.opacity(0.9))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(DoomCyberTheme.electricCyan.opacity(0.35), lineWidth: 1)
                )
                .overlay(
                    TechCornerBracketShape(bracketLength: 6, bracketWidth: 1.5)
                        .stroke(DoomCyberTheme.electricCyan, lineWidth: 1.5)
                )
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
        }
        .frame(width: model.isSidebarExpanded ? 205 : 56)
        .background(DoomCyberTheme.midnightBlack.opacity(0.96))
        .overlay(
            // Right edge border with vertical cyan bracket ticks
            HStack {
                Spacer()
                VStack(spacing: 24) {
                    Rectangle()
                        .fill(DoomCyberTheme.electricCyan.opacity(0.7))
                        .frame(width: 2, height: 16)
                    Spacer()
                    Rectangle()
                        .fill(DoomCyberTheme.electricCyan.opacity(0.7))
                        .frame(width: 2, height: 16)
                }
                .padding(.vertical, 40)
            }
        )
    }

    // MARK: - Minimal Cyber Top Header

    private var cyberTopHeader: some View {
        HStack(spacing: DoomTheme.Spacing.m) {
            // Breadcrumbs: // DOOM / OVERVIEW
            HStack(spacing: 6) {
                Text("// DOOM /")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(DoomCyberTheme.electricCyan)

                Text(model.selectedSection.rawValue.uppercased())
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(Color.white)
            }

            Spacer()

            // Active Provider Pill
            HStack(spacing: 6) {
                Circle()
                    .fill(DoomCyberTheme.operationalEmerald)
                    .frame(width: 6, height: 6)
                    .shadow(color: DoomCyberTheme.operationalEmerald, radius: 4)

                Text(model.activeProviderID.displayName.uppercased())
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.white)

                if model.isFailoverEnabled {
                    Text("· AUTO-FAILOVER")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.operationalEmerald)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(DoomCyberTheme.darkGraphite.opacity(0.92))
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(DoomCyberTheme.electricCyan.opacity(0.35), lineWidth: 1)
            )

            // Theme Switcher Button
            Button(action: {
                let nextTheme: AppTheme = (model.appTheme == .dark ? .light : .dark)
                model.setTheme(nextTheme)
            }) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DoomCyberTheme.electricCyan)
                    .frame(width: 28, height: 28)
                    .background(DoomCyberTheme.darkGraphite.opacity(0.85))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DoomCyberTheme.electricCyan.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Toggle Theme")
            .accessibilityLabel("Toggle Theme")

            // Settings Shortcut Button
            Button(action: {
                model.setControlCenterSection(.settings)
            }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DoomCyberTheme.electricCyan)
                    .frame(width: 28, height: 28)
                    .background(DoomCyberTheme.darkGraphite.opacity(0.85))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DoomCyberTheme.electricCyan.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Open Settings")
            .accessibilityLabel("Open Settings")
        }
        .padding(.horizontal, DoomTheme.Spacing.l)
        .padding(.vertical, 8)
        .background(DoomCyberTheme.midnightBlack.opacity(0.96))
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
        case .ready: return DoomTheme.accent
        case .setupNeeded: return DoomTheme.warning
        case .degraded: return DoomTheme.warning
        }
    }

    private var statusTextColor: Color {
        switch model.status {
        case .ready: return DoomTheme.accentText
        case .setupNeeded: return DoomTheme.warning
        case .degraded: return DoomTheme.warning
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
                    accentColor: DoomTheme.accentText
                )

                overviewKpiCard(
                    title: "Active Primary",
                    value: model.activeProviderID.displayName,
                    subtitle: "Receives new requests first",
                    icon: "sparkles",
                    accentColor: DoomTheme.accentText
                )

                overviewKpiCard(
                    title: "Failover Engine",
                    value: model.isFailoverEnabled ? "Active" : "Disabled",
                    subtitle: model.isFailoverEnabled ? "Auto-failover enabled" : "Halts on first failure",
                    icon: "arrow.triangle.branch",
                    accentColor: model.isFailoverEnabled ? DoomTheme.accentText : DoomTheme.warning
                )
            }

            // Active Priority Chain Card
            cardContainer {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                    Text("ACTIVE ROUTING SEQUENCE")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomTheme.textTertiary)

                    HStack(spacing: DoomTheme.Spacing.s) {
                        ForEach(Array(model.providerPriority.enumerated()), id: \.element) { index, provider in
                            let isPrimary = (index == 0)
                            let isEnabled = model.providerStates[provider]?.config.isEnabled ?? false

                            HStack(spacing: 6) {
                                Text("\(index + 1)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(isPrimary ? DoomTheme.primaryButtonText : DoomTheme.textPrimary)
                                    .frame(width: 16, height: 16)
                                    .background(isPrimary ? DoomTheme.accent : DoomTheme.control)
                                    .clipShape(Circle())

                                Text(provider.displayName)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(isEnabled ? DoomTheme.textPrimary : DoomTheme.textTertiary)

                                if !isEnabled {
                                    Text("OFF")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(DoomTheme.warning)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(DoomTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))

                            if index < model.providerPriority.count - 1 {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(DoomTheme.steel)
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
                        .foregroundStyle(DoomTheme.textTertiary)

                    VStack(spacing: DoomTheme.Spacing.s) {
                        ForEach(ProviderID.allCases, id: \.self) { provider in
                            let state = model.providerStates[provider] ?? ProviderCardState(config: .defaultConfiguration(for: provider))
                            HStack(spacing: DoomTheme.Spacing.m) {
                                Image(systemName: providerIconName(for: provider))
                                    .font(.system(size: 14))
                                    .foregroundStyle(provider == model.activeProviderID ? DoomTheme.accentText : DoomTheme.textSecondary)
                                    .frame(width: 20)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(provider.displayName)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(DoomTheme.textPrimary)

                                        if provider == model.activeProviderID {
                                            Text("PRIMARY")
                                                .font(.system(size: 9, weight: .bold))
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(DoomTheme.accent.opacity(0.2))
                                                .foregroundStyle(DoomTheme.accentText)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    Text("Selected: \(state.config.selectedModel)")
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(DoomTheme.textTertiary)
                                }

                                Spacer()

                                if let latency = state.config.lastLatencySeconds {
                                    Text("\(String(format: "%.2f", latency))s")
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(DoomTheme.textTertiary)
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
                                Divider().background(DoomTheme.steel.opacity(0.2))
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
                                .foregroundStyle(DoomTheme.textTertiary)
                            Spacer()
                            Button("View Detailed Performance →") {
                                model.setControlCenterSection(.performance)
                            }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(DoomTheme.accentText)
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
                    .foregroundStyle(DoomTheme.textPrimary)
                    .lineLimit(1)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DoomTheme.textSecondary)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(DoomTheme.textTertiary)
            }
        }
    }

    private func statItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.textPrimary)
            Text(title)
                .font(.caption2)
                .foregroundStyle(DoomTheme.textSecondary)
        }
    }

    // MARK: - 2. PROVIDERS SECTION

    private var providersSection: some View {
        cardContainer {
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Configured AI Providers")
                            .font(.headline)
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Manage API keys, custom endpoints, and active models across all providers.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
                    }

                    Spacer()
                }

                // Individual Provider Cards in Priority Order
                ForEach(Array(model.providerPriority.enumerated()), id: \.element) { index, provider in
                    Divider().background(DoomTheme.steel.opacity(0.4))
                    providerCard(for: provider, priorityRank: index)
                }
            }
        }
    }

    @ViewBuilder
    private func providerCard(for provider: ProviderID, priorityRank: Int) -> some View {
        let state = model.providerStates[provider] ?? ProviderCardState(config: ProviderConfiguration.defaultConfiguration(for: provider))
        let isActive = (provider == model.activeProviderID)
        let isReplacing = replacingKeyProviders.contains(provider)

        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            providerHeaderView(provider: provider, state: state, isActive: isActive, priorityRank: priorityRank)

            if !state.config.isEnabled {
                Text("\(provider.displayName) is disabled and will be skipped during request routing.")
                    .font(.footnote)
                    .foregroundStyle(DoomTheme.textTertiary)
            } else {
                if state.config.consecutiveFailures > 0 || state.config.lastLatencySeconds != nil {
                    HStack(spacing: DoomTheme.Spacing.s) {
                        if state.config.consecutiveFailures > 0 {
                            Text("⚠️ \(state.config.consecutiveFailures) consecutive failure\(state.config.consecutiveFailures == 1 ? "" : "s")")
                                .font(.caption2)
                                .foregroundStyle(DoomTheme.warning)
                        }
                        if let latency = state.config.lastLatencySeconds {
                            Text("Last response: \(String(format: "%.2f", latency))s")
                                .font(.caption2)
                                .foregroundStyle(DoomTheme.textTertiary)
                        }
                        if let lastErr = state.config.lastErrorCategory {
                            Text("(\(lastErr))")
                                .font(.caption2)
                                .foregroundStyle(DoomTheme.textTertiary)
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
        .padding(DoomTheme.Spacing.s)
        .background(DoomTheme.surface.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
    }

    @ViewBuilder
    private func providerHeaderView(provider: ProviderID, state: ProviderCardState, isActive: Bool, priorityRank: Int) -> some View {
        HStack(spacing: DoomTheme.Spacing.xs) {
            Image(systemName: providerIconName(for: provider))
                .foregroundStyle(isActive ? DoomTheme.accentText : DoomTheme.textSecondary)
                .frame(width: 16)

            Text(provider.displayName)
                .font(.headline)
                .foregroundStyle(DoomTheme.textPrimary)

            Text(priorityRankBadgeText(priorityRank))
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(priorityRankBadgeBackground(priorityRank))
                .foregroundStyle(priorityRankBadgeForeground(priorityRank))
                .clipShape(Capsule())

            HStack(spacing: 2) {
                Button(action: { model.moveProviderUp(provider) }) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(priorityRank > 0 ? DoomTheme.textSecondary : DoomTheme.textTertiary.opacity(0.3))
                }
                .buttonStyle(.plain)
                .disabled(priorityRank == 0)
                .accessibilityLabel("Move \(provider.displayName) up in priority")

                Button(action: { model.moveProviderDown(provider) }) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(priorityRank < model.providerPriority.count - 1 ? DoomTheme.textSecondary : DoomTheme.textTertiary.opacity(0.3))
                }
                .buttonStyle(.plain)
                .disabled(priorityRank >= model.providerPriority.count - 1)
                .accessibilityLabel("Move \(provider.displayName) down in priority")
            }
            .padding(.leading, 4)

            HStack(spacing: 4) {
                Circle()
                    .fill(connectionStatusColor(state.connectionStatus))
                    .frame(width: 6, height: 6)
                Text(state.connectionStatus.displayName)
                    .font(.caption2)
                    .foregroundStyle(connectionStatusTextColor(state.connectionStatus))
            }
            .padding(.leading, 4)

            Spacer()

            Toggle("", isOn: Binding(
                get: { state.config.isEnabled },
                set: { model.setProviderEnabled($0, for: provider) }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)
        }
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
        case 0: return DoomTheme.accent.opacity(0.2)
        default: return DoomTheme.control.opacity(0.6)
        }
    }

    private func priorityRankBadgeForeground(_ rank: Int) -> Color {
        switch rank {
        case 0: return DoomTheme.accentText
        default: return DoomTheme.textSecondary
        }
    }

    @ViewBuilder
    private func providerBaseURLView(provider: ProviderID) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xxs) {
            Text("Base URL")
                .font(.subheadline)
                .foregroundStyle(DoomTheme.textSecondary)

            HStack {
                TextField(
                    ProviderID.freeLLMAPI.defaultBaseURL.absoluteString,
                    text: $freeLLMAPIBaseURL
                )
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    model.setCustomBaseURL(freeLLMAPIBaseURL, for: .freeLLMAPI)
                }

                Button("Save") {
                    model.setCustomBaseURL(freeLLMAPIBaseURL, for: .freeLLMAPI)
                }
                .buttonStyle(.bordered)

                if freeLLMAPIBaseURL != ProviderID.freeLLMAPI.defaultBaseURL.absoluteString {
                    Button("Reset") {
                        freeLLMAPIBaseURL = ProviderID.freeLLMAPI.defaultBaseURL.absoluteString
                        model.setCustomBaseURL("", for: .freeLLMAPI)
                    }
                    .buttonStyle(.bordered)
                }
            }

            Text("Default: http://localhost:3001/v1 (compatible with OpenAI-compatible proxies, Ollama, LocalAI)")
                .font(.footnote)
                .foregroundStyle(DoomTheme.textTertiary)
        }
    }

    @ViewBuilder
    private func providerAPIKeyView(provider: ProviderID, state: ProviderCardState, isReplacing: Bool) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xxs) {
            Text("API Key")
                .font(.subheadline)
                .foregroundStyle(DoomTheme.textSecondary)

            if state.hasKey && !isReplacing {
                HStack {
                    Text("Saved in Keychain")
                        .font(.body)
                        .foregroundStyle(DoomTheme.accentText)

                    Spacer()

                    Button(state.isTestingConnection ? "Testing…" : "Test Connection") {
                        Task {
                            await model.testConnection(for: provider)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(state.isTestingConnection)

                    Button("Replace…") {
                        replacingKeyProviders.insert(provider)
                    }
                    .buttonStyle(.bordered)

                    Button("Remove") {
                        providerToRemoveKey = provider
                        model.isRemoveKeyAlertPresented = true
                    }
                    .buttonStyle(.bordered)
                }

                if state.isTestingConnection {
                    HStack(spacing: DoomTheme.Spacing.xs) {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text("Verifying connection to \(provider.displayName)…")
                            .font(.caption)
                            .foregroundStyle(DoomTheme.textSecondary)
                    }
                } else if let result = state.statusMessage {
                    Text(result)
                        .font(.caption)
                        .foregroundStyle(state.connectionStatus.isConnected ? DoomTheme.accentText : DoomTheme.error)
                }
            } else {
                HStack {
                    SecureField(
                        provider == .freeLLMAPI ? "API Key (optional for local gateway)" : "Paste your \(provider.displayName) API key",
                        text: Binding(
                            get: { keyInputs[provider] ?? "" },
                            set: { keyInputs[provider] = $0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)

                    Button("Save") {
                        let key = keyInputs[provider] ?? ""
                        Task {
                            await model.saveAPIKey(key, for: provider)
                            replacingKeyProviders.remove(provider)
                            keyInputs[provider] = ""
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(DoomTheme.accent)
                    .disabled(model.isSavingKey)

                    if isReplacing {
                        Button("Cancel") {
                            replacingKeyProviders.remove(provider)
                            keyInputs[provider] = ""
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if let error = state.statusMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(DoomTheme.error)
                }
            }
        }
    }

    @ViewBuilder
    private func providerModelView(provider: ProviderID, state: ProviderCardState) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xxs) {
            HStack {
                Text("Model Selection")
                    .font(.subheadline)
                    .foregroundStyle(DoomTheme.textSecondary)

                Spacer()

                if state.isLoadingModels {
                    ProgressView()
                        .scaleEffect(0.6)
                } else {
                    Button("Refresh Models") {
                        Task {
                            await model.fetchModels(for: provider)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.caption2)
                    .foregroundStyle(DoomTheme.accentText)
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
                    .foregroundStyle(DoomTheme.textPrimary)
            }
        }
    }

    // MARK: - 3. MODEL LIBRARY SECTION

    private var modelLibrarySection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            cardContainer {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                    Text("Model Catalogue & Capabilities")
                        .font(.headline)
                        .foregroundStyle(DoomTheme.textPrimary)

                    Text("Browse models across Gemini, Groq, and FreeLLMAPI. Inspect context windows, capabilities, and select active models.")
                        .font(.footnote)
                        .foregroundStyle(DoomTheme.textTertiary)

                    // Search & Filters
                    HStack(spacing: DoomTheme.Spacing.s) {
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(DoomTheme.textTertiary)
                            TextField("Search models by name or identifier...", text: $model.modelSearchText)
                                .textFieldStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(DoomTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))

                        // Provider Filter Segment
                        Picker("Provider", selection: $model.modelProviderFilter) {
                            Text("All").tag(ProviderID?.none)
                            ForEach(ProviderID.allCases, id: \.self) { p in
                                Text(p.displayName).tag(ProviderID?.some(p))
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 260)
                    }
                }
            }

            // Models List
            let models = model.filteredModels
            if models.isEmpty {
                cardContainer {
                    VStack(spacing: DoomTheme.Spacing.s) {
                        Image(systemName: "cpu")
                            .font(.system(size: 28))
                            .foregroundStyle(DoomTheme.steel)
                        Text(model.modelSearchText.isEmpty ? "No models loaded yet. Open Providers tab to refresh models." : "No models match your search.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DoomTheme.Spacing.l)
                }
            } else {
                VStack(spacing: DoomTheme.Spacing.xs) {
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

        cardContainer {
            HStack(spacing: DoomTheme.Spacing.m) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(modelItem.displayName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DoomTheme.textPrimary)

                        Text(providerID.displayName)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(DoomTheme.control)
                            .foregroundStyle(DoomTheme.textSecondary)
                            .clipShape(Capsule())

                        if isSelected {
                            Text("ACTIVE")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(DoomTheme.accent.opacity(0.2))
                                .foregroundStyle(DoomTheme.accentText)
                                .clipShape(Capsule())
                        }
                    }

                    Text(modelItem.id)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(DoomTheme.textTertiary)

                    // Capabilities tags
                    HStack(spacing: 4) {
                        if let ctx = modelItem.contextWindow {
                            let kTokens = ctx >= 1000 ? "\(ctx / 1000)k" : "\(ctx)"
                            capabilityTag("Context: \(kTokens)", color: DoomTheme.steel)
                        }
                        if let caps = modelItem.capabilities {
                            ForEach(caps, id: \.self) { cap in
                                capabilityTag(cap, color: DoomTheme.accent.opacity(0.7))
                            }
                        }
                    }
                    .padding(.top, 2)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DoomTheme.accentText)
                } else {
                    Button("Select") {
                        model.selectModel(modelItem.id, for: providerID)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    private func capabilityTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .medium))
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(color.opacity(0.2))
            .foregroundStyle(DoomTheme.textSecondary)
            .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    // MARK: - 4. ROUTING SECTION

    private var routingSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            // Priority Reordering & Failover Engine Settings
            cardContainer {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Provider Priority & Failover Chain")
                                .font(.headline)
                                .foregroundStyle(DoomTheme.textPrimary)
                            Text("Requests always start at your 1st Choice provider and automatically fall back down the sequence on errors.")
                                .font(.footnote)
                                .foregroundStyle(DoomTheme.textTertiary)
                        }
                        Spacer()

                        Toggle("Failover", isOn: Binding(
                            get: { model.isFailoverEnabled },
                            set: { model.setFailoverEnabled($0) }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }

                    Divider().background(DoomTheme.steel.opacity(0.3))

                    // Reorder List
                    VStack(spacing: DoomTheme.Spacing.xs) {
                        ForEach(Array(model.providerPriority.enumerated()), id: \.element) { index, provider in
                            let isPrimary = (index == 0)
                            let isEnabled = model.providerStates[provider]?.config.isEnabled ?? false

                            HStack(spacing: DoomTheme.Spacing.s) {
                                Text("\(index + 1)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(isPrimary ? DoomTheme.primaryButtonText : DoomTheme.textPrimary)
                                    .frame(width: 20, height: 20)
                                    .background(isPrimary ? DoomTheme.accent : DoomTheme.control)
                                    .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Text(provider.displayName)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(DoomTheme.textPrimary)

                                        Text(priorityRankBadgeText(index))
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(priorityRankBadgeBackground(index))
                                            .foregroundStyle(priorityRankBadgeForeground(index))
                                            .clipShape(Capsule())
                                    }

                                    let modelName = model.providerStates[provider]?.config.selectedModel ?? "Default"
                                    Text("Model: \(modelName)")
                                        .font(.caption2)
                                        .foregroundStyle(DoomTheme.textTertiary)
                                }

                                Spacer()

                                HStack(spacing: 4) {
                                    Button(action: { model.moveProviderUp(provider) }) {
                                        Image(systemName: "arrow.up")
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(6)
                                            .background(DoomTheme.control)
                                            .clipShape(RoundedRectangle(cornerRadius: 4))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index == 0)

                                    Button(action: { model.moveProviderDown(provider) }) {
                                        Image(systemName: "arrow.down")
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(6)
                                            .background(DoomTheme.control)
                                            .clipShape(RoundedRectangle(cornerRadius: 4))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index >= model.providerPriority.count - 1)
                                }

                                Toggle("", isOn: Binding(
                                    get: { isEnabled },
                                    set: { model.setProviderEnabled($0, for: provider) }
                                ))
                                .toggleStyle(.switch)
                                .controlSize(.small)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }

            // Real Execution History
            cardContainer {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                    HStack {
                        Text("RECENT ROUTING EXECUTION HISTORY")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomTheme.textTertiary)

                        Spacer()

                        Button("Refresh") {
                            Task { await model.refreshAnalytics() }
                        }
                        .buttonStyle(.plain)
                        .font(.caption2)
                        .foregroundStyle(DoomTheme.accentText)
                    }

                    if model.recentRoutingEvents.isEmpty {
                        Text("No routing events recorded yet. Requests made via the global shortcut will be logged here.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
                            .padding(.vertical, DoomTheme.Spacing.s)
                    } else {
                        VStack(spacing: DoomTheme.Spacing.xs) {
                            ForEach(model.recentRoutingEvents.prefix(15)) { event in
                                HStack(spacing: DoomTheme.Spacing.s) {
                                    // Status icon
                                    Image(systemName: event.isSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundStyle(event.isSuccess ? DoomTheme.accentText : DoomTheme.error)
                                        .font(.system(size: 12))

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            if let winner = event.winningProvider {
                                                Text(winner.displayName)
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(DoomTheme.textPrimary)
                                            } else {
                                                Text("All Providers Failed")
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(DoomTheme.error)
                                            }

                                            if event.didFailover {
                                                Text("FAILOVER")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .padding(.horizontal, 4)
                                                    .padding(.vertical, 1)
                                                    .background(DoomTheme.warning.opacity(0.2))
                                                    .foregroundStyle(DoomTheme.warning)
                                                    .clipShape(Capsule())
                                            }
                                        }

                                        let attempts = event.attemptedProviders.map(\.displayName).joined(separator: " → ")
                                        Text("Attempted: \(attempts)")
                                            .font(.system(.caption2, design: .monospaced))
                                            .foregroundStyle(DoomTheme.textTertiary)
                                    }

                                    Spacer()

                                    Text("\(String(format: "%.2f", event.durationSeconds))s")
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(DoomTheme.textSecondary)

                                    let formatter = DateFormatter()
                                    let _ = formatter.timeStyle = .medium
                                    Text(formatter.string(from: event.timestamp))
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(DoomTheme.textTertiary)
                                }
                                .padding(.vertical, 3)
                                Divider().background(DoomTheme.steel.opacity(0.2))
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 5. PERFORMANCE SECTION

    private var performanceSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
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

                Button(role: .destructive, action: {
                    model.isClearAnalyticsDialogPresented = true
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "trash")
                        Text("Clear Analytics")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            // Stat Cards Grid
            let summary = model.analyticsSummary ?? AnalyticsSummary.compute(from: [], filter: model.analyticsTimeFilter)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: DoomTheme.Spacing.m) {
                kpiMetricCard(
                    title: "Total Requests",
                    value: "\(summary.totalRequests)",
                    icon: "arrow.up.arrow.down",
                    color: DoomTheme.textPrimary
                )

                let successText = summary.successRate.map { "\(String(format: "%.1f", $0 * 100))%" } ?? "N/A"
                kpiMetricCard(
                    title: "Success Rate",
                    value: successText,
                    icon: "checkmark.circle",
                    color: summary.successRate != nil ? DoomTheme.accentText : DoomTheme.textTertiary
                )

                let latencyText = summary.averageLatencySeconds.map { "\(String(format: "%.2f", $0))s" } ?? "—"
                kpiMetricCard(
                    title: "Average Latency",
                    value: latencyText,
                    icon: "clock",
                    color: DoomTheme.textPrimary
                )

                let ttftText = summary.averageTimeToFirstTokenSeconds.map { "\(String(format: "%.2f", $0))s" } ?? "—"
                kpiMetricCard(
                    title: "Avg Time-to-First-Token",
                    value: ttftText,
                    icon: "bolt.horizontal",
                    color: DoomTheme.textPrimary
                )

                let tokensText = summary.totalTokensUsed.map { "\($0)" } ?? "—"
                kpiMetricCard(
                    title: "Total Tokens Recorded",
                    value: tokensText,
                    icon: "number",
                    color: DoomTheme.textPrimary
                )

                let failoverText = summary.failoverRate.map { "\(String(format: "%.1f", $0 * 100))%" } ?? "0%"
                kpiMetricCard(
                    title: "Failover Rate",
                    value: failoverText,
                    icon: "arrow.triangle.branch",
                    color: summary.failoverCount > 0 ? DoomTheme.warning : DoomTheme.textSecondary
                )
            }

            // Provider Traffic Distribution
            cardContainer {
                VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                    Text("TRAFFIC DISTRIBUTION BY PROVIDER")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomTheme.textTertiary)

                    if summary.totalRequests == 0 {
                        Text("No telemetry data for the selected time window.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
                    } else {
                        VStack(spacing: DoomTheme.Spacing.s) {
                            ForEach(ProviderID.allCases, id: \.self) { p in
                                let count = summary.providerDistribution[p] ?? 0
                                let pct = summary.totalRequests > 0 ? (Double(count) / Double(summary.totalRequests)) : 0.0

                                HStack(spacing: DoomTheme.Spacing.s) {
                                    Text(p.displayName)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(DoomTheme.textPrimary)
                                        .frame(width: 100, alignment: .leading)

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(DoomTheme.control)
                                                .frame(height: 8)

                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(DoomTheme.accent)
                                                .frame(width: max(0, geo.size.width * CGFloat(pct)), height: 8)
                                        }
                                    }
                                    .frame(height: 8)

                                    Text("\(count) (\(Int(pct * 100))%)")
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(DoomTheme.textSecondary)
                                        .frame(width: 80, alignment: .trailing)
                                }
                            }
                        }
                    }
                }
            }

            // Privacy Assurance Card
            cardContainer {
                HStack(spacing: DoomTheme.Spacing.s) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(DoomTheme.accentText)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("STRICT OPERATIONAL PRIVACY GUARANTEE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomTheme.textPrimary)

                        Text("DOOM records strictly operational timestamps, provider IDs, latencies, and token counts. User query text, generated answers, conversation context, window metadata, and API keys are NEVER logged or saved.")
                            .font(.caption2)
                            .foregroundStyle(DoomTheme.textTertiary)
                    }
                }
            }
        }
    }

    private func kpiMetricCard(title: String, value: String, icon: String, color: Color) -> some View {
        cardContainer {
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                HStack {
                    Image(systemName: icon)
                        .foregroundStyle(DoomTheme.textTertiary)
                        .font(.system(size: 12))
                    Spacer()
                }

                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)

                Text(title)
                    .font(.caption)
                    .foregroundStyle(DoomTheme.textSecondary)
            }
        }
    }

    // MARK: - 6. DIAGNOSTICS SECTION

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            // Actions Row
            HStack {
                Text("System Diagnostics & Health Check")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Spacer()

                Button(action: {
                    Task { await model.runDiagnostics() }
                }) {
                    HStack(spacing: 4) {
                        if model.isRunningDiagnostics {
                            ProgressView()
                                .scaleEffect(0.6)
                        } else {
                            Image(systemName: "stethoscope")
                        }
                        Text("Run Diagnostics")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(DoomTheme.accent)
                .disabled(model.isRunningDiagnostics)

                Button(action: {
                    model.prepareExportDiagnostics()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Export Redacted Report")
                    }
                }
                .buttonStyle(.bordered)
            }

            // Diagnostics Overview Card
            if let report = model.diagnosticsReport {
                cardContainer {
                    VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                        Text("ENVIRONMENT & RUNTIME")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomTheme.textTertiary)

                        HStack(spacing: DoomTheme.Spacing.l) {
                            diagnosticsLine(label: "DOOM Version", value: "\(report.appVersion) (Build \(report.appBuild))")
                            diagnosticsLine(label: "macOS", value: report.operatingSystemVersion)
                            diagnosticsLine(label: "Bundle ID", value: report.bundleIdentifier)
                        }

                        Divider().background(DoomTheme.steel.opacity(0.3))

                        Text("ROUTING ENGINE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomTheme.textTertiary)

                        HStack(spacing: DoomTheme.Spacing.l) {
                            diagnosticsLine(label: "Primary Provider", value: report.activeProvider.displayName)
                            diagnosticsLine(label: "Failover Engine", value: report.isFailoverEnabled ? "ENABLED" : "DISABLED")
                            diagnosticsLine(label: "Total Tracked", value: "\(report.totalRequestsTracked)")
                        }
                    }
                }

                // Recent Issues Card
                cardContainer {
                    VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                        Text("DIAGNOSTIC ISSUES LOG")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(DoomTheme.textTertiary)

                        if report.recentIssues.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(DoomTheme.accentText)
                                Text("All provider endpoints and routing mechanisms healthy. Zero active failure states.")
                                    .font(.footnote)
                                    .foregroundStyle(DoomTheme.textSecondary)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(report.recentIssues, id: \.self) { issue in
                                    HStack(spacing: 6) {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .foregroundStyle(DoomTheme.warning)
                                        Text(issue)
                                            .font(.system(.caption, design: .monospaced))
                                            .foregroundStyle(DoomTheme.textPrimary)
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                cardContainer {
                    VStack(spacing: DoomTheme.Spacing.s) {
                        Image(systemName: "stethoscope")
                            .font(.system(size: 28))
                            .foregroundStyle(DoomTheme.steel)
                        Text("Click \"Run Diagnostics\" above to test all provider endpoints and verify system integrity.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DoomTheme.Spacing.l)
                }
            }
        }
    }

    private func diagnosticsLine(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(DoomTheme.textTertiary)
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(DoomTheme.textPrimary)
        }
    }

    private var diagnosticsExportSheet: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            HStack {
                Text("Redacted Diagnostics Report")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Spacer()

                Button("Close") {
                    model.isExportDiagnosticsSheetPresented = false
                }
                .buttonStyle(.bordered)
            }

            Text("This report is 100% sanitized. It contains system health metrics, component reachability, and configuration states. Zero prompts, answers, or credentials are included.")
                .font(.footnote)
                .foregroundStyle(DoomTheme.textTertiary)

            ScrollView {
                Text(model.exportedReportText)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(DoomTheme.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(DoomTheme.Spacing.s)
                    .background(DoomTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            }
            .frame(minHeight: 280)

            HStack {
                Spacer()
                Button(action: {
                    onCopyReport?(model.exportedReportText)
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                        Text("Copy Report to Clipboard")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(DoomTheme.accent)
            }
        }
        .padding(DoomTheme.Spacing.l)
        .frame(minWidth: 540, minHeight: 440)
        .background(DoomTheme.surfaceHigh)
    }

    // MARK: - 7. SYSTEM SETTINGS & PRIVACY (Collapsible)

    private var systemSettingsSection: some View {
        cardContainer {
            DisclosureGroup(
                isExpanded: $isSystemSettingsExpanded,
                content: {
                    VStack(alignment: .leading, spacing: DoomTheme.Spacing.l) {
                        Divider().background(DoomTheme.steel.opacity(0.3))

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
                            .foregroundStyle(DoomTheme.textSecondary)
                        Text("System Settings, Shortcuts & Privacy Mode")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DoomTheme.textPrimary)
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
                .foregroundStyle(DoomTheme.textPrimary)

            if model.isSetupComplete {
                HStack(spacing: DoomTheme.Spacing.xs) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DoomTheme.accentText)
                    Text("Setup complete")
                        .font(.body)
                        .foregroundStyle(DoomTheme.accentText)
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
                                .tint(DoomTheme.accent)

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
                .foregroundStyle(isOk ? DoomTheme.accentText : DoomTheme.warning)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(DoomTheme.textPrimary)

                Text(statusWord)
                    .font(.caption)
                    .foregroundStyle(isOk ? DoomTheme.accentText : DoomTheme.warning)
            }

            Spacer()

            actions()
        }
    }

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text("Global Shortcuts")
                .font(.subheadline.bold())
                .foregroundStyle(DoomTheme.textPrimary)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ask AI Selection")
                        .font(.body)
                        .foregroundStyle(DoomTheme.textPrimary)
                    Text("Press & release Fn + Control + Option simultaneously within 2.0s")
                        .font(.caption)
                        .foregroundStyle(DoomTheme.textTertiary)
                }
                Spacer()
                Text("Fn ⌃ ⌥")
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(DoomTheme.control)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(DoomTheme.textPrimary)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Toggle Floating Panel")
                        .font(.body)
                        .foregroundStyle(DoomTheme.textPrimary)
                    Text("Global hotkey to show/hide the last response overlay")
                        .font(.caption)
                        .foregroundStyle(DoomTheme.textTertiary)
                }
                Spacer()
                Text("⌥ ⌃ ␣")
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(DoomTheme.control)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(DoomTheme.textPrimary)
            }
        }
    }

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text("Privacy & Screen Sharing Protection")
                .font(.subheadline.bold())
                .foregroundStyle(DoomTheme.textPrimary)

            Toggle("Privacy Mode (Exclude DOOM from screen recordings)", isOn: $model.isPrivacyModeEnabled)
                .toggleStyle(.switch)
                .foregroundStyle(DoomTheme.textPrimary)

            Text("Prevents DOOM overlays from appearing in screen shares, QuickTime recordings, and captured windows.")
                .font(.caption)
                .foregroundStyle(DoomTheme.textTertiary)
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
            Text("About DOOM")
                .font(.subheadline.bold())
                .foregroundStyle(DoomTheme.textPrimary)

            Text("DOOM is a high-performance native macOS AI assistant built with Swift, SwiftUI, and AppKit. Designed for instant text processing with intelligent multi-provider failover and privacy-first architecture.")
                .font(.caption)
                .foregroundStyle(DoomTheme.textTertiary)

            Text(model.phaseNote)
                .font(.caption2)
                .foregroundStyle(DoomTheme.textTertiary)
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
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
        )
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
        case .connected: return DoomTheme.accent
        case .connecting: return DoomTheme.warning
        case .rateLimited: return DoomTheme.warning
        case .serviceUnavailable, .networkUnavailable, .authenticationFailed, .invalidConfiguration, .unknownError:
            return DoomTheme.error
        case .notConfigured:
            return DoomTheme.steel
        }
    }

    private func connectionStatusTextColor(_ status: ProviderConnectionStatus) -> Color {
        switch status {
        case .connected: return DoomTheme.accentText
        case .connecting, .rateLimited: return DoomTheme.warning
        case .serviceUnavailable, .networkUnavailable, .authenticationFailed, .invalidConfiguration, .unknownError:
            return DoomTheme.error
        case .notConfigured:
            return DoomTheme.textTertiary
        }
    }

    // MARK: - Gemini Web Section

    private var geminiWebSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            // Header card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("GEMINI WEB EMBEDDED ENGINE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(2.0)
                            .foregroundStyle(DoomTheme.accentText)

                        Text("Genuine Google Gemini Web Application")
                            .font(.title3.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                    }

                    Spacer()

                    Toggle("Enable Gemini Web", isOn: Binding(
                        get: { model.isGeminiWebEnabled },
                        set: { model.setGeminiWebEnabled($0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }

                Text("Embedded directly inside DOOM's floating response panel using isolated Apple WebKit. Switch anytime using the DOOM | GEMINI segmented mode switcher in the panel header.")
                    .font(.footnote)
                    .foregroundStyle(DoomTheme.textSecondary)
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )

            // Security & Specifications Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("Security & Privacy Architecture")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Divider().background(DoomTheme.steel.opacity(0.3))

                VStack(spacing: DoomTheme.Spacing.xs) {
                    HStack {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(DoomTheme.accent)
                        Text("Session Isolation")
                            .font(.subheadline.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Spacer()
                        Text("Isolated WKWebsiteDataStore")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }

                    HStack {
                        Image(systemName: "hand.raised.fill")
                            .foregroundStyle(DoomTheme.accent)
                        Text("Zero Interception")
                            .font(.subheadline.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Spacer()
                        Text("No cookie or auth harvesting")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }

                    HStack {
                        Image(systemName: "globe")
                            .foregroundStyle(DoomTheme.accent)
                        Text("Target URL")
                            .font(.subheadline.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Spacer()
                        Text("https://gemini.google.com/")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(DoomTheme.accentText)
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )

            // Maintenance & Session Management
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("Session & Cache Management")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Text("If Google accounts or login states need to be reset, or if authentication becomes restricted, clear all embedded web storage or open Gemini in Safari.")
                    .font(.footnote)
                    .foregroundStyle(DoomTheme.textSecondary)

                Divider().background(DoomTheme.steel.opacity(0.3))

                HStack(spacing: DoomTheme.Spacing.s) {
                    Button(action: {
                        model.isClearGeminiSessionAlertPresented = true
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "trash")
                            Text("Clear Web Session Data")
                        }
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(DoomTheme.error)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(DoomTheme.control)
                        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    }
                    .buttonStyle(.plain)

                    if let onOpenInSafari = onOpenInSafari {
                        Button(action: onOpenInSafari) {
                            HStack(spacing: 6) {
                                Image(systemName: "safari")
                                Text("Open Gemini in Safari")
                            }
                            .font(.system(.subheadline, weight: .medium))
                            .foregroundStyle(DoomTheme.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(DoomTheme.control)
                            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    if let msg = model.geminiSessionStatusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(DoomTheme.accent)
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )
        }
    }

    // MARK: - Autonomous Section

    private var autonomousSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            // Header card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AUTONOMOUS INTELLIGENCE ENGINE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(2.0)
                            .foregroundStyle(DoomTheme.accentText)

                        Text("Multi-Step Autonomous Execution")
                            .font(.title3.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                    }

                    Spacer()

                    Toggle("Enable Autonomous Engine", isOn: Binding(
                        get: { model.isAutonomousEnabled },
                        set: { model.setAutonomousEnabled($0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }

                Text("Decomposes complex requests into structured task plans, invokes verified local tools, and enforces 3-level safety permissions with strict human-in-the-loop approvals.")
                    .font(.footnote)
                    .foregroundStyle(DoomTheme.textSecondary)
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )

            // Safety & Limits Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                Text("Execution Limits & Safeguards")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Divider().background(DoomTheme.steel.opacity(0.3))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Maximum Sequential Steps")
                            .font(.subheadline.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Hard loop guard preventing uncontrolled recursive autonomous execution.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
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
                    .font(.system(.body, design: .monospaced))
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Step Timeout")
                            .font(.subheadline.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Maximum duration in seconds before aborting a single autonomous step.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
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
                    .font(.system(.body, design: .monospaced))
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Require Approval for Sensitive Tools")
                            .font(.subheadline.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Level 3 actions (modifying files, running shell commands) require explicit human confirmation.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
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
                    .controlSize(.small)
                }
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )

            // Tool Permission Levels Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("Tool Safety Hierarchy")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Divider().background(DoomTheme.steel.opacity(0.3))

                VStack(spacing: DoomTheme.Spacing.xs) {
                    permissionLevelRow(
                        level: "Level 1: Read-Only",
                        color: DoomTheme.accent,
                        tools: "Code Analysis · Text Analysis · Math / Calculation",
                        policy: "Automatic execution (Completely Safe)"
                    )
                    permissionLevelRow(
                        level: "Level 2: Reversible",
                        color: DoomTheme.warning,
                        tools: "Patch Preparation · Draft Preparation",
                        policy: "Staged / Sandboxed execution"
                    )
                    permissionLevelRow(
                        level: "Level 3: Sensitive",
                        color: DoomTheme.error,
                        tools: "File Modification · Command Execution",
                        policy: "Strict Human Approval Required"
                    )
                }
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )
        }
    }

    private func permissionLevelRow(level: String, color: Color, tools: String, policy: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 8, height: 8)
                    Text(level)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DoomTheme.textPrimary)
                }
                Text(tools)
                    .font(.caption)
                    .foregroundStyle(DoomTheme.textTertiary)
            }
            Spacer()
            Text(policy)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(color.opacity(0.12))
                .clipShape(Capsule())
        }
        .padding(.vertical, 4)
    }

    private var workspaceSection: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            // Header card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
                Text("WORKSPACE & APPEARANCE")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundStyle(DoomTheme.accentText)

                Text("Theme & Floating Panel Workspace")
                    .font(.title3.bold())
                    .foregroundStyle(DoomTheme.textPrimary)

                Text("Customize system-wide visual themes, floating panel geometry, layout memory, and keyboard shortcuts.")
                    .font(.footnote)
                    .foregroundStyle(DoomTheme.textSecondary)
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )

            // Dynamic Theme Switcher Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                Text("Visual Theme")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Divider().background(DoomTheme.steel.opacity(0.3))

                HStack(spacing: DoomTheme.Spacing.m) {
                    ForEach(AppTheme.allCases) { theme in
                        Button(action: {
                            model.setAppTheme(theme)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: theme == .dark ? "moon.stars.fill" : "sun.max.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(model.appTheme == theme ? DoomTheme.accentText : DoomTheme.textSecondary)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(theme.displayName) Mode")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(model.appTheme == theme ? DoomTheme.textPrimary : DoomTheme.textSecondary)

                                    Text(theme == .dark ? "#131314 canvas, silver text" : "#FFFFFF canvas, dark text")
                                        .font(.caption2)
                                        .foregroundStyle(DoomTheme.textTertiary)
                                }
                                Spacer()
                                if model.appTheme == theme {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(DoomTheme.accentText)
                                }
                            }
                            .padding(DoomTheme.Spacing.m)
                            .background(model.appTheme == theme ? DoomTheme.accent.opacity(0.12) : DoomTheme.control.opacity(0.5))
                            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                                    .stroke(model.appTheme == theme ? DoomTheme.accentText : DoomTheme.steel.opacity(0.3), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )

            // Panel Geometry & Layout Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                Text("Floating Panel Dimensions & Memory")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Divider().background(DoomTheme.steel.opacity(0.3))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Remember Panel Size & Position")
                            .font(.subheadline.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Preserves your preferred floating panel position and dimensions across launches and mode switches.")
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { model.restorePanelLayout },
                        set: { model.setRestorePanelLayout($0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }

                Divider().background(DoomTheme.steel.opacity(0.2))

                HStack(spacing: DoomTheme.Spacing.m) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DOOM Mode Dimensions")
                            .font(.caption.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Default: 560 × 460 pt (Min: 380 × 300 pt)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Gemini Mode Dimensions")
                            .font(.caption.bold())
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Default: 900 × 700 pt (Min: 520 × 420 pt)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }
                }

                Divider().background(DoomTheme.steel.opacity(0.2))

                HStack {
                    Text("Boundary Clamping: Prevents panel from being lost off-screen when disconnecting displays.")
                        .font(.caption2)
                        .foregroundStyle(DoomTheme.textTertiary)
                    Spacer()
                    Button("Reset Window Layout") {
                        model.resetPanelLayout()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )

            // Shortcuts Reference Card
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                Text("Dedicated Keyboard Shortcuts")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Divider().background(DoomTheme.steel.opacity(0.3))

                VStack(spacing: DoomTheme.Spacing.xs) {
                    shortcutReferenceRow(
                        title: "Shortcut A: Multi-Provider AI Activation",
                        keys: "fn + ⌃ + ⌥",
                        description: "Acquires selected text in any app and queries the active AI provider in DOOM mode."
                    )
                    shortcutReferenceRow(
                        title: "Shortcut B: Master Copy",
                        keys: "⌃ + ⇧ + Space",
                        description: "Acquires selected text in any app, validates, and copies it directly to your system clipboard."
                    )
                    shortcutReferenceRow(
                        title: "Toggle Floating Panel",
                        keys: "⌃ + ⇧ + H",
                        description: "Toggles floating panel visibility while preserving conversation and web session."
                    )
                }
            }
            .padding(DoomTheme.Spacing.m)
            .background(DoomTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                    .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
            )
        }
    }

    private func shortcutReferenceRow(title: String, keys: String, description: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DoomTheme.textPrimary)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(DoomTheme.textTertiary)
            }
            Spacer()
            Text(keys)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.accentText)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(DoomTheme.control)
                .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                        .stroke(DoomTheme.steel.opacity(0.4), lineWidth: 1)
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
            HStack(spacing: 10) {
                Image(systemName: section.iconName)
                    .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(
                        isSelected
                            ? DoomCyberTheme.electricCyan
                            : (isHovered ? DoomCyberTheme.icyBlue : DoomCyberTheme.mutedSteel)
                    )
                    .frame(width: 22)
                    .shadow(
                        color: isSelected ? DoomCyberTheme.electricCyan.opacity(0.8) : Color.clear,
                        radius: 5
                    )

                if isExpanded {
                    Text(section.rawValue)
                        .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(
                            isSelected
                                ? Color.white
                                : (isHovered ? DoomCyberTheme.restrainedSilver : DoomCyberTheme.mutedSteel)
                        )
                        .lineLimit(1)
                    Spacer()
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, isExpanded ? 10 : 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        isSelected
                            ? DoomCyberTheme.electricCyan.opacity(0.15)
                            : (isHovered ? DoomCyberTheme.elevatedGraphite.opacity(0.7) : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected
                            ? DoomCyberTheme.electricCyan
                            : (isHovered ? DoomCyberTheme.electricCyan.opacity(0.3) : Color.clear),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .shadow(
                color: isSelected ? DoomCyberTheme.electricCyan.opacity(0.35) : Color.clear,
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
}
