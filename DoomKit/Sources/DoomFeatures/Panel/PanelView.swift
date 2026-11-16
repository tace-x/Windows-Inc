import SwiftUI
import DoomCore

public enum PanelContentState: Equatable, Sendable {
    case empty
    case acquiring
    case requesting(appName: String, characterCount: Int, isTakingLonger: Bool)
    case succeeded(
        text: String,
        isTruncated: Bool,
        restoreSkipped: Bool,
        providerID: ProviderID? = nil,
        requestedModel: String? = nil,
        actualServingModel: String? = nil,
        durationSeconds: Double? = nil,
        tokenUsage: TokenUsage? = nil
    )
    case failed(presentation: MessagePresentation, cooldownSeconds: Int?)

    public init(from phase: AssistantController.Phase) {
        switch phase {
        case .idle:
            self = .empty
        case .acquiring:
            self = .acquiring
        case .requesting(let summary):
            self = .requesting(appName: summary.appName, characterCount: summary.characterCount, isTakingLonger: summary.isTakingLonger)
        case .succeeded(let content):
            self = .succeeded(
                text: content.text,
                isTruncated: content.isTruncated,
                restoreSkipped: content.restoreSkipped,
                providerID: content.providerID,
                requestedModel: content.requestedModel,
                actualServingModel: content.actualServingModel,
                durationSeconds: content.durationSeconds,
                tokenUsage: content.tokenUsage
            )
        case .failed(let failure):
            self = .failed(presentation: failure.presentation, cooldownSeconds: failure.cooldownSeconds)
        }
    }
}

@MainActor
public struct PanelView: View {
    public let state: PanelContentState
    public let activeMode: PanelMode
    public let currentTheme: AppTheme
    public let panelOpacity: Double
    public let geminiWebController: GeminiWebController?
    public let onModeChanged: ((PanelMode) -> Void)?
    public let onThemeChanged: ((AppTheme) -> Void)?
    public let onOpacityChanged: ((Double) -> Void)?
    public let onOpenInSafari: (() -> Void)?
    public let privacyStatusLine: String?
    public let statusNotice: PanelStatusNotice?
    public let onChooseFallback: (() -> Void)?
    public let onDismissNotice: () -> Void
    public let onNoticeAction: (() -> Void)?
    public let onClose: () -> Void
    public let onCancel: () -> Void
    public let onCopy: () -> Void
    public let onRetry: () -> Void
    public let onOpenSettings: () -> Void
    public let onReviewPrivacy: () -> Void

