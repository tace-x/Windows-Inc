import AppKit
import SwiftUI
import DoomCore
import DoomServices
import DoomFeatures
import OSLog

private struct AppPreferences: PreferencesStoring {
    private let privacyKey = "privacyNoticeAcknowledgedVersion"
    private let copyFallbackKey = "copyFallbackEnabled"
    private let modelOverrideKey = "modelIDOverride"
    private let activeProviderKey = "activeProviderID"
    private let providerPriorityKey = "providerPriorityOrder"
    private let isFailoverEnabledKey = "isFailoverEnabled"
    private let activePanelModeKey = "activePanelMode"
    private let isGeminiWebEnabledKey = "isGeminiWebEnabled"
    private let isAutonomousEnabledKey = "isAutonomousIntelligenceEnabled"
    private let autonomousLimitsKey = "autonomousPlanLimits"
    private let appThemeKey = "appTheme"
    private let restorePanelLayoutKey = "restorePanelLayout"
    private let lastPanelOriginKey = "lastPanelOrigin"
    private let lastSharedPanelSizeKey = "lastSharedPanelSize"
    private let lastDoomPanelSizeKey = "lastDoomPanelSize"
    private let lastGeminiPanelSizeKey = "lastGeminiPanelSize"
    private let providerConfigPrefix = "providerConfig_"

