import SwiftUI
import DoomCore

/// Dedicated HackerTyper-style key-replacement workspace inside the DOOM floating panel.
@MainActor
public struct AutoModeView: View {
    @Bindable public var viewModel: AutoModeViewModel
    public let currentTheme: AppTheme

    @State private var isEditorFocused: Bool = false
    @State private var pulseActive: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        viewModel: AutoModeViewModel,
        currentTheme: AppTheme
    ) {
        self.viewModel = viewModel
        self.currentTheme = currentTheme
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 1. Live Status & Progress Strip
            statusHeaderBar
                .padding(.horizontal, DoomTheme.Spacing.m)
                .padding(.vertical, 8)
                .background(DoomCarbonEmeraldTheme.secondaryBg(for: currentTheme))

            // Hairline Progress Indicator
            progressTrack

            // 2. Conditional Permission / Validation / Safety Banners
            bannerStack

            // 3. Developer Notepad / Prepared Text Editor
            editorContainer
                .padding(.horizontal, DoomTheme.Spacing.m)
                .padding(.top, DoomTheme.Spacing.s)
                .padding(.bottom, DoomTheme.Spacing.xs)

            editorControlsBar
                .padding(.horizontal, DoomTheme.Spacing.m)
                .padding(.bottom, DoomTheme.Spacing.xs)

            // 4. Footer Controls & Integrity Footer
            Rectangle()
                .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                .frame(height: 1)

            footerControls
                .padding(.horizontal, DoomTheme.Spacing.m)
                .padding(.vertical, DoomTheme.Spacing.s)
                .background(DoomCarbonEmeraldTheme.bg(for: currentTheme))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            viewModel.reconnectPanelView()
            updatePulseAnimation()
        }
        .onChange(of: viewModel.isActive) { _, _ in
            updatePulseAnimation()
        }
    }

    // MARK: - 1. Status Header & Progress

    private var statusHeaderBar: some View {
        HStack(spacing: DoomTheme.Spacing.xs) {
            // Explicit RUNNING / PAUSED / COMPLETED / READY / CANCELLED / ERROR Indicator Pill
            HStack(spacing: 6) {
                Circle()
                    .fill(statusIndicatorColor)
                    .frame(width: 7, height: 7)
                    .scaleEffect(viewModel.isActive && !reduceMotion && pulseActive ? 1.25 : 1.0)
                    .opacity(viewModel.isActive && !reduceMotion && pulseActive ? 0.65 : 1.0)
                    .shadow(
                        color: viewModel.isActive ? statusIndicatorColor.opacity(0.6) : .clear,
                        radius: 4
                    )

                Text(viewModel.executionState.displayTitle)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(statusTextColor)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(statusBadgeBackground)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(statusIndicatorColor.opacity(viewModel.isActive ? 0.55 : 0.28), lineWidth: 1)
            )
            .accessibilityLabel("Auto mode status: \(viewModel.executionState.displayTitle)")
            .help("Event tap: installed=\(viewModel.isEventTapInstalled ? "yes" : "no"), enabled=\(viewModel.isEventTapEnabled ? "yes" : "no"), runLoop=\(viewModel.isRunLoopSourceAttached ? "attached" : "detached")")

            if viewModel.hasStartMarker && viewModel.markerCount == 1 {
                HStack(spacing: 4) {
                    Text("|")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    Text("SKIP \(viewModel.skippedPrefixCount)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(DoomCarbonEmeraldTheme.card(for: currentTheme))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                )
            }

            Spacer()

            // Output Progress Counter
            HStack(spacing: 6) {
                Text("\(viewModel.progress.currentOutputIndex) / \(viewModel.progress.totalOutputCount)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))

                Text("CHARS")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
            }
            .accessibilityLabel("\(viewModel.progress.currentOutputIndex) of \(viewModel.progress.totalOutputCount) characters typed")
        }
    }

    private var progressTrack: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))

                Rectangle()
                    .fill(viewModel.isCompleted ? DoomCarbonEmeraldTheme.brightEmerald : DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .frame(width: geo.size.width * viewModel.progress.progressFraction)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: viewModel.progress.progressFraction)
            }
        }
        .frame(height: 2)
    }

    // MARK: - 2. Banners

    @ViewBuilder
    private var bannerStack: some View {
        VStack(spacing: 0) {
            if !viewModel.isPermissionGranted {
                bannerRow(
                    icon: "lock.trianglebadge.exclamationmark.fill",
                    color: DoomCarbonEmeraldTheme.warning,
                    message: "Accessibility permission NOT GRANTED. Needed to replace keys safely without using clipboard.",
                    actionTitle: "Privacy Settings…",
                    secondaryTitle: "Refresh",
                    onAction: { viewModel.requestAndOpenAccessibilitySettings() },
                    onSecondary: { viewModel.refreshPermissions() }
                )
            } else if let issue = viewModel.validationIssue, issue != .emptyText {
                bannerRow(
                    icon: "exclamationmark.triangle.fill",
                    color: DoomCarbonEmeraldTheme.error,
                    message: issue.userMessage
                )
            } else if let safety = viewModel.safetyPauseReason {
                let needsSettings = (safety == .permissionMissing || safety == .permissionRevoked || safety == .eventTapUnavailable)
                bannerRow(
                    icon: "shield.lefthalf.filled",
                    color: DoomCarbonEmeraldTheme.warning,
                    message: safety.userMessage,
                    actionTitle: needsSettings ? "Settings…" : nil,
                    onAction: needsSettings ? { viewModel.openAccessibilitySettings() } : nil
                )
            } else if viewModel.wasPausedByTextEdit {
                bannerRow(
                    icon: "pencil.and.outline",
                    color: DoomCarbonEmeraldTheme.warning,
                    message: "Text edited while AUTO was active — key replacement paused. Review text and click START to resume."
                )
            } else if viewModel.isCompleted {
                bannerRow(
                    icon: "checkmark.seal.fill",
                    color: DoomCarbonEmeraldTheme.emerald(for: currentTheme),
                    message: "Completed: all \(viewModel.progress.totalOutputCount) characters output. Click RESTART to rewind."
                )
            }

            if let incompatibleApp = viewModel.compatibilityAppName {
                bannerRow(
                    icon: "exclamationmark.circle",
                    color: DoomCarbonEmeraldTheme.warning,
                    message: AutoSafetyPauseReason.targetAppIncompatible(incompatibleApp).userMessage
                )
            }
        }
    }

    private func bannerRow(
        icon: String,
        color: Color,
        message: String,
        actionTitle: String? = nil,
        secondaryTitle: String? = nil,
        onAction: (() -> Void)? = nil,
        onSecondary: (() -> Void)? = nil
    ) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: DoomTheme.Spacing.xs) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)

                Text(message)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                if let secondaryTitle, let onSecondary {
                    Button(secondaryTitle, action: onSecondary)
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                        )
                }

                if let actionTitle, let onAction {
                    Button(actionTitle, action: onAction)
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
            .padding(.horizontal, DoomTheme.Spacing.m)
            .padding(.vertical, 7)
            .background(DoomCarbonEmeraldTheme.card(for: currentTheme))

            Rectangle()
                .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                .frame(height: 1)
        }
    }

    // MARK: - 3. Developer Notepad

    private var editorContainer: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 8)
                .fill(DoomCarbonEmeraldTheme.card(for: currentTheme))

            #if canImport(AppKit)
            AutoTextEditor(
                text: $viewModel.rawText,
                currentTheme: currentTheme,
                markerCharacter: AutoTypingConfiguration.defaultMarker,
                markerCount: viewModel.markerCount,
                isActive: viewModel.isActive,
                onFocusChanged: { focused in
                    isEditorFocused = focused
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
            #else
            TextEditor(text: $viewModel.rawText)
                .font(.system(size: 13, design: .monospaced))
                .padding(8)
            #endif

            if viewModel.rawText.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Paste or type prepared text here…")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))

                    Text("Optional: place a single | character where key replacement should begin (everything before | is skipped).")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme).opacity(0.8))
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .allowsHitTesting(false)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    editorBorderColor,
                    lineWidth: (isEditorFocused || viewModel.isActive) ? 1.25 : 1.0
                )
        )
        .frame(maxWidth: .infinity, minHeight: 110, maxHeight: .infinity)
    }

    private var editorControlsBar: some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            HStack(spacing: 4) {
                Text("|")
                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                    .foregroundStyle(
                        viewModel.markerCount > 1
                            ? DoomCarbonEmeraldTheme.error
                            : DoomCarbonEmeraldTheme.emerald(for: currentTheme)
                    )

                Text(startMarkerControlLabel)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button(action: {
                viewModel.clearIndentation()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "decrease.indent")
                        .font(.system(size: 10, weight: .semibold))
                    Text("CLEAR INDENTATION")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.4)
                }
                .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canClearIndentation)
            .opacity(viewModel.canClearIndentation ? 1.0 : 0.45)
            .help(
                viewModel.isActive
                    ? "Stop AUTO mode before removing leading indentation."
                    : "Remove leading spaces and tabs from every line while keeping the | start marker intact."
            )
            .accessibilityLabel("Clear indentation")
        }
    }

    private var startMarkerControlLabel: String {
        if viewModel.markerCount > 1 {
            return "Multiple | markers detected"
        }
        if viewModel.hasStartMarker {
            return "Start marker active"
        }
        return "Optional | start marker"
    }

    // MARK: - 4. Footer Controls

    private var footerControls: some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            // Primary START / STOP Button
            Button(action: {
                viewModel.toggleStartStop()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: viewModel.isActive ? "stop.fill" : "play.fill")
                        .font(.system(size: 10.5, weight: .bold))
                    Text(viewModel.isActive ? "STOP" : "START")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                }
                .foregroundStyle(startStopForegroundColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 6.5)
                .background(startStopBackgroundColor)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(startStopBorderColor, lineWidth: 1)
                )
                .shadow(
                    color: (viewModel.isActive ? DoomCarbonEmeraldTheme.error : DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                        .opacity((!viewModel.isActive && !viewModel.canStart) ? 0.0 : 0.25),
                    radius: 4,
                    y: 1
                )
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.isActive && !viewModel.canStart)
            .opacity((!viewModel.isActive && !viewModel.canStart) ? 0.45 : 1.0)
            .accessibilityLabel(viewModel.isActive ? "Stop AUTO mode" : "Start AUTO mode")

            // Secondary RESTART Button
            Button(action: {
                viewModel.restart()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("RESTART")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .tracking(0.4)
                }
                .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .disabled(viewModel.rawText.isEmpty && viewModel.progress.isAtStart)
            .opacity((viewModel.rawText.isEmpty && viewModel.progress.isAtStart) ? 0.5 : 1.0)
            .help("Return cursor position to the start marker (or first character)")
            .accessibilityLabel("Restart sequence to start marker")

            Spacer()

            // Honest Key-Replacement Disclosure
            HStack(spacing: 5) {
                Image(systemName: viewModel.isActive ? "keyboard.badge.ellipsis" : "keyboard")
                    .font(.system(size: 11))
                    .foregroundStyle(
                        viewModel.isActive
                            ? DoomCarbonEmeraldTheme.emerald(for: currentTheme)
                            : DoomCarbonEmeraldTheme.textMuted(for: currentTheme)
                    )

                Text(footerStatusHint)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .lineLimit(1)
            }
            .help("Replaces each physical typing key press with one character via macOS Accessibility events. Password fields, system auth dialogs, and some VMs or games reject synthetic input.")
        }
    }

    // MARK: - Styling Helpers

    private var footerStatusHint: String {
        switch viewModel.executionState {
        case .running:
            return "RUNNING · ⌃X pause"
        case .paused:
            return "PAUSED · ⌃X resume"
        case .completed:
            return "COMPLETED · ⌃X restart"
        case .cancelled:
            return "CANCELLED"
        case .error:
            return "Direct keys · Check status"
        case .ready:
            return "Direct keys · ⌃X toggle"
        }
    }

    private var statusIndicatorColor: Color {
        switch viewModel.executionState {
        case .running:
            return DoomCarbonEmeraldTheme.emerald(for: currentTheme)
        case .completed:
            return DoomCarbonEmeraldTheme.brightEmerald
        case .paused:
            return DoomCarbonEmeraldTheme.warning
        case .error:
            return DoomCarbonEmeraldTheme.error
        case .cancelled:
            return DoomCarbonEmeraldTheme.textMuted(for: currentTheme)
        case .ready:
            return viewModel.isPermissionGranted
                ? DoomCarbonEmeraldTheme.textMuted(for: currentTheme)
                : DoomCarbonEmeraldTheme.warning
        }
    }

    private var statusTextColor: Color {
        switch viewModel.executionState {
        case .running, .completed:
            return DoomCarbonEmeraldTheme.emerald(for: currentTheme)
        case .paused:
            return DoomCarbonEmeraldTheme.warning
        case .error:
            return DoomCarbonEmeraldTheme.error
        case .cancelled, .ready:
            return DoomCarbonEmeraldTheme.textSec(for: currentTheme)
        }
    }

    private var statusBadgeBackground: Color {
        if viewModel.isActive {
            return DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(currentTheme == .dark ? 0.14 : 0.10)
        }
        if viewModel.executionState == .paused {
            return DoomCarbonEmeraldTheme.warning.opacity(currentTheme == .dark ? 0.12 : 0.08)
        }
        return DoomCarbonEmeraldTheme.card(for: currentTheme)
    }

    private var editorBorderColor: Color {
        if let issue = viewModel.validationIssue, issue != .emptyText {
            return DoomCarbonEmeraldTheme.error.opacity(0.75)
        }
        if viewModel.isActive {
            return DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.65)
        }
        if isEditorFocused {
            return DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.45)
        }
        return DoomCarbonEmeraldTheme.stroke(for: currentTheme)
    }

    private var startStopForegroundColor: Color {
        if viewModel.isActive {
            return .white
        }
        return DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme)
    }

    private var startStopBackgroundColor: Color {
        if viewModel.isActive {
            return DoomCarbonEmeraldTheme.error
        }
        return DoomCarbonEmeraldTheme.emerald(for: currentTheme)
    }

    private var startStopBorderColor: Color {
        if viewModel.isActive {
            return DoomCarbonEmeraldTheme.error.opacity(0.9)
        }
        return DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.9)
    }

    private func updatePulseAnimation() {
        if viewModel.isActive && !reduceMotion {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulseActive = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.15)) {
                pulseActive = false
            }
        }
    }
}
