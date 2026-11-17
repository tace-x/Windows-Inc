import SwiftUI
import DoomCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Complete Carbon Black & Emerald Overview Dashboard for DOOM OS,
/// rebuilt to visually match the exact reference specification.
@MainActor
public struct CyberOverviewView: View {
    @Bindable public var model: MainWindowModel

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 1. Intelligence Engine Hero Card
            intelligenceEngineHeroCard

            // 2. Active Primary Provider Routing Pipeline
            ProviderPriorityPipelineView(model: model)

            // 3. Five Metrics Cards
            CyberMetricsGrid(model: model)

            // 4. Quick Access Commands
            quickAccessCommandsSection

            // 5. Screen Sharing & Privacy Controls
            screenSharingAndPrivacySection

            // 6. Recent Operational Activity with Emerald Waveform
            recentOperationalActivitySection
        }
    }

    // MARK: - 1. Intelligence Engine Hero Card

    private var intelligenceEngineHeroCard: some View {
        let unconfiguredCount = ProviderID.allCases.filter { model.providerStates[$0]?.hasKey != true }.count

        return ZStack {
            // Flowing Emerald Waveform Background
            EmeraldWaveformView(height: 120, baselineRatio: 0.52, amplitudeScale: 1.0, waveCount: 4)
                .padding(.horizontal, 40)
                .allowsHitTesting(false)

            HStack(alignment: .center) {
                // Left Column: Intelligence Engine Title, Subtitle, & Pulse Line
                VStack(alignment: .leading, spacing: 6) {
                    Text("Intelligence Engine")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                    Text("Multi-Provider AI Orchestration\nwith Automatic Failover")
                        .font(.system(size: 11.5, weight: .regular))
                        .lineSpacing(2.5)
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

                    // Emerald Pulse Line
                    emeraldPulseLine
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer()

                // Right Column: System Status & Attention Needed Badge
                VStack(alignment: .trailing, spacing: 8) {
                    Text("System Status")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)

                    if unconfiguredCount > 0 {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(DoomCarbonEmeraldTheme.warning)

                            Text("Attention Needed")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        }

                        Button(action: {
                            model.setControlCenterSection(.providers)
                        }) {
                            HStack(spacing: 8) {
                                Text("\(unconfiguredCount)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Color.black)
                                    .frame(width: 18, height: 18)
                                    .background(DoomCarbonEmeraldTheme.primaryEmerald)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))

                                Text(unconfiguredCount == 1 ? "provider needs configuration" : "providers need configuration")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(DoomCarbonEmeraldTheme.secondaryBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .help("Configure AI Providers")
                    } else {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                            Text("Operational")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        }

                        Button(action: {
                            model.setControlCenterSection(.providers)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(Color.black)
                                    .frame(width: 18, height: 18)
                                    .background(DoomCarbonEmeraldTheme.primaryEmerald)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))

                                Text("all providers configured")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(DoomCarbonEmeraldTheme.secondaryBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .help("Manage Providers")
                    }
                }
                .frame(alignment: .trailing)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .frame(maxWidth: .infinity)
        .background(DoomCarbonEmeraldTheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
        )
    }

    // MARK: - Small Emerald Pulse Line

    private var emeraldPulseLine: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let pulse = (sin(time * 2.2) + 1.0) * 0.5 // 0.0 ... 1.0
            let glowAlpha = 0.45 + 0.45 * pulse

            HStack(spacing: 0) {
                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.4 + 0.3 * pulse))
                    .frame(width: 34, height: 1.5)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: 7))
                    path.addLine(to: CGPoint(x: 8, y: 7))
                    path.addLine(to: CGPoint(x: 12, y: 1))
                    path.addLine(to: CGPoint(x: 18, y: 13))
                    path.addLine(to: CGPoint(x: 23, y: 4))
                    path.addLine(to: CGPoint(x: 27, y: 7))
                    path.addLine(to: CGPoint(x: 35, y: 7))
                }
                .stroke(DoomCarbonEmeraldTheme.brightEmerald, lineWidth: 1.8)
                .frame(width: 35, height: 14)
                .shadow(color: DoomCarbonEmeraldTheme.brightEmerald.opacity(glowAlpha), radius: 3 + 2 * pulse)

                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.3 + 0.2 * pulse))
                    .frame(width: 44, height: 1.5)
            }
        }
    }

    // MARK: - 4. Quick Access Commands

    private var quickAccessCommandsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header: "▶ Quick Access Commands"
            HStack(spacing: 6) {
                Image(systemName: "arrowtriangle.right.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Text("Quick Access Commands")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
            }
            .padding(.leading, 2)

            HStack(spacing: 12) {
                quickAccessButton(
                    title: "Manage Providers",
                    icon: "cylinder.split.1x2",
                    section: .providers,
                    isHighlighted: true
                )

                quickAccessButton(
                    title: "Model Library",
                    icon: "cube",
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

    // MARK: - 5. Screen Sharing & Privacy Card

    private var screenSharingAndPrivacySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header Bar
            HStack(spacing: 8) {
                Image(systemName: "eye.slash.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Text("SCREEN SHARING & PRIVACY")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                Spacer()

                // Privacy Mode Status Badge
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.isPrivacyModeEnabled ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.warning)
                        .frame(width: 6, height: 6)
                        .shadow(
                            color: (model.isPrivacyModeEnabled ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.warning).opacity(0.8),
                            radius: 3
                        )

                    Text(model.isPrivacyModeEnabled ? "EXCLUSION ACTIVE (.none)" : "STANDARD SHARING (.readOnly)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(model.isPrivacyModeEnabled ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.warning)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(DoomCarbonEmeraldTheme.secondaryBackground)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            (model.isPrivacyModeEnabled ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.warning).opacity(0.35),
                            lineWidth: 1
                        )
                )
            }
            .padding(.leading, 2)

            // Body Container
            VStack(alignment: .leading, spacing: 12) {
                // Status Indicators Grid (4 items)
                HStack(spacing: 12) {
                    // 1. Screen Sharing Status
                    privacyStatusPill(
                        icon: "display.2",
                        title: "Screen Sharing",
                        statusText: "Status unavailable",
                        description: "macOS hides active sharing sessions",
                        indicatorColor: DoomCarbonEmeraldTheme.warning
                    )

                    // 2. Screen Recording Status
                    let isScreenCaptureAuthorized: Bool = {
                        #if canImport(CoreGraphics)
                        return CGPreflightScreenCaptureAccess()
                        #else
                        return false
                        #endif
                    }()

                    privacyStatusPill(
                        icon: "record.circle",
                        title: "Screen Recording",
                        statusText: isScreenCaptureAuthorized ? "Permission Authorized" : "Not Authorized",
                        description: isScreenCaptureAuthorized ? "Capture permission granted" : "Status unavailable / optional",
                        indicatorColor: isScreenCaptureAuthorized ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.warning
                    )

                    // 3. Floating Panel Visibility Status
                    privacyStatusPill(
                        icon: "macwindow",
                        title: "Panel Visibility",
                        statusText: model.isPanelVisible ? "Visible on Screen" : "Hidden / Closed",
                        description: model.isPanelVisible ? "Ready for queries & hotkeys" : "Preserved in memory",
                        indicatorColor: model.isPanelVisible ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText
                    )

                    // 4. Current Privacy Mode
                    privacyStatusPill(
                        icon: "lock.shield",
                        title: "Privacy Mode",
                        statusText: model.isPrivacyModeEnabled ? "Window Excluded" : "Sharing Allowed",
                        description: model.isPrivacyModeEnabled ? "Window excluded from capture" : "Standard capture allowed",
                        indicatorColor: model.isPrivacyModeEnabled ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.warning
                    )
                }

                Divider().background(DoomCarbonEmeraldTheme.border)

                // Controls & Actions Row
                HStack(spacing: 12) {
                    // Hide Overlay from Capture (Privacy Mode Toggle)
                    Toggle(isOn: Binding(
                        get: { model.isPrivacyModeEnabled },
                        set: { model.setPrivacyMode($0) }
                    )) {
                        HStack(spacing: 6) {
                            Image(systemName: model.isPrivacyModeEnabled ? "shield.fill" : "shield.slash")
                                .font(.system(size: 13))
                                .foregroundStyle(model.isPrivacyModeEnabled ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.secondaryText)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Hide Overlay from Capture")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                                Text("Excludes assistant window from screen recording and capture streams")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                            }
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(DoomCarbonEmeraldTheme.primaryEmerald)
                    .controlSize(.small)

                    Spacer()

                    // Action Button: Close Floating Panel
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            model.closeFloatingPanel()
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "xmark.circle")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Close Floating Panel")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(model.isPanelVisible ? DoomCarbonEmeraldTheme.primaryText : DoomCarbonEmeraldTheme.mutedText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(DoomCarbonEmeraldTheme.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.isPanelVisible)
                    .help("Close the floating panel without losing conversation or web session")

                    // Action Button: Reopen Floating Panel
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            model.reopenFloatingPanel()
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 10, weight: .bold))
                            Text("Reopen Floating Panel")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            LinearGradient(
                                colors: [
                                    DoomCarbonEmeraldTheme.primaryEmerald,
                                    DoomCarbonEmeraldTheme.brightEmerald
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.4), radius: 4)
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isPanelVisible)
                    .opacity(model.isPanelVisible ? 0.45 : 1.0)
                    .help("Reopen floating panel preserving size, position, and Gemini web session")

                    // Action Button: Privacy Settings
                    Button(action: {
                        model.setControlCenterSection(.settings)
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "gearshape")
                                .font(.system(size: 11))
                            Text("Privacy Settings")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(DoomCarbonEmeraldTheme.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Open detailed Privacy configuration, sharing method, and verification")
                }

                // API Capabilities and Limitations Explanatory Note
                HStack(spacing: 6) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 10))
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

                    Text("macOS API Notice: Privacy Mode excludes the overlay window from WindowServer and system screen capture streams using documented AppKit window sharing exclusion (.none). Does not conceal against display-level hardware capture.")
                        .font(.system(size: 9.5))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(DoomCarbonEmeraldTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
            )
        }
    }

    private func privacyStatusPill(
        icon: String,
        title: String,
        statusText: String,
        description: String,
        indicatorColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)

                Text(title)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                Spacer()

                Circle()
                    .fill(indicatorColor)
                    .frame(width: 6, height: 6)
                    .shadow(color: indicatorColor.opacity(0.8), radius: 2)
            }

            Text(statusText)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(indicatorColor)
                .lineLimit(1)

            Text(description)
                .font(.system(size: 9))
                .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(DoomCarbonEmeraldTheme.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
        )
    }

    // MARK: - 6. Recent Operational Activity

    private var recentOperationalActivitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header Bar
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                    Text("Recent Operational Activity")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                }

                Spacer()

                HStack(spacing: 5) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                    Text("Strict Privacy: Telemetry Only")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                }
            }

            // Body Card Container with Emerald Waves
            ZStack(alignment: .bottom) {
                // Emerald Wave Curves at bottom
                EmeraldWaveformView(height: 55, baselineRatio: 0.75, amplitudeScale: 0.8, waveCount: 3)
                    .allowsHitTesting(false)

                // Message or real telemetry
                VStack(spacing: 4) {
                    if model.recentRoutingEvents.isEmpty {
                        Text("No operational telemetry recorded yet.")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                        Text("Routing decisions, latency records, and failover actions will appear here in real-time.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                    } else {
                        HStack(spacing: 12) {
                            ForEach(model.recentRoutingEvents.prefix(4)) { event in
                                let providerName = event.winningProvider?.displayName ?? event.initialProvider.displayName
                                let latencyMs = Int(event.durationSeconds * 1000)

                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(event.isSuccess ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.error)
                                        .frame(width: 6, height: 6)

                                    Text(providerName)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                                    Text("\(latencyMs)ms")
                                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(DoomCarbonEmeraldTheme.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                                )
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 20)
            }
            .frame(height: 105)
            .frame(maxWidth: .infinity)
            .background(DoomCarbonEmeraldTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
            )
        }
    }
}

/// A quick access command button matching the reference interface:
/// Prominent highlighted button in solid emerald green, companion buttons in dark charcoal with fine border.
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
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(
                        isHighlighted
                            ? Color.white
                            : (isHovered ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.secondaryText)
                    )

                Text(title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(
                        isHighlighted
                            ? Color.white
                            : (isHovered ? DoomCarbonEmeraldTheme.primaryText : DoomCarbonEmeraldTheme.primaryText)
                    )
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        isHighlighted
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
                                    isHovered ? DoomCarbonEmeraldTheme.elevatedSurface : DoomCarbonEmeraldTheme.cardSurface,
                                    isHovered ? DoomCarbonEmeraldTheme.elevatedSurface : DoomCarbonEmeraldTheme.cardSurface
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(
                        isHighlighted
                            ? DoomCarbonEmeraldTheme.brightEmerald
                            : (isHovered ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.6) : DoomCarbonEmeraldTheme.border),
                        lineWidth: isHighlighted ? 1.5 : 1
                    )
            )
            .shadow(
                color: isHighlighted ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.35) : Color.clear,
                radius: 8
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .accessibilityLabel("Go to \(title)")
    }
}