    var privacyNoticeAcknowledgedVersion: Int {
        get { UserDefaults.standard.integer(forKey: privacyKey) }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: privacyKey) }
    }

    var copyFallbackEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: copyFallbackKey) }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: copyFallbackKey) }
    }

    var modelIDOverride: String? {
        get { UserDefaults.standard.string(forKey: modelOverrideKey) }
        nonmutating set {
            if let value = newValue {
                UserDefaults.standard.set(value, forKey: modelOverrideKey)
            } else {
                UserDefaults.standard.removeObject(forKey: modelOverrideKey)
            }
        }
    }

    var activeProviderID: ProviderID {
        get {
            guard let raw = UserDefaults.standard.string(forKey: activeProviderKey),
                  let id = ProviderID(rawValue: raw) else {
                return .gemini
            }
            return id
        }
        nonmutating set {
            UserDefaults.standard.set(newValue.rawValue, forKey: activeProviderKey)
        }
    }

    var providerPriority: [ProviderID] {
        get {
            guard let array = UserDefaults.standard.stringArray(forKey: providerPriorityKey) else {
                return ProviderID.defaultPriority
            }
            var list = array.compactMap { ProviderID(rawValue: $0) }
            for p in ProviderID.allCases where !list.contains(p) {
                list.append(p)
            }
            return list
        }
        nonmutating set {
            UserDefaults.standard.set(newValue.map(\.rawValue), forKey: providerPriorityKey)
        }
    }

    var isFailoverEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: isFailoverEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: isFailoverEnabledKey)
        }
        nonmutating set {
            UserDefaults.standard.set(newValue, forKey: isFailoverEnabledKey)
        }
    }

    var activePanelMode: PanelMode {
        get {
            guard let raw = UserDefaults.standard.string(forKey: activePanelModeKey),
                  let mode = PanelMode(rawValue: raw) else {
                return .doom
            }
            return mode
        }
        nonmutating set {
            UserDefaults.standard.set(newValue.rawValue, forKey: activePanelModeKey)
        }
    }

    var isGeminiWebEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: isGeminiWebEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: isGeminiWebEnabledKey)
        }
        nonmutating set {
            UserDefaults.standard.set(newValue, forKey: isGeminiWebEnabledKey)
        }
    }

    var isAutonomousIntelligenceEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: isAutonomousEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: isAutonomousEnabledKey)
        }
        nonmutating set {
            UserDefaults.standard.set(newValue, forKey: isAutonomousEnabledKey)
        }
    }

    var autonomousLimits: TaskPlanLimits {
        get {
            guard let data = UserDefaults.standard.data(forKey: autonomousLimitsKey),
                  let limits = try? JSONDecoder().decode(TaskPlanLimits.self, from: data) else {
                return .default
            }
            return limits
        }
        nonmutating set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: autonomousLimitsKey)
            }
        }
    }

    var appTheme: AppTheme {
        get {
            guard let raw = UserDefaults.standard.string(forKey: appThemeKey),
                  let theme = AppTheme(rawValue: raw) else {
                return .dark
            }
            return theme
        }
        nonmutating set {
            UserDefaults.standard.set(newValue.rawValue, forKey: appThemeKey)
        }
    }

    var restorePanelLayout: Bool {
        get {
            if UserDefaults.standard.object(forKey: restorePanelLayoutKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: restorePanelLayoutKey)
        }
        nonmutating set {
            UserDefaults.standard.set(newValue, forKey: restorePanelLayoutKey)
        }
    }

    var lastPanelOrigin: PanelPoint? {
        get {
            guard let data = UserDefaults.standard.data(forKey: lastPanelOriginKey),
                  let point = try? JSONDecoder().decode(PanelPoint.self, from: data) else {
                return nil
            }
            return point
        }
        nonmutating set {
            if let value = newValue, let data = try? JSONEncoder().encode(value) {
                UserDefaults.standard.set(data, forKey: lastPanelOriginKey)
            } else {
                UserDefaults.standard.removeObject(forKey: lastPanelOriginKey)
            }
        }
    }

    var lastPanelSize: PanelSize? {
        get {
            if let data = UserDefaults.standard.data(forKey: lastSharedPanelSizeKey),
               let size = try? JSONDecoder().decode(PanelSize.self, from: data) {
                return size
            }
            if let data = UserDefaults.standard.data(forKey: lastDoomPanelSizeKey),
               let size = try? JSONDecoder().decode(PanelSize.self, from: data) {
                return size
            }
            if let data = UserDefaults.standard.data(forKey: lastGeminiPanelSizeKey),
               let size = try? JSONDecoder().decode(PanelSize.self, from: data) {
                return size
            }
            return nil
        }
        nonmutating set {
            if let value = newValue, let data = try? JSONEncoder().encode(value) {
                UserDefaults.standard.set(data, forKey: lastSharedPanelSizeKey)
            } else {
                UserDefaults.standard.removeObject(forKey: lastSharedPanelSizeKey)
            }
        }
    }

    var lastDoomPanelSize: PanelSize? {
        get { lastPanelSize }
        nonmutating set { lastPanelSize = newValue }
    }

    var lastGeminiPanelSize: PanelSize? {
        get { lastPanelSize }
        nonmutating set { lastPanelSize = newValue }
    }

    func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        let key = providerConfigPrefix + providerID.rawValue
        guard let data = UserDefaults.standard.data(forKey: key),
              let config = try? JSONDecoder().decode(ProviderConfiguration.self, from: data) else {
            return ProviderConfiguration.defaultConfiguration(for: providerID)
        }
        return config
    }

    func saveProviderConfiguration(_ configuration: ProviderConfiguration) {
        let key = providerConfigPrefix + configuration.providerID.rawValue
        if let data = try? JSONEncoder().encode(configuration) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

@MainActor
@Observable
final class AppDelegate: NSObject, NSApplicationDelegate {
    let context: AppContext
    let mainWindowModel: MainWindowModel
    let assistantController: AssistantController
    let panelController: PanelController
    let shortcutMonitor: SystemShortcutMonitor
    let permissionChecker: SystemPermissionChecker
    let textAcquirer: any TextAcquiring
    let preferences: any PreferencesStoring
    let credentialStore: any CredentialStoring
    let geminiClient: any AIResponding
    let masterCopyEngine: MasterCopyEngine

    @ObservationIgnored var openWindowAction: (() -> Void)?
    @ObservationIgnored private var lastPanelToggleInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let panelToggleDebounceDuration: Duration = .milliseconds(250)
    @ObservationIgnored private var lastActivationInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let activationDebounceDuration: Duration = .milliseconds(250)

    @ObservationIgnored private let lifecycleLogger: Logger
    @ObservationIgnored private let configLogger: Logger

    var isPanelVisible: Bool {
        panelController.isVisible
    }

    var isAcquiring: Bool {
        assistantController.isAcquiring
    }

    var menuStatusText: String {
        MenuStatusFormatter.statusText(
            phase: assistantController.phase,
            isPanelVisible: panelController.isVisible,
            isPrivacyModeEnabled: panelController.isPrivacyModeEnabled,
            fallbackText: mainWindowModel.statusText
        )
    }

    override init() {
        let loadedContext = AppContext.make(
            infoDictionary: Bundle.main.infoDictionary ?? [:],
            arguments: ProcessInfo.processInfo.arguments
        )
        self.context = loadedContext

        // LIFE-14: Single-instance guard (skipped for diagnose and smoke-test CLI invocations)
        if !loadedContext.launchOptions.isDiagnose && !loadedContext.launchOptions.isSmokeTest {
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let isDuplicate = SingleInstancePolicy.checkAndHandleDuplicate(
                bundleIdentifier: loadedContext.configuration.bundleIdentifier,
                currentPID: currentPID
            )
            if isDuplicate {
                exit(0)
            }
        }

        self.lifecycleLogger = Logger(category: .lifecycle, configuration: loadedContext.configuration)
        self.configLogger = Logger(category: .configuration, configuration: loadedContext.configuration)

        let prefs = AppPreferences()
        self.preferences = prefs
        let perms = SystemPermissionChecker()
        self.permissionChecker = perms
        let acquirer = SystemTextAcquirer(
            permissions: perms,
            ownBundleIdentifier: loadedContext.configuration.bundleIdentifier
        )
        self.textAcquirer = acquirer

        let monitor = SystemShortcutMonitor(permissions: perms)
        self.shortcutMonitor = monitor

        let keyStore = KeychainCredentialStore(
            service: loadedContext.configuration.bundleIdentifier,
            account: "gemini-api-key"
        )
        self.credentialStore = keyStore
        let multiProvider = MultiProviderManager(
            credentials: keyStore,
            preferences: prefs
        )
        self.geminiClient = multiProvider

        let assistantDeps = AssistantDependencies(
            permissions: perms,
            credentials: keyStore,
            textAcquirer: acquirer,
            ai: multiProvider,
            preferences: prefs,
            copyToPasteboard: { text in
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            },
            sleep: { duration in
                try await Task.sleep(for: duration)
            }
        )
        let assistant = AssistantController(dependencies: assistantDeps)
        self.assistantController = assistant

        let copyEngine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                let pb = NSPasteboard.general
                pb.clearContents()
                return pb.setString(text, forType: .string)
            }
        )
        self.masterCopyEngine = copyEngine

        let controller = PanelController(assistant: assistant)
        controller.activeMode = prefs.activePanelMode
        controller.currentTheme = prefs.appTheme
        controller.shouldRestoreLayout = prefs.restorePanelLayout
        if prefs.restorePanelLayout {
            if let origin = prefs.lastPanelOrigin {
                controller.userOrigin = CGPoint(x: origin.x, y: origin.y)
            }
            if let size = prefs.lastPanelSize {
                controller.lastPanelSize = CGSize(width: size.width, height: size.height)
            }
        }
        controller.onModeChangedHandler = { [prefs] newMode in
            prefs.activePanelMode = newMode
        }
        controller.onSharedLayoutChangedHandler = { [prefs] origin, size in
            if let origin = origin {
                prefs.lastPanelOrigin = PanelPoint(x: Double(origin.x), y: Double(origin.y))
            } else {
                prefs.lastPanelOrigin = nil
            }
            if let size = size {
                prefs.lastPanelSize = PanelSize(width: Double(size.width), height: Double(size.height))
            } else {
                prefs.lastPanelSize = nil
            }
        }
        controller.onLayoutChangedHandler = { [prefs] origin, doomSize, geminiSize in
            if let origin = origin {
                prefs.lastPanelOrigin = PanelPoint(x: Double(origin.x), y: Double(origin.y))
            } else {
                prefs.lastPanelOrigin = nil
            }
            let effectiveSize = doomSize ?? geminiSize
            if let size = effectiveSize {
                prefs.lastPanelSize = PanelSize(width: Double(size.width), height: Double(size.height))
            } else {
                prefs.lastPanelSize = nil
            }
        }
        controller.onOpenInSafariHandler = {
            NSWorkspace.shared.open(GeminiWebController.geminiURL)
        }
        self.panelController = controller

        let dependencies = MainWindowModel.Dependencies(
            permissions: perms,
            preferences: prefs,
            hasAPIKeyProvider: {
                (try? await keyStore.hasAPIKey()) ?? false
            },
            saveAPIKeyAction: { key in
                guard let validated = APIKey(validating: key) else {
                    return .failure(.invalidKeyFormat)
                }
                do {
                    try await keyStore.saveAPIKey(validated)
                    return .success(())
                } catch let error as CredentialStoreError {
                    return .failure(error)
                } catch {
                    return .failure(.unexpectedStatus(-1))
                }
            },
            deleteAPIKeyAction: {
                do {
                    try await keyStore.deleteAPIKey()
                    return true
                } catch {
                    return false
                }
            },
            shortcutStatusProvider: { [weak monitor] in
                monitor?.status ?? ShortcutStatus(
                    activation: .needsAccessibility,
                    panelToggle: .available
                )
            },
            restartAction: {
                NSApp.relaunch()
            },
            testConnectionAction: { [weak assistant] in
                guard let assistant = assistant else {
                    return (false, "Service unavailable")
                }
                return await assistant.testConnection()
            },
            isPrivacyModeEnabledProvider: { [weak controller] in
                controller?.isPrivacyModeEnabled ?? false
            },
            setPrivacyModeAction: { [weak controller] enabled in
                controller?.setPrivacyMode(enabled)
            },
            setHideLocallyFallbackAction: { [weak controller] enabled in
                controller?.setHideLocallyFallback(enabled)
            },
            selfTestAction: { [weak controller] in
                guard let controller = controller else {
                    return .unavailable(reason: "Overlay controller not available")
                }
                guard CGPreflightScreenCaptureAccess() else {
                    return .unavailable(reason: "Screen Recording permission not granted (required for self-test)")
                }
                return await controller.runSelfTest(osVersion: ProcessInfo.processInfo.operatingSystemVersionString)
            },
            providerKeyStatusProvider: { (providerID: ProviderID) in
                (try? await keyStore.hasAPIKey(for: providerID)) ?? false
            },
            saveProviderKeyAction: { (key: String, providerID: ProviderID) in
                let minLen = (providerID == .freeLLMAPI ? 1 : (providerID == .groq ? 10 : 20))
                guard let validated = APIKey(validating: key, minLength: minLen) else {
                    return .failure(.invalidKeyFormat)
                }
                do {
                    try await keyStore.saveAPIKey(validated, for: providerID)
                    return .success(())
                } catch let error as CredentialStoreError {
                    return .failure(error)
                } catch {
                    return .failure(.unexpectedStatus(-1))
                }
            },
            deleteProviderKeyAction: { (providerID: ProviderID) in
                do {
                    try await keyStore.deleteAPIKey(for: providerID)
                    return true
                } catch {
                    return false
                }
            },
            testProviderConnectionAction: { (providerID: ProviderID) in
                await multiProvider.testConnection(for: providerID)
            },
            fetchModelsAction: { (providerID: ProviderID) in
                await multiProvider.fetchModels(for: providerID)
            },
            saveProviderConfigAction: { (config: ProviderConfiguration) in
                prefs.saveProviderConfiguration(config)
            },
            getProviderConfigAction: { (providerID: ProviderID) in
                prefs.providerConfiguration(for: providerID)
            },
            setActiveProviderAction: { (providerID: ProviderID) in
                prefs.activeProviderID = providerID
            },
            getActiveProviderAction: {
                prefs.activeProviderID
            },
            saveProviderPriorityAction: { (priority: [ProviderID]) in
                prefs.providerPriority = priority
            },
            getProviderPriorityAction: {
                prefs.providerPriority
            },
            saveFailoverEnabledAction: { (enabled: Bool) in
                prefs.isFailoverEnabled = enabled
            },
            getFailoverEnabledAction: {
                prefs.isFailoverEnabled
            },
            fetchAnalyticsSummaryAction: { (filter: AnalyticsTimeFilter) in
                let events = await multiProvider.analytics.fetchEvents()
                return AnalyticsSummary.compute(from: events, filter: filter)
            },
            fetchRoutingEventsAction: {
                await multiProvider.analytics.fetchRoutingEvents()
            },
            clearAnalyticsAction: {
                await multiProvider.analytics.clear()
            },
            runDiagnosticsAction: {
                await multiProvider.runDiagnostics(
                    appVersion: loadedContext.configuration.version,
                    appBuild: loadedContext.configuration.build,
                    bundleIdentifier: loadedContext.configuration.bundleIdentifier,
                    operatingSystemVersion: ProcessInfo.processInfo.operatingSystemVersionString
                )
            },
            setThemeAction: { [weak controller] newTheme in
                controller?.setTheme(newTheme)
            },
            resetLayoutAction: { [weak controller] in
                controller?.resetLayout()
            }
        )

        self.mainWindowModel = MainWindowModel(context: loadedContext, dependencies: dependencies)

        super.init()

        controller.onThemeChangedHandler = { [prefs, weak self] newTheme in
            prefs.appTheme = newTheme
            self?.mainWindowModel.appTheme = newTheme
            self?.nativeMainWindow?.appearance = NSAppearance(named: newTheme == .dark ? .darkAqua : .aqua)
        }

        controller.onOpenSettingsHandler = { [weak self] in
            self?.openMainWindow()
        }
        controller.onReviewPrivacyHandler = { [weak self] in
            self?.openPrivacyNotice()
        }
        controller.onPrivacyModeChange = { [weak self] enabled in
            guard let self = self else { return }
            if self.mainWindowModel.isPrivacyModeEnabled != enabled {
                self.mainWindowModel.isPrivacyModeEnabled = enabled
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        lifecycleLogger.info("Application did finish launching")

        shortcutMonitor.start()
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            for await event in self.shortcutMonitor.events {
                self.handleShortcutEvent(event)
            }
        }

        if let issue = context.configurationIssue {
            configLogger.warning("Running with degraded configuration due to issue with key: \(issue.key, privacy: .public)")
        }

        if context.launchOptions.isDiagnose {
            Task { @MainActor in
                await self.runDiagnoseRoutine()
                NSApp.terminate(nil)
            }
            return
        }

        if context.launchOptions.isSmokeTest {
            openMainWindow()
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                let hasVisibleWindow = NSApp.windows.contains { $0.isVisible }
                if hasVisibleWindow {
                    FileHandle.standardOutput.write(Data("DOOM_SMOKE_OK\n".utf8))
                    NSApp.terminate(nil)
                } else {
                    FileHandle.standardError.write(Data("DOOM_SMOKE_FAIL: No visible window\n".utf8))
                    exit(EXIT_FAILURE)
                }
            }
        } else if !mainWindowModel.isSetupComplete {
            // LIFE-01: First launch or setup needed opens the main window
            openMainWindow()
        }
    }

    private func runDiagnoseRoutine() async {
        let stdout = FileHandle.standardOutput
        let writeLine = { (str: String) in
            stdout.write(Data((str + "\n").utf8))
        }
        writeLine("=== DOOM GEMINI DIAGNOSTICS ===")
        writeLine("Timestamp: \(Date().ISO8601Format())")

        do {
            if let _ = try await credentialStore.readAPIKey() {
                writeLine("DIAG_KEY: Key present in Keychain")
            } else {
                writeLine("DIAG_KEY: No API key found in Keychain")
                writeLine("=== END DIAGNOSTICS ===")
                return
            }
        } catch {
            writeLine("DIAG_KEY_ERROR: Failed to read key: \(error.localizedDescription)")
            writeLine("=== END DIAGNOSTICS ===")
            return
        }

        let configuredModel = preferences.modelIDOverride ?? ModelID.default.rawValue
        writeLine("DIAG_CONFIGURED_MODEL: \(configuredModel)")

        writeLine("DIAG_STEP: Executing testConnection()...")
        let t0 = Date()
        await mainWindowModel.testConnection()
        let elapsed = Date().timeIntervalSince(t0)
        let success = mainWindowModel.isTestConnectionSuccess
        let msg = mainWindowModel.testConnectionResult ?? "nil"

        if let diag = (geminiClient as? GeminiClient)?.lastDiagnostics ?? (geminiClient as? MultiProviderManager)?.lastDiagnostics {
            writeLine("DIAG_REQUEST_START: \(diag.startTimestamp)")
            writeLine("DIAG_REQUEST_COMPLETION: \(diag.completionTimestamp)")
            writeLine("DIAG_ENDPOINT: \(diag.endpoint)")
            writeLine("DIAG_OPERATION: \(diag.operation)")
            writeLine("DIAG_MODEL: \(diag.model)")
            writeLine("DIAG_HTTP_STATUS: \(diag.httpStatusCode.map(String.init) ?? "none")")
            writeLine("DIAG_PARSED_GOOGLE_ERROR: \(diag.parsedGoogleErrorFormat)")
            writeLine("DIAG_PROVIDER_CODE: \(diag.sanitizedProviderErrorCode ?? "none")")
            writeLine("DIAG_PROVIDER_MESSAGE: \(diag.sanitizedProviderErrorMessage ?? "none")")
            writeLine("DIAG_INTERNAL_ERROR: \(diag.internalErrorCase)")
        }

        writeLine("DIAG_RESULT: success=\(success), duration=\(String(format: "%.3f", elapsed))s, message=\(msg)")
        writeLine("=== END DIAGNOSTICS ===")
    }

    @ObservationIgnored private var isMasterCopyInFlight = false
    @ObservationIgnored private var lastMasterCopyInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let masterCopyDebounceDuration: Duration = .milliseconds(300)

    func handleShortcutEvent(_ event: ShortcutEvent) {
        switch event {
        case .activate(let origin):
            lifecycleLogger.notice("Shortcut event received: activate (origin=\(origin == .chord ? "chord" : "menu", privacy: .public))")
            panelController.setMode(.doom)
            handleAskSelection(origin: origin)
        case .togglePanel:
            lifecycleLogger.notice("Shortcut event received: togglePanel")
            togglePanel()
        case .masterCopy, .geminiHandoff:
            lifecycleLogger.notice("Shortcut event received: masterCopy")
            handleMasterCopy()
        }
    }

    func handleMasterCopy() {
        let now = ContinuousClock.now
        guard now - lastMasterCopyInstant >= masterCopyDebounceDuration else {
            lifecycleLogger.notice("Ignoring duplicate master copy event within debounce window")
            return
        }
        lastMasterCopyInstant = now

        guard !isMasterCopyInFlight else {
            lifecycleLogger.notice("Ignoring master copy activation while previous execution is in flight")
            return
        }
        isMasterCopyInFlight = true

        Task { @MainActor in
            defer { self.isMasterCopyInFlight = false }
            let result = await self.masterCopyEngine.execute(
                copyFallbackEnabled: self.preferences.copyFallbackEnabled
            )
            self.lifecycleLogger.notice("Master copy completed with state: \(result.statusDescription, privacy: .public)")

            self.showMasterCopyToast(state: result)
            self.postAccessibilityNotification(result.statusDescription)
        }
    }

    @ObservationIgnored private var toastWindow: MasterCopyToastWindow?
    @ObservationIgnored private var toastDismissTask: Task<Void, Never>?

    private func showMasterCopyToast(state: MasterCopyState) {
        switch state {
        case .idle, .acquiringSelection, .copying:
            return
        default:
            break
        }

        toastDismissTask?.cancel()

        let currentScreen = NSScreen.main ?? NSScreen.screens.first
        guard let screen = currentScreen else { return }

        let toastView = MasterCopyToastView(state: state, theme: preferences.appTheme)
        let size = toastView.frame.size
        let screenFrame = screen.visibleFrame
        let x = screenFrame.midX - (size.width / 2.0)
        let y = screenFrame.maxY - size.height - 24.0

        let rect = NSRect(x: x, y: y, width: size.width, height: size.height)

        let window: MasterCopyToastWindow
        if let existing = toastWindow {
            window = existing
            window.contentView = toastView
            window.setFrame(rect, display: true)
        } else {
            window = MasterCopyToastWindow(
                contentRect: rect,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.level = .floating
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = true
            window.ignoresMouseEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
            window.isReleasedWhenClosed = false
            window.contentView = toastView
            self.toastWindow = window
        }

        window.alphaValue = 1.0
        window.orderFrontRegardless()

        let dismissDuration: Duration = state.isSuccess ? .milliseconds(1800) : .milliseconds(2200)

        toastDismissTask = Task { @MainActor [weak self, weak window] in
            try? await Task.sleep(for: dismissDuration)
            guard !Task.isCancelled, let win = window else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                win.animator().alphaValue = 0.0
            }, completionHandler: {
                win.orderOut(nil)
                self?.toastWindow = nil
            })
        }
    }

    private func postAccessibilityNotification(_ announcement: String) {
        guard let app = NSApp else { return }
        NSAccessibility.post(
            element: app,
            notification: .announcementRequested,
            userInfo: [
                .announcement: announcement,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // UI-21: Closing main window keeps DOOM running
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // LIFE-11: Quit during acquisition/fallback defers until restore completes
        if assistantController.isAcquiring, let task = assistantController.currentTask {
            lifecycleLogger.notice("Termination requested while acquisition in flight; deferring termination until finished")
            Task {
                _ = await task.result
                NSApp.reply(toApplicationShouldTerminate: true)
            }
            return .terminateLater
        }
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // LIFE-04: Reopen opens the main window
        openMainWindow()
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        shortcutMonitor.refreshAfterPermissionChange()
        Task {
            await mainWindowModel.refresh()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        shortcutMonitor.stop()
        lifecycleLogger.info("Application will terminate")
    }

    @ObservationIgnored private var nativeMainWindow: NSWindow?

    func openMainWindow() {
        NSApp.activate()
        if let window = NSApp.windows.first(where: { ($0.title == "DOOM" || $0.identifier?.rawValue == "main") && !($0 is DoomPanel) }) {
            window.makeKeyAndOrderFront(nil)
            return
        }

        if let window = nativeMainWindow {
            window.makeKeyAndOrderFront(nil)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "DOOM — AI Control Center"
        window.identifier = NSUserInterfaceItemIdentifier("main")
        window.minSize = NSSize(width: 640, height: 560)
        window.maxSize = NSSize(width: 1000, height: CGFloat.greatestFiniteMagnitude)
        window.center()
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: preferences.appTheme == .dark ? .darkAqua : .aqua)
        let hosting = NSHostingView(
            rootView: MainWindowView(
                model: mainWindowModel,
                onCopyReport: { reportText in
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(reportText, forType: .string)
                },
                onOpenInSafari: {
                    NSWorkspace.shared.open(GeminiWebController.geminiURL)
                }
            )
        )
        window.contentView = hosting
        self.nativeMainWindow = window
        window.makeKeyAndOrderFront(nil)
    }

    func openPrivacyNotice() {
        openMainWindow()
        mainWindowModel.isPrivacySheetPresented = true
    }

    func togglePanel() {
        let now = ContinuousClock.now
        guard now - lastPanelToggleInstant >= panelToggleDebounceDuration else {
            lifecycleLogger.notice("Ignoring duplicate panel toggle within debounce window")
            return
        }
        lastPanelToggleInstant = now
        panelController.toggle()
    }

    func handleAskSelection(origin: ActivationOrigin = .menu) {
        let now = ContinuousClock.now
        guard now - lastActivationInstant >= activationDebounceDuration else {
            lifecycleLogger.notice("Ignoring duplicate activation event within debounce window")
            return
        }
        lastActivationInstant = now
        assistantController.handleActivation(origin: origin)
    }

    func quit() {
        NSApp.terminate(nil)
    }
}

@MainActor
final class MasterCopyToastWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class MasterCopyToastView: NSView {
    private let iconView = NSImageView()
    private let label = NSTextField(labelWithString: "")

    init(state: MasterCopyState, theme: AppTheme) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = true
        wantsLayer = true

        let isDark = (theme == .dark)

        layer?.cornerRadius = 18
        layer?.masksToBounds = true

        let bgHex = isDark ? DoomTheme.rawDarkBgHigh : DoomTheme.rawLightBgHigh
        let bgNSColor = NSColor(red: bgHex.r, green: bgHex.g, blue: bgHex.b, alpha: 0.95)
        layer?.backgroundColor = bgNSColor.cgColor

        let borderHex = isDark ? DoomTheme.rawDarkSteel : DoomTheme.rawLightSteel
        let borderNSColor = NSColor(red: borderHex.r, green: borderHex.g, blue: borderHex.b, alpha: 0.4)
        layer?.borderColor = borderNSColor.cgColor
        layer?.borderWidth = 1.0

        let symbolName: String
        let tintNSColor: NSColor
        let text: String

        switch state {
        case .success(let count):
            symbolName = "checkmark.circle.fill"
            let accentHex = isDark ? DoomTheme.rawDarkAccentText : DoomTheme.rawLightAccentText
            tintNSColor = NSColor(red: accentHex.r, green: accentHex.g, blue: accentHex.b, alpha: 1.0)
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            let formatted = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
            text = "Copied successfully · \(formatted) characters"

        case .noSelection:
            symbolName = "doc.on.clipboard"
            let secHex = isDark ? DoomTheme.rawDarkTextSecondary : DoomTheme.rawLightTextSecondary
            tintNSColor = NSColor(red: secHex.r, green: secHex.g, blue: secHex.b, alpha: 1.0)
            text = "No text selected"

        case .permissionDenied:
            symbolName = "lock.fill"
            let warnHex = isDark ? DoomTheme.rawDarkWarning : DoomTheme.rawLightWarning
            tintNSColor = NSColor(red: warnHex.r, green: warnHex.g, blue: warnHex.b, alpha: 1.0)
            text = "Accessibility permission needed"

        case .selectionTooLarge(let count, let limit):
            symbolName = "exclamationmark.triangle.fill"
            let errHex = isDark ? DoomTheme.rawDarkError : DoomTheme.rawLightError
            tintNSColor = NSColor(red: errHex.r, green: errHex.g, blue: errHex.b, alpha: 1.0)
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            let formattedCount = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
            let formattedLimit = formatter.string(from: NSNumber(value: limit)) ?? "\(limit)"
            text = "Selection too large (\(formattedCount) chars; limit \(formattedLimit))"

        case .unsupportedSelection(let reason):
            symbolName = "info.circle.fill"
            let secHex = isDark ? DoomTheme.rawDarkTextSecondary : DoomTheme.rawLightTextSecondary
            tintNSColor = NSColor(red: secHex.r, green: secHex.g, blue: secHex.b, alpha: 1.0)
            text = "Selection not supported: \(reason)"

        case .clipboardFailure(let reason):
            symbolName = "xmark.circle.fill"
            let errHex = isDark ? DoomTheme.rawDarkError : DoomTheme.rawLightError
            tintNSColor = NSColor(red: errHex.r, green: errHex.g, blue: errHex.b, alpha: 1.0)
            text = "Clipboard copy failed: \(reason)"

        case .idle, .acquiringSelection, .copying:
            symbolName = "doc.on.clipboard"
            let secHex = isDark ? DoomTheme.rawDarkTextSecondary : DoomTheme.rawLightTextSecondary
            tintNSColor = NSColor(red: secHex.r, green: secHex.g, blue: secHex.b, alpha: 1.0)
            text = state.statusDescription
        }

        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?.withSymbolConfiguration(symbolConfig) {
            iconView.image = image
            iconView.contentTintColor = tintNSColor
        }
        iconView.imageScaling = .scaleProportionallyDown
        iconView.translatesAutoresizingMaskIntoConstraints = true

        let primaryHex = isDark ? DoomTheme.rawDarkTextPrimary : DoomTheme.rawLightTextPrimary
        label.isEditable = false
        label.isSelectable = false
        label.isBezeled = false
        label.drawsBackground = false
        label.stringValue = text
        label.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        label.textColor = NSColor(red: primaryHex.r, green: primaryHex.g, blue: primaryHex.b, alpha: 1.0)
        label.sizeToFit()
        label.translatesAutoresizingMaskIntoConstraints = true

        addSubview(iconView)
        addSubview(label)

        let padX: CGFloat = 14.0
        let padY: CGFloat = 8.0
        let iconSize: CGFloat = 16.0
        let spacing: CGFloat = 8.0

        let labelSize = label.frame.size
        let totalHeight = max(iconSize, labelSize.height) + (padY * 2.0)
        let totalWidth = padX + iconSize + spacing + labelSize.width + padX

        frame = NSRect(x: 0, y: 0, width: totalWidth, height: totalHeight)

        let iconY = (totalHeight - iconSize) / 2.0
        iconView.frame = NSRect(x: padX, y: iconY, width: iconSize, height: iconSize)

        let labelY = (totalHeight - labelSize.height) / 2.0
        label.frame = NSRect(x: padX + iconSize + spacing, y: labelY, width: labelSize.width, height: labelSize.height)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
}

private extension NSApplication {
    func relaunch() {
        let bundleURL = Bundle.main.bundleURL
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: NSWorkspace.OpenConfiguration())
        terminate(nil)
    }
}