    @State private var isCopied: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        state: PanelContentState,
        activeMode: PanelMode = .doom,
        currentTheme: AppTheme = .dark,
        panelOpacity: Double = 1.0,
        geminiWebController: GeminiWebController? = nil,
        onModeChanged: ((PanelMode) -> Void)? = nil,
        onThemeChanged: ((AppTheme) -> Void)? = nil,
        onOpacityChanged: ((Double) -> Void)? = nil,
        onOpenInSafari: (() -> Void)? = nil,
        privacyStatusLine: String? = nil,
        statusNotice: PanelStatusNotice? = nil,
        onChooseFallback: (() -> Void)? = nil,
        onDismissNotice: @escaping () -> Void = {},
        onNoticeAction: (() -> Void)? = nil,
        onClose: @escaping () -> Void = {},
        onCancel: @escaping () -> Void = {},
        onCopy: @escaping () -> Void = {},
        onRetry: @escaping () -> Void = {},
        onOpenSettings: @escaping () -> Void = {},
        onReviewPrivacy: @escaping () -> Void = {}
    ) {
        self.state = state
        self.activeMode = activeMode
        self.currentTheme = currentTheme
        self.panelOpacity = panelOpacity
        self.geminiWebController = geminiWebController
        self.onModeChanged = onModeChanged
        self.onThemeChanged = onThemeChanged
        self.onOpacityChanged = onOpacityChanged
        self.onOpenInSafari = onOpenInSafari
        self.privacyStatusLine = privacyStatusLine
        self.statusNotice = statusNotice
        self.onChooseFallback = onChooseFallback
        self.onDismissNotice = onDismissNotice
        self.onNoticeAction = onNoticeAction
        self.onClose = onClose
        self.onCancel = onCancel
        self.onCopy = onCopy
        self.onRetry = onRetry
        self.onOpenSettings = onOpenSettings
        self.onReviewPrivacy = onReviewPrivacy
    }

    public var body: some View {
        ZStack {
            // Background surface gradient
            DoomTheme.panelBackground
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                // Header (32 pt height) with designated window drag handle
                headerView
                    .frame(height: 32)
                    .padding(.horizontal, DoomTheme.Spacing.m)

                // Hairline divider
                Rectangle()
                    .fill(DoomTheme.separator)
                    .frame(height: 1)

                if let statusNotice = statusNotice {
                    inlineStatusNoticeView(statusNotice)
                }

                #if canImport(WebKit) && canImport(AppKit)
                if activeMode == .gemini, let controller = geminiWebController {
                    GeminiWebView(
                        controller: controller,
                        currentTheme: currentTheme,
                        opacity: panelOpacity,
                        onOpacityChanged: onOpacityChanged,
                        onOpenInSafari: onOpenInSafari,
                        onCopyHandoff: { text in
                            let pb = NSPasteboard.general
                            pb.clearContents()
                            pb.setString(text, forType: .string)
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    doomContentBody
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                #else
                doomContentBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                #endif
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.separator, lineWidth: 1)
        )
        // Brushed metal inner top highlight
        .overlay(
            VStack {
                Rectangle()
                    .fill(Color.white.opacity(0.06))
                    .frame(height: 1)
                    .padding(.horizontal, 1)
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(currentTheme == .dark ? .dark : .light)
        .onKeyPress(.escape) {
            handleEscape()
            return .handled
        }
    }

    @ViewBuilder
    private var doomContentBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let privacyStatusLine = privacyStatusLine {
                HStack(spacing: DoomTheme.Spacing.xs) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(DoomTheme.warning)
                        .font(.caption)
                    Text(privacyStatusLine)
                        .font(.caption2)
                        .foregroundStyle(DoomTheme.textSecondary)
                        .lineLimit(2)
                    Spacer()
                    if let onChooseFallback = onChooseFallback {
                        Button("Hide Locally") {
                            onChooseFallback()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
                .padding(.horizontal, DoomTheme.Spacing.m)
                .padding(.vertical, 4)
                .background(DoomTheme.surface.opacity(0.8))

                Rectangle()
                    .fill(DoomTheme.separator)
                    .frame(height: 1)
            }

            // Content
            contentView
                .padding(DoomTheme.Spacing.m)

            // Footer (if actions exist)
            if hasFooter {
                Rectangle()
                    .fill(DoomTheme.separator)
                    .frame(height: 1)

                footerView
                    .padding(.horizontal, DoomTheme.Spacing.m)
                    .padding(.vertical, DoomTheme.Spacing.s)
            }
        }
    }

    private func inlineStatusNoticeView(_ notice: PanelStatusNotice) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: DoomTheme.Spacing.xs) {
                Image(systemName: notice.style.iconName)
                    .foregroundStyle(noticeStyleColor(notice.style))
                    .font(.caption)

                Text(notice.message)
                    .font(.caption)
                    .foregroundStyle(DoomTheme.textPrimary)
                    .lineLimit(2)

                Spacer()

                if let actionTitle = notice.actionTitle, let onNoticeAction = onNoticeAction {
                    Button(actionTitle) {
                        onNoticeAction()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }

                Button(action: onDismissNotice) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(DoomTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .help("Dismiss")
            }
            .padding(.horizontal, DoomTheme.Spacing.m)
            .padding(.vertical, 6)
            .background(DoomTheme.surface.opacity(0.95))

            Rectangle()
                .fill(DoomTheme.separator)
                .frame(height: 1)
        }
    }

    private func noticeStyleColor(_ style: PanelStatusNotice.Style) -> Color {
        switch style {
        case .error:
            return DoomTheme.error
        case .warning:
            return DoomTheme.warning
        case .info:
            return DoomTheme.accentText
        }
    }

    private var headerView: some View {
        ZStack {
            WindowDragHandle()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: DoomTheme.Spacing.s) {
                Text("DOOM")
                    .font(.system(size: 12, weight: .heavy, design: .default))
                    .tracking(3.0)
                    .foregroundStyle(DoomTheme.metal)
                    .allowsHitTesting(false)

                // Segmented mode switcher: DOOM | GEMINI
                HStack(spacing: 2) {
                    ForEach(PanelMode.allCases) { mode in
                        Button(action: { onModeChanged?(mode) }) {
                            Text(mode.displayName)
                                .font(.system(size: 10, weight: activeMode == mode ? .bold : .medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(activeMode == mode ? DoomTheme.accent.opacity(0.25) : Color.clear)
                                .foregroundStyle(activeMode == mode ? DoomTheme.accentText : DoomTheme.textSecondary)
                                .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Switch to \(mode.displayName) mode")
                    }
                }
                .padding(2)
                .background(DoomTheme.control.opacity(0.8))
                .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))

                Spacer()

                // Dynamic Theme Switcher
                Button(action: {
                    let nextTheme: AppTheme = (currentTheme == .dark ? .light : .dark)
                    onThemeChanged?(nextTheme)
                }) {
                    Image(systemName: currentTheme == .dark ? "sun.max" : "moon.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DoomTheme.textSecondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Switch to \(currentTheme == .dark ? "Light" : "Dark") mode")

                Button(action: handleCloseButton) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DoomTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isBusy ? "Cancel" : "Close")
            }
        }
    }

    private var isBusy: Bool {
        if activeMode == .gemini {
            return false
        }
        switch state {
        case .acquiring, .requesting:
            return true
        default:
            return false
        }
    }

    private var hasFooter: Bool {
        switch state {
        case .empty:
            return false
        case .acquiring, .requesting, .succeeded, .failed:
            return true
        }
    }

    @ViewBuilder
    private var contentView: some View {
        switch state {
        case .empty:
            emptyContentView

        case .acquiring:
            acquiringContentView

        case .requesting(let appName, let characterCount, let isTakingLonger):
            requestingContentView(appName: appName, characterCount: characterCount, isTakingLonger: isTakingLonger)

        case .succeeded(let text, _, _, _, _, _, _, _):
            ScrollView {
                ResponsePresentationView(
                    text: text,
                    onCopyCode: { code in
                        handleCopyCode(code)
                    }
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 80, maxHeight: .infinity)

        case .failed(let presentation, let cooldownSeconds):
            failedContentView(presentation: presentation, cooldownSeconds: cooldownSeconds)
        }
    }

    private var emptyContentView: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text("Select text in any app, then press")
                .font(.system(.body))
                .foregroundStyle(DoomTheme.textPrimary)

            HStack(spacing: DoomTheme.Spacing.xs) {
                keycapView("fn")
                keycapView("⌃")
                keycapView("⌥")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DoomTheme.Spacing.s)
    }

    private func keycapView(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 13, weight: .semibold, design: .monospaced))
            .foregroundStyle(DoomTheme.textPrimary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(DoomTheme.control)
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                    .stroke(DoomTheme.steel.opacity(0.5), lineWidth: 1)
            )
    }

    private var acquiringContentView: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text(MessageCatalog.Notices.readingSelection)
                .font(.headline)
                .foregroundStyle(DoomTheme.textPrimary)

            progressBar
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DoomTheme.Spacing.s)
    }

    private func requestingContentView(appName: String, characterCount: Int, isTakingLonger: Bool) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            Text(MessageCatalog.Notices.askingGemini)
                .font(.headline)
                .foregroundStyle(DoomTheme.textPrimary)

            Text(MessageCatalog.Notices.fromAppAndCount(app: appName, count: characterCount))
                .font(.subheadline)
                .foregroundStyle(DoomTheme.textSecondary)

            progressBar

            if isTakingLonger {
                Text(MessageCatalog.Notices.takingLonger)
                    .font(.footnote)
                    .foregroundStyle(DoomTheme.textSecondary)
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DoomTheme.Spacing.s)
    }

    private var progressBar: some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(DoomTheme.control)
                .frame(height: 2)

            if reduceMotion {
                Rectangle()
                    .fill(DoomTheme.accent)
                    .frame(width: 80, height: 2)
            } else {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(DoomTheme.accent)
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
        }
        .frame(height: 2)
    }

    private func failedContentView(presentation: MessagePresentation, cooldownSeconds: Int?) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            HStack(spacing: DoomTheme.Spacing.xs) {
                Image(systemName: presentation.isWarning ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(presentation.isWarning ? DoomTheme.warning : DoomTheme.error)
                    .font(.headline)

                Text(presentation.title)
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)
            }

            Text(presentation.message)
                .font(.body)
                .foregroundStyle(DoomTheme.textSecondary)
                .lineSpacing(2)

            if let cooldown = cooldownSeconds, cooldown > 0 {
                Text("Retry in \(cooldown) s")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(DoomTheme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var footerView: some View {
        switch state {
        case .empty:
            EmptyView()

        case .acquiring, .requesting:
            HStack {
                Spacer()
                Button(action: onCancel) {
                    Text("Cancel")
                        .font(.system(.subheadline, weight: .medium))
                        .foregroundStyle(DoomTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(DoomTheme.control)
                        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel")
            }

        case .succeeded(_, let isTruncated, let restoreSkipped, let providerID, let requestedModel, let actualServingModel, let durationSeconds, let tokenUsage):
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    if isTruncated {
                        Text(MessageCatalog.Notices.incompleteResponse)
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
                    } else if restoreSkipped {
                        Text(MessageCatalog.Notices.restoreSkipped)
                            .font(.footnote)
                            .foregroundStyle(DoomTheme.textTertiary)
                    }

                    if let providerID = providerID {
                        let header = providerBadgeText(
                            providerID: providerID,
                            requestedModel: requestedModel,
                            actualServingModel: actualServingModel
                        )
                        Text(header)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DoomTheme.textSecondary)

                        if let meta = attributionMetadataText(tokenUsage: tokenUsage, durationSeconds: durationSeconds) {
                            Text(meta)
                                .font(.system(size: 10, weight: .regular))
                                .foregroundStyle(DoomTheme.textTertiary)
                        }
                    }
                }

                Spacer()

                HStack(spacing: DoomTheme.Spacing.xs) {
                    Button(action: handleCopyAction) {
                        Text(isCopied ? MessageCatalog.Notices.copied : "Copy")
                            .font(.system(.subheadline, weight: .medium))
                            .foregroundStyle(DoomTheme.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(DoomTheme.control)
                            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Copy response")

                    Button(action: onClose) {
                        Text("Close")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(DoomTheme.primaryButtonText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .background(DoomTheme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
            }

        case .failed(let presentation, let cooldownSeconds):
            HStack {
                Spacer()
                HStack(spacing: DoomTheme.Spacing.xs) {
                    ForEach(presentation.actions, id: \.self) { action in
                        actionButton(for: action, cooldownSeconds: cooldownSeconds)
                    }
                }
            }
        }
    }

    private func attributionMetadataText(tokenUsage: TokenUsage?, durationSeconds: Double?) -> String? {
        var metaParts: [String] = []
        if let usage = tokenUsage, usage.totalTokens > 0 {
            metaParts.append("\(usage.totalTokens) tokens")
        }
        if let duration = durationSeconds {
            metaParts.append(String(format: "%.1f seconds", duration))
        }
        return metaParts.isEmpty ? nil : metaParts.joined(separator: " · ")
    }

    @ViewBuilder
    private func actionButton(for action: PanelAction, cooldownSeconds: Int?) -> some View {
        switch action {
        case .close:
            Button(action: onClose) {
                Text(action.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DoomTheme.primaryButtonText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            }
            .buttonStyle(.plain)

        case .retry:
            let isCoolingDown = (cooldownSeconds ?? 0) > 0
            Button(action: onRetry) {
                Text(isCoolingDown ? "Retry in \(cooldownSeconds ?? 0) s" : "Retry")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(isCoolingDown ? DoomTheme.textTertiary : DoomTheme.primaryButtonText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(isCoolingDown ? DoomTheme.control : DoomTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            }
            .buttonStyle(.plain)
            .disabled(isCoolingDown)

        case .openSettings:
            Button(action: onOpenSettings) {
                Text(action.title)
                    .font(.system(.subheadline, weight: .medium))
                    .foregroundStyle(DoomTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomTheme.control)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            }
            .buttonStyle(.plain)

        case .reviewPrivacy:
            Button(action: onReviewPrivacy) {
                Text(action.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DoomTheme.primaryButtonText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            }
            .buttonStyle(.plain)

        case .grantAccess:
            Button(action: onOpenSettings) {
                Text(action.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DoomTheme.primaryButtonText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            }
            .buttonStyle(.plain)
        }
    }

    private func handleCloseButton() {
        if isBusy {
            onCancel()
        } else {
            onClose()
        }
    }

    private func handleEscape() {
        if isBusy {
            onCancel()
        } else {
            onClose()
        }
    }

    private func handleCopyAction() {
        #if canImport(AppKit)
        if case .succeeded(let text, _, _, _, _, _, _, _) = state {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(text, forType: .string)
        }
        #endif
        onCopy()
        isCopied = true
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            isCopied = false
        }
    }

    private func handleCopyCode(_ code: String) {
        #if canImport(AppKit)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(code, forType: .string)
        #endif
    }

    private func providerBadgeText(
        providerID: ProviderID,
        requestedModel: String?,
        actualServingModel: String?
    ) -> String {
        let name = providerID.rawValue.uppercased()
        guard let serving = actualServingModel, !serving.isEmpty else {
            return name
        }
        if providerID == .freeLLMAPI, let requested = requestedModel, requested == "auto" && serving != "auto" {
            return "\(name) · auto (routed via \(serving))"
        }
        return "\(name) · \(serving)"
    }
}
