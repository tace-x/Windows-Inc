#if canImport(AppKit)
import AppKit
import SwiftUI
import DoomCore

@MainActor
@Observable
public final class PanelController: NSObject, NSWindowDelegate {
    public private(set) var panel: DoomPanel?
    @ObservationIgnored private var hostingView: NSHostingView<PanelView>?
    public private(set) var isVisible: Bool = false {
        didSet {
            if oldValue != isVisible {
                onVisibilityChangedHandler?(isVisible)
            }
        }
    }
    public var isPanelVisible: Bool {
        isVisible
    }
    public private(set) var visibility: LocalOverlayVisibility = .hiddenByUser
    public var userOrigin: CGPoint?

    public var lastPanelSize: CGSize?
    public var lastDoomSize: CGSize? {
        get { lastPanelSize }
        set { lastPanelSize = newValue }
    }
    public var lastGeminiSize: CGSize? {
        get { lastPanelSize }
        set { lastPanelSize = newValue }
    }
    public var shouldRestoreLayout: Bool = true
    public var currentTheme: AppTheme = .dark
    public var panelOpacity: Double = 1.0 {
        didSet {
            applyOpacity()
        }
    }

    public var state: PanelContentState = .empty
    public private(set) var statusNotice: PanelStatusNotice?
    @ObservationIgnored private var noticeDismissTask: Task<Void, Never>?

    /// Returns `true` when the floating DOOM assistant panel currently owns keyboard focus.
    public var isFloatingPanelKey: Bool {
        panel?.isKeyWindow == true
    }

    public var activeMode: PanelMode = .doom

    /// Returns the paste input expectation matching the currently active panel mode.
    public var currentPasteExpectation: PasteInputExpectation {
        if activeMode.isWebProvider {
            return .richOrWebContent
        } else if activeMode == .auto {
            return .plainTextOnly
        } else {
            return .readOnly
        }
    }
    public let webAIManager: WebAIManager
    public let geminiWebController: GeminiWebController
    /// Non-owning observation reference to the application-lifetime AUTO coordinator.
    /// Closing, hiding, or destroying `PanelController` must never alter AUTO execution.
    public weak var autoTypingCoordinator: AutoTypingCoordinator?
    public var autoModeViewModel: AutoTypingCoordinator? { autoTypingCoordinator }

    public var onCancelHandler: (() -> Void)?
    public var onCloseHandler: (() -> Void)?
    public var onCopyHandler: (() -> Void)?
    public var onRetryHandler: (() -> Void)?
    public var onOpenSettingsHandler: (() -> Void)?
    public var onReviewPrivacyHandler: (() -> Void)?
    public var onPrivacyModeChange: ((Bool) -> Void)?
    public var onVisibilityChangedHandler: ((Bool) -> Void)?
    public var onOpenInSafariHandler: (() -> Void)?
    public var onOpenURLHandler: ((URL) -> Void)?
    public var onModeChangedHandler: ((PanelMode) -> Void)?
    public var onLocalPasteValidationHandler: ((PasteInputExpectation) -> LocalPasteDirective)? {
        didSet {
            panel?.onLocalPasteValidation = onLocalPasteValidationHandler
        }
    }
    public var onThemeChangedHandler: ((AppTheme) -> Void)?
    public var onOpacityChangedHandler: ((Double) -> Void)?
    public var onSharedLayoutChangedHandler: ((CGPoint?, CGSize?) -> Void)?
    public var onLayoutChangedHandler: ((CGPoint?, CGSize?, CGSize?) -> Void)?

    public private(set) var isPrivacyModeEnabled: Bool = false
    public private(set) var hideLocallyFallbackEnabled: Bool = false

    public let assistant: AssistantController?

    public init(
        assistant: AssistantController? = nil,
        autoTypingCoordinator: AutoTypingCoordinator? = nil,
        webAIManager: WebAIManager? = nil
    ) {
        self.assistant = assistant
        let resolvedWebAIManager = webAIManager ?? WebAIManager()
        self.webAIManager = resolvedWebAIManager
        self.geminiWebController = GeminiWebController(provider: resolvedWebAIManager.geminiProvider)
        self.autoTypingCoordinator = autoTypingCoordinator
        super.init()

        self.webAIManager.applyTheme(self.currentTheme)

        if let assistant = assistant {
            self.state = PanelContentState(from: assistant.phase)
            bindToAssistant(assistant)
        }

        installScreenChangeObserver()
    }

