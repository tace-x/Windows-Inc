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
    public let webAIManager: WebAIManager?
    public let geminiWebController: GeminiWebController?
    public let autoModeViewModel: AutoModeViewModel?
    public let onModeChanged: ((PanelMode) -> Void)?
    public let onThemeChanged: ((AppTheme) -> Void)?
    public let onOpacityChanged: ((Double) -> Void)?
    public let onOpenInSafari: (() -> Void)?
    public let onOpenExternalURL: ((URL) -> Void)?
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
        webAIManager: WebAIManager? = nil,
        geminiWebController: GeminiWebController? = nil,
        autoModeViewModel: AutoModeViewModel? = nil,
        onModeChanged: ((PanelMode) -> Void)? = nil,
        onThemeChanged: ((AppTheme) -> Void)? = nil,
        onOpacityChanged: ((Double) -> Void)? = nil,
        onOpenInSafari: (() -> Void)? = nil,
        onOpenExternalURL: ((URL) -> Void)? = nil,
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
        self.webAIManager = webAIManager
        self.geminiWebController = geminiWebController
        self.autoModeViewModel = autoModeViewModel
        self.onModeChanged = onModeChanged
        self.onThemeChanged = onThemeChanged
        self.onOpacityChanged = onOpacityChanged
        self.onOpenInSafari = onOpenInSafari
        self.onOpenExternalURL = onOpenExternalURL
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
            // Background surface
            DoomCarbonEmeraldTheme.bg(for: currentTheme)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                // Header (34 pt height) with designated window drag handle
                headerView
                    .frame(height: 34)
                    .padding(.horizontal, 12)

                // Hairline divider
                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                    .frame(height: 1)

                if let statusNotice = statusNotice {
                    inlineStatusNoticeView(statusNotice)
                }

                if activeMode == .auto, let autoModeViewModel = autoModeViewModel {
                    AutoModeView(
                        viewModel: autoModeViewModel,
                        currentTheme: currentTheme
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    #if canImport(WebKit) && canImport(AppKit)
                    if let activeWebProvider = resolvedActiveWebProvider {
                        WebAIContainerView(
                            provider: activeWebProvider,
                            currentTheme: currentTheme,
                            opacity: panelOpacity,
                            onOpacityChanged: onOpacityChanged,
                            onOpenInBrowser: { url in
                                if let onOpenExternalURL = onOpenExternalURL {
                                    onOpenExternalURL(url)
                                } else {
                                    onOpenInSafari?()
                                }
                            },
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
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
        )
        // Brushed metal inner top highlight
        .overlay(
            VStack {
                Rectangle()
                    .fill(Color.white.opacity(0.05))
                    .frame(height: 1)
                    .padding(.horizontal, 1)
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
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
                        .foregroundStyle(DoomCarbonEmeraldTheme.warning)
                        .font(.caption)
                    Text(privacyStatusLine)
                        .font(.caption2)
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                        .lineLimit(2)
                    Spacer()
                    if let onChooseFallback = onChooseFallback {
                        Button("Hide Locally") {
                            onChooseFallback()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                        )
                    }
                }
                .padding(.horizontal, DoomTheme.Spacing.m)
                .padding(.vertical, 4)
                .background(DoomCarbonEmeraldTheme.card(for: currentTheme))

                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                    .frame(height: 1)
            }

            // Content
            contentView
                .padding(DoomTheme.Spacing.m)

            // Footer (if actions exist)
            if hasFooter {
                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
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
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .lineLimit(2)

                Spacer()

                if let actionTitle = notice.actionTitle, let onNoticeAction = onNoticeAction {
                    Button(actionTitle) {
                        onNoticeAction()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                    )
                }

                Button(action: onDismissNotice) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                }
                .buttonStyle(.plain)
                .help("Dismiss")
            }
            .padding(.horizontal, DoomTheme.Spacing.m)
            .padding(.vertical, 6)
            .background(DoomCarbonEmeraldTheme.card(for: currentTheme))

            Rectangle()
                .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                .frame(height: 1)
        }
    }

    private func noticeStyleColor(_ style: PanelStatusNotice.Style) -> Color {
        switch style {
        case .error:
            return DoomCarbonEmeraldTheme.error
        case .warning:
            return DoomCarbonEmeraldTheme.warning
        case .info:
            return DoomCarbonEmeraldTheme.emerald(for: currentTheme)
        }
    }

    private var headerView: some View {
        ZStack {
            WindowDragHandle()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    // 1. Standard width: full DOOM brand badge + roomy mode pills
                    HStack(spacing: 8) {
                        doomBrandBadge(showWordmark: true)
                        modePillContainer(content: modeSelectorStrip(horizontalPadding: 7, fontSize: 10))
                    }

                    // 2. Compact panel width (e.g., ~395-500pt): keep emerald status dot + all 6 modes visible without scrolling
                    HStack(spacing: 6) {
                        doomBrandBadge(showWordmark: false)
                        modePillContainer(content: modeSelectorStrip(horizontalPadding: 5.5, fontSize: 9.5))
                    }

                    // 3. Narrow minimum width (< ~395pt): clipped horizontal scroll strip
                    HStack(spacing: 6) {
                        doomBrandBadge(showWordmark: false)
                        modePillContainer(
                            content: ScrollView(.horizontal, showsIndicators: false) {
                                modeSelectorStrip(horizontalPadding: 6, fontSize: 9.5)
                            }
                        )
                    }
                }

                Spacer(minLength: 2)

                // Dynamic Theme Switcher
                Button(action: {
                    let nextTheme: AppTheme = (currentTheme == .dark ? .light : .dark)
                    onThemeChanged?(nextTheme)
                }) {
                    Image(systemName: currentTheme == .dark ? "sun.max" : "moon.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                        .frame(width: 24, height: 24)
                        .background(DoomCarbonEmeraldTheme.card(for: currentTheme))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 0.8)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Switch to \(currentTheme == .dark ? "Light" : "Dark") mode")

                Button(action: handleCloseButton) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                        .frame(width: 24, height: 24)
                        .background(DoomCarbonEmeraldTheme.card(for: currentTheme))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 0.8)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isBusy ? "Cancel" : "Close")
            }
        }
    }

    private func doomBrandBadge(showWordmark: Bool) -> some View {
        HStack(spacing: 6) {
            DoomLogoView(size: 15, showGlow: false, cornerRadius: 3.5)

            if showWordmark {
                Text(BrandIdentity.appName.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .fixedSize()
            }
        }
        .allowsHitTesting(false)
    }

    private func modePillContainer<Content: View>(content: Content) -> some View {
        content
            .padding(2)
            .background(DoomCarbonEmeraldTheme.secondaryBg(for: currentTheme))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
            )
    }

    private func modeSelectorStrip(horizontalPadding: CGFloat, fontSize: CGFloat) -> some View {
        HStack(spacing: 2) {
            ForEach(PanelMode.allCases) { mode in
                Button(action: { onModeChanged?(mode) }) {
                    Text(mode.displayName)
                        .font(.system(size: fontSize, weight: activeMode == mode ? .bold : .medium))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, horizontalPadding)
                        .padding(.vertical, 3.5)
                        .background(activeMode == mode ? DoomCarbonEmeraldTheme.elevated(for: currentTheme) : Color.clear)
                        .foregroundStyle(
                            activeMode == mode
                                ? DoomCarbonEmeraldTheme.text(for: currentTheme)
                                : DoomCarbonEmeraldTheme.textSec(for: currentTheme)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(
                                    activeMode == mode
                                        ? DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.65)
                                        : Color.clear,
                                    lineWidth: 0.8
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Switch to \(mode.displayName) mode")
            }
        }
    }

    #if canImport(WebKit) && canImport(AppKit)
    private var resolvedActiveWebProvider: BaseWebAIProvider? {
        if let manager = webAIManager, let provider = manager.provider(for: activeMode) {
            return provider
        }
        if activeMode == .gemini, let controller = geminiWebController {
            return controller.provider
        }
        return nil
    }
    #endif

    private var isBusy: Bool {
        if activeMode != .doom {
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
                    currentTheme: currentTheme,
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
        VStack(alignment: .leading, spacing: 10) {
            Text("Select text in any app, then press")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))

            HStack(spacing: 6) {
                keycapView("fn")
                keycapView("⌃")
                keycapView("⌥")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }

    private func keycapView(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 13, weight: .semibold, design: .monospaced))
            .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
            )
    }

    private var acquiringContentView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(MessageCatalog.Notices.readingSelection)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))

            progressBar
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }

    private func requestingContentView(appName: String, characterCount: Int, isTakingLonger: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(MessageCatalog.Notices.askingGemini)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))

            Text(MessageCatalog.Notices.fromAppAndCount(app: appName, count: characterCount))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))

            progressBar

            if isTakingLonger {
                Text(MessageCatalog.Notices.takingLonger)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }

    private var progressBar: some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(DoomCarbonEmeraldTheme.card(for: currentTheme))
                .frame(height: 2)

            if reduceMotion {
                Rectangle()
                    .fill(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .frame(width: 80, height: 2)
            } else {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
        }
        .frame(height: 2)
    }

    private func failedContentView(presentation: MessagePresentation, cooldownSeconds: Int?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: presentation.isWarning ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(presentation.isWarning ? DoomCarbonEmeraldTheme.warning : DoomCarbonEmeraldTheme.error)
                    .font(.system(size: 14, weight: .semibold))

                Text(presentation.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
            }

            Text(presentation.message)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                .lineSpacing(2)

            if let cooldown = cooldownSeconds, cooldown > 0 {
                Text("Retry in \(cooldown) s")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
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
                        .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                        )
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
                            .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
                    } else if restoreSkipped {
                        Text(MessageCatalog.Notices.restoreSkipped)
                            .font(.footnote)
                            .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
                    }

                    if let providerID = providerID {
                        let header = providerBadgeText(
                            providerID: providerID,
                            requestedModel: requestedModel,
                            actualServingModel: actualServingModel
                        )
                        Text(header)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))

                        if let meta = attributionMetadataText(tokenUsage: tokenUsage, durationSeconds: durationSeconds) {
                            Text(meta)
                                .font(.system(size: 10, weight: .regular))
                                .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
                        }
                    }
                }

                Spacer()

                HStack(spacing: 8) {
                    Button(action: handleCopyAction) {
                        HStack(spacing: 4) {
                            if isCopied {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            Text(isCopied ? MessageCatalog.Notices.copied : "Copy")
                                .font(.system(.subheadline, weight: .medium))
                        }
                        .foregroundStyle(isCopied ? DoomCarbonEmeraldTheme.emerald(for: currentTheme) : DoomCarbonEmeraldTheme.text(for: currentTheme))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Copy response")

                    Button(action: onClose) {
                        Text("Close")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .shadow(color: DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.3), radius: 4, y: 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
            }

        case .failed(let presentation, let cooldownSeconds):
            HStack {
                Spacer()
                HStack(spacing: 8) {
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
                    .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .shadow(color: DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.3), radius: 4, y: 1)
            }
            .buttonStyle(.plain)

        case .retry:
            let isCoolingDown = (cooldownSeconds ?? 0) > 0
            Button(action: onRetry) {
                Text(isCoolingDown ? "Retry in \(cooldownSeconds ?? 0) s" : "Retry")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(isCoolingDown ? DoomCarbonEmeraldTheme.textMuted(for: currentTheme) : DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(isCoolingDown ? DoomCarbonEmeraldTheme.elevated(for: currentTheme) : DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        Group {
                            if isCoolingDown {
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                            }
                        }
                    )
            }
            .buttonStyle(.plain)
            .disabled(isCoolingDown)

        case .openSettings:
            Button(action: onOpenSettings) {
                Text(action.title)
                    .font(.system(.subheadline, weight: .medium))
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

        case .reviewPrivacy:
            Button(action: onReviewPrivacy) {
                Text(action.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .shadow(color: DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.3), radius: 4, y: 1)
            }
            .buttonStyle(.plain)

        case .grantAccess:
            Button(action: onOpenSettings) {
                Text(action.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .shadow(color: DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.3), radius: 4, y: 1)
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