    public convenience init(
        assistant: AssistantController? = nil,
        autoModeViewModel: AutoTypingCoordinator
    ) {
        self.init(assistant: assistant, autoTypingCoordinator: autoModeViewModel)
    }

    public var activeWebProvider: BaseWebAIProvider? {
        webAIManager.provider(for: activeMode)
    }

    public var activeWebProviderURL: URL? {
        activeWebProvider?.currentURL ?? activeMode.webProviderID?.officialURL
    }

    public func resetWebSession(for providerID: WebAIProviderID) async {
        await webAIManager.resetSession(for: providerID)
    }

    public func setMode(_ mode: PanelMode) {
        guard self.activeMode != mode else { return }
        self.activeMode = mode
        if mode.isWebProvider {
            webAIManager.activate(mode: mode)
        } else if mode == .auto {
            autoTypingCoordinator?.reconnectPanelView()
        }

        if let p = panel {
            let minSize = PanelGeometry.sharedMinSize
            p.minSize = minSize

            // Preserve the exact same window frame across modes.
            // Only clamp if display configuration changed and window is off-screen.
            let clampedRect = PanelGeometry.validateAndClampFrame(
                candidate: p.frame,
                allScreens: NSScreen.screens.map(\.visibleFrame),
                defaultScreen: currentScreenVisibleFrame(),
                minSize: minSize
            )
            if clampedRect != p.frame {
                p.setFrame(clampedRect, display: true, animate: false)
            }
            p.alphaValue = CGFloat(panelOpacity)
        }

        updateHostingView()
        onModeChangedHandler?(mode)
    }

    public func setTheme(_ theme: AppTheme) {
        guard self.currentTheme != theme else { return }
        self.currentTheme = theme
        webAIManager.applyTheme(theme)
        if let p = panel {
            p.appearance = NSAppearance(named: theme == .dark ? .darkAqua : .aqua)
        }
        updateHostingView()
        onThemeChangedHandler?(theme)
    }

    public func resetLayout() {
        dismissStatusNotice()
        self.userOrigin = nil
        self.lastPanelSize = nil
        if let p = panel {
            p.wasMovedByUser = false
            let screenFrame = currentScreenVisibleFrame()
            let minSize = PanelGeometry.sharedMinSize
            p.minSize = minSize
            let defaultSize = PanelGeometry.sharedDefaultSize
            let defaultFrame = CGRect(
                x: screenFrame.maxX - defaultSize.width - PanelGeometry.screenMargin,
                y: screenFrame.maxY - defaultSize.height - PanelGeometry.screenMargin,
                width: defaultSize.width,
                height: defaultSize.height
            )
            p.setFrame(defaultFrame, display: true, animate: false)
        }
        notifyLayoutChanged()
    }

    public func showStatusNotice(
        _ notice: PanelStatusNotice,
        showPanelIfHidden: Bool = true,
        autoDismissAfter: Duration? = .seconds(4)
    ) {
        noticeDismissTask?.cancel()
        self.statusNotice = notice
        updateHostingView()
        if showPanelIfHidden && !isVisible {
            show()
        }
        if let duration = autoDismissAfter {
            noticeDismissTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: duration)
                guard !Task.isCancelled else { return }
                self?.dismissStatusNotice()
            }
        }
    }

    public func dismissStatusNotice() {
        noticeDismissTask?.cancel()
        noticeDismissTask = nil
        if self.statusNotice != nil {
            self.statusNotice = nil
            updateHostingView()
        }
    }

    public func setOpacity(_ opacity: Double) {
        let clamped = min(max(opacity, 0.00), 1.00)
        guard abs(self.panelOpacity - clamped) > 0.0001 else { return }
        self.panelOpacity = clamped
        applyOpacity()
        updateHostingView()
        onOpacityChangedHandler?(clamped)
    }

    public func resetOpacity() {
        setOpacity(1.0)
    }

    private func applyOpacity() {
        guard let p = panel else { return }
        let alpha = CGFloat(panelOpacity)
        if abs(p.alphaValue - alpha) > 0.0001 {
            p.alphaValue = alpha
        }
    }

    public func setPrivacyMode(_ enabled: Bool) {
        guard self.isPrivacyModeEnabled != enabled else { return }
        self.isPrivacyModeEnabled = enabled
        applyExclusionConfiguration()
        if enabled && hideLocallyFallbackEnabled && isVisible {
            hide()
        }
        onPrivacyModeChange?(enabled)
    }

    public func setHideLocallyFallback(_ enabled: Bool) {
        guard self.hideLocallyFallbackEnabled != enabled else { return }
        self.hideLocallyFallbackEnabled = enabled
        if enabled && isPrivacyModeEnabled && isVisible {
            hide()
        }
    }

    public func applyExclusionConfiguration() {
        guard let p = panel else { return }
        let targetSharingType: NSWindow.SharingType = isPrivacyModeEnabled ? .none : .readOnly
        if p.sharingType != targetSharingType {
            p.sharingType = targetSharingType
        }
    }

    public func currentExclusionConfiguration() -> CaptureExclusionConfiguration {
        guard let p = panel else {
            return CaptureExclusionConfiguration(windowRecords: [])
        }
        let isNone = p.sharingType == .none
        return CaptureExclusionConfiguration(windowRecords: [
            WindowExclusionRecord(
                windowIdentifier: "DoomPanel",
                isExclusionConfigured: isNone,
                configurationDescription: isNone ? "none" : "readOnly"
            )
        ])
    }

    public func recreatePanel() {
        let wasVisible = isVisible
        let savedFrame = panel?.frame
        panel?.orderOut(nil)
        panel = nil
        hostingView = nil
        if wasVisible {
            let p = ensurePanelCreated()
            if let frame = savedFrame {
                p.setFrame(frame, display: true)
            }
            applyExclusionConfiguration()
            p.orderFrontRegardless()
            self.isVisible = true
            self.visibility = .visibleInteractive
        }
    }

    private func bindToAssistant(_ assistant: AssistantController) {
        assistant.onPhaseChange = { [weak self] newPhase in
            guard let self = self else { return }
            self.updateState(PanelContentState(from: newPhase))
            switch newPhase {
            case .succeeded, .failed:
                if !self.hideLocallyFallbackEnabled && !self.isVisible {
                    self.show(deliberateUserAction: false)
                }
            case .acquiring, .requesting, .idle:
                break
            }
        }
        assistant.onShowRequested = { [weak self] in
            guard let self = self else { return }
            self.show(deliberateUserAction: false)
        }
    }

    private func ensurePanelCreated() -> DoomPanel {
        let targetSharingType: NSWindow.SharingType = isPrivacyModeEnabled ? .none : .readOnly
        if let existing = panel {
            existing.sharingType = targetSharingType
            return existing
        }

        let minSize = PanelGeometry.sharedMinSize
        let targetSize: CGSize = (shouldRestoreLayout ? lastPanelSize : nil) ?? PanelGeometry.sharedDefaultSize

        let screenFrame = currentScreenVisibleFrame()
        let candidateOrigin = (shouldRestoreLayout ? userOrigin : nil) ?? CGPoint(
            x: screenFrame.maxX - targetSize.width - PanelGeometry.screenMargin,
            y: screenFrame.maxY - targetSize.height - PanelGeometry.screenMargin
        )
        let candidateFrame = CGRect(origin: candidateOrigin, size: targetSize)
        let targetFrame = PanelGeometry.validateAndClampFrame(
            candidate: candidateFrame,
            allScreens: NSScreen.screens.map(\.visibleFrame),
            defaultScreen: screenFrame,
            minSize: minSize
        )

        let newPanel = DoomPanel(contentRect: targetFrame, sharingType: targetSharingType)
        newPanel.sharingType = targetSharingType
        newPanel.minSize = minSize
        newPanel.alphaValue = CGFloat(panelOpacity)
        newPanel.appearance = NSAppearance(named: currentTheme == .dark ? .darkAqua : .aqua)
        newPanel.delegate = self
        newPanel.onCancelOrClose = { [weak self] in
            guard let self = self else { return }
            if self.assistant?.isBusy == true {
                self.handleCancel()
            } else {
                self.handleClose()
            }
        }
        newPanel.onLocalPasteValidation = onLocalPasteValidationHandler
        newPanel.currentPasteExpectationProvider = { [weak self] in
            self?.currentPasteExpectation ?? .richOrWebContent
        }
        self.panel = newPanel

        let rootView = makePanelView()
        let hosting = NSHostingView(rootView: rootView)
        hosting.autoresizingMask = [.width, .height]
        hosting.sizingOptions = []
        newPanel.contentView = hosting
        self.hostingView = hosting

        applyExclusionConfiguration()
        return newPanel
    }

    private func makePanelView() -> PanelView {
        PanelView(
            state: self.state,
            activeMode: self.activeMode,
            currentTheme: self.currentTheme,
            panelOpacity: self.panelOpacity,
            webAIManager: self.webAIManager,
            geminiWebController: self.geminiWebController,
            autoModeViewModel: self.autoTypingCoordinator,
            onModeChanged: { [weak self] newMode in
                self?.setMode(newMode)
            },
            onThemeChanged: { [weak self] newTheme in
                self?.setTheme(newTheme)
            },
            onOpacityChanged: { [weak self] newOpacity in
                self?.setOpacity(newOpacity)
            },
            onOpenInSafari: { [weak self] in
                if let url = self?.activeWebProviderURL, let urlHandler = self?.onOpenURLHandler {
                    urlHandler(url)
                } else {
                    self?.onOpenInSafariHandler?()
                }
            },
            onOpenExternalURL: { [weak self] url in
                if let urlHandler = self?.onOpenURLHandler {
                    urlHandler(url)
                } else {
                    self?.onOpenInSafariHandler?()
                }
            },
            privacyStatusLine: (isPrivacyModeEnabled && !hideLocallyFallbackEnabled) ? "Exclusion requested; not confirmed for your sharing method. It may appear on your shared screen." : nil,
            statusNotice: self.statusNotice,
            onChooseFallback: { [weak self] in
                self?.setHideLocallyFallback(true)
            },
            onDismissNotice: { [weak self] in
                self?.dismissStatusNotice()
            },
            onNoticeAction: { [weak self] in
                self?.onOpenSettingsHandler?()
            },
            onClose: { [weak self] in self?.handleClose() },
            onCancel: { [weak self] in self?.handleCancel() },
            onCopy: { [weak self] in
                self?.assistant?.copyResponse()
                self?.onCopyHandler?()
            },
            onRetry: { [weak self] in
                self?.assistant?.retry()
                self?.onRetryHandler?()
            },
            onOpenSettings: { [weak self] in self?.onOpenSettingsHandler?() },
            onReviewPrivacy: { [weak self] in self?.onReviewPrivacyHandler?() }
        )
    }

    public func updateState(_ newState: PanelContentState) {
        self.state = newState
        updateHostingView()

        // VoiceOver announcements per UI_SPECIFICATION.md §8
        switch newState {
        case .acquiring:
            postAccessibilityAnnouncement("Reading selection")
        case .requesting:
            postAccessibilityAnnouncement("Asking Gemini")
        case .succeeded:
            postAccessibilityAnnouncement("Response ready")
        case .failed(let presentation, _):
            postAccessibilityAnnouncement(presentation.title)
        case .empty:
            break
        }
    }

    private func updateHostingView() {
        hostingView?.rootView = makePanelView()

        if isPrivacyModeEnabled && hideLocallyFallbackEnabled {
            if isVisible {
                hide()
            }
            return
        }

        applyExclusionConfiguration()
    }

    public func show(deliberateUserAction: Bool = false) {
        if isPrivacyModeEnabled && hideLocallyFallbackEnabled && !deliberateUserAction {
            return
        }

        let p = ensurePanelCreated()
        applyExclusionConfiguration()

        let minSize = PanelGeometry.sharedMinSize
        p.minSize = minSize

        if activeMode.isWebProvider {
            webAIManager.activate(mode: activeMode)
        }

        let screenFrame = currentScreenVisibleFrame()
        let clampedRect = PanelGeometry.validateAndClampFrame(
            candidate: p.frame,
            allScreens: NSScreen.screens.map(\.visibleFrame),
            defaultScreen: screenFrame,
            minSize: minSize
        )
        if clampedRect != p.frame {
            p.setFrame(clampedRect, display: true, animate: false)
        }

        p.alphaValue = CGFloat(panelOpacity)
        p.orderFrontRegardless()
        self.isVisible = true
        self.visibility = .visibleInteractive
        autoTypingCoordinator?.setPanelVisibility(true)
    }

    public func hide() {
        dismissStatusNotice()
        guard let p = panel, isVisible else { return }
        self.userOrigin = p.frame.origin
        self.lastPanelSize = p.frame.size
        notifyLayoutChanged()
        p.orderOut(nil)
        self.isVisible = false
        self.visibility = (isPrivacyModeEnabled && hideLocallyFallbackEnabled) ? .hiddenByLocalFallback : .hiddenByUser
        autoTypingCoordinator?.setPanelVisibility(false)
    }

    public func toggle() {
        if isVisible {
            hide()
        } else {
            show(deliberateUserAction: true)
        }
    }

    public func runSelfTest(osVersion: String = "macOS") async -> VerificationStatus {
        let p = ensurePanelCreated()
        applyExclusionConfiguration()
        guard p.sharingType == .none else {
            return .selfTestFailed(api: "WindowServer", osVersion: osVersion)
        }
        return .selfTestPassed(api: "WindowServer", osVersion: osVersion)
    }

    private func handleClose() {
        hide()
        onCloseHandler?()
    }

    private func handleCancel() {
        hide()
        assistant?.cancel()
        onCancelHandler?()
    }

    private func currentScreenVisibleFrame() -> CGRect {
        let mouseLocation = NSEvent.mouseLocation
        let pointerScreen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
        return (pointerScreen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private func postAccessibilityAnnouncement(_ announcement: String) {
        guard let p = panel else { return }
        NSAccessibility.post(
            element: p,
            notification: .announcementRequested,
            userInfo: [
                .announcement: announcement,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }

    // MARK: - NSWindowDelegate

    public func windowWillClose(_ notification: Notification) {
        self.isVisible = false
        self.visibility = (isPrivacyModeEnabled && hideLocallyFallbackEnabled) ? .hiddenByLocalFallback : .hiddenByUser
        autoTypingCoordinator?.setPanelVisibility(false)
    }

    public func windowDidResignKey(_ notification: Notification) {
        // Non-activating panel focus loss must never interrupt active AUTO execution.
    }

    public func windowDidMove(_ notification: Notification) {
        guard let p = panel, p.wasMovedByUser else { return }
        self.userOrigin = p.frame.origin
        notifyLayoutChanged()
    }

    public func windowDidEndLiveResize(_ notification: Notification) {
        guard let p = panel else { return }
        let minSize = PanelGeometry.sharedMinSize
        let clamped = PanelGeometry.validateAndClampFrame(
            candidate: p.frame,
            allScreens: NSScreen.screens.map(\.visibleFrame),
            defaultScreen: currentScreenVisibleFrame(),
            minSize: minSize
        )
        if clamped != p.frame {
            p.setFrame(clamped, display: true, animate: false)
        }
        self.userOrigin = clamped.origin
        self.lastPanelSize = clamped.size
        notifyLayoutChanged()
    }

    public func windowDidResize(_ notification: Notification) {
        guard let p = panel else { return }
        self.userOrigin = p.frame.origin
        self.lastPanelSize = p.frame.size
        notifyLayoutChanged()
    }

    private func notifyLayoutChanged() {
        onSharedLayoutChangedHandler?(userOrigin, lastPanelSize)
        onLayoutChangedHandler?(userOrigin, lastPanelSize, lastPanelSize)
    }

    // MARK: - Screen Changes

    private func installScreenChangeObserver() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleScreenParametersChanged()
            }
        }
    }

    private func handleScreenParametersChanged() {
        guard let p = panel, isVisible else { return }
        let minSize = PanelGeometry.sharedMinSize
        let clamped = PanelGeometry.validateAndClampFrame(
            candidate: p.frame,
            allScreens: NSScreen.screens.map(\.visibleFrame),
            defaultScreen: currentScreenVisibleFrame(),
            minSize: minSize
        )
        if clamped != p.frame {
            p.setFrame(clamped, display: true, animate: false)
            self.userOrigin = clamped.origin
            self.lastPanelSize = clamped.size
            notifyLayoutChanged()
        }
    }
}
#endif
