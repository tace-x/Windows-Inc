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
    private let panelThemeKey = "panelTheme"
    private let restorePanelLayoutKey = "restorePanelLayout"
    private let lastPanelOriginKey = "lastPanelOrigin"
    private let lastSharedPanelSizeKey = "lastSharedPanelSize"
    private let lastDoomPanelSizeKey = "lastDoomPanelSize"
    private let lastGeminiPanelSizeKey = "lastGeminiPanelSize"
    private let panelOpacityKey = "panelOpacity"
    private let smartPasteModeKey = "smartPasteMode"
    private let preferredOCRDisplayIDKey = "preferredOCRDisplayID"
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

    var panelTheme: AppTheme {
        get {
            guard let raw = UserDefaults.standard.string(forKey: panelThemeKey),
                  let theme = AppTheme(rawValue: raw) else {
                return .dark
            }
            return theme
        }
        nonmutating set {
            UserDefaults.standard.set(newValue.rawValue, forKey: panelThemeKey)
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

    var panelOpacity: Double {
        get {
            if UserDefaults.standard.object(forKey: panelOpacityKey) == nil {
                return 1.0
            }
            let val = UserDefaults.standard.double(forKey: panelOpacityKey)
            return min(max(val, 0.00), 1.00)
        }
        nonmutating set {
            let clamped = min(max(newValue, 0.00), 1.00)
            UserDefaults.standard.set(clamped, forKey: panelOpacityKey)
        }
    }

    var smartPasteMode: SmartPasteMode {
        get {
            guard let raw = UserDefaults.standard.string(forKey: smartPasteModeKey),
                  let mode = SmartPasteMode(rawValue: raw) else {
                return .automatic
            }
            return mode
        }
        nonmutating set {
            UserDefaults.standard.set(newValue.rawValue, forKey: smartPasteModeKey)
        }
    }

    var preferredOCRDisplayID: UInt32? {
        get {
            guard let num = UserDefaults.standard.object(forKey: preferredOCRDisplayIDKey) as? NSNumber else {
                return nil
            }
            return num.uint32Value
        }
        nonmutating set {
            if let value = newValue {
                UserDefaults.standard.set(NSNumber(value: value), forKey: preferredOCRDisplayIDKey)
            } else {
                UserDefaults.standard.removeObject(forKey: preferredOCRDisplayIDKey)
            }
        }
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
    let shortcutMonitor: ShortcutManager
    let permissionChecker: SystemPermissionChecker
    let textAcquirer: any TextAcquiring
    let preferences: any PreferencesStoring
    let credentialStore: any CredentialStoring
    let geminiClient: any AIResponding
    let masterCopyEngine: MasterCopyEngine
    let clipboardOperationsCoordinator: ClipboardOperationsCoordinator
    let autoKeyboardService: GlobalKeyboardEventService
    let autoTypingCoordinator: AutoTypingCoordinator
    let ocrManager: OCRManager

    @ObservationIgnored var openWindowAction: (() -> Void)?
    @ObservationIgnored private var lastPanelToggleInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let panelToggleDebounceDuration: Duration = .milliseconds(250)
    @ObservationIgnored private var lastActivationInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let activationDebounceDuration: Duration = .milliseconds(250)
    @ObservationIgnored private var lastOCRInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let ocrDebounceDuration: Duration = .milliseconds(300)
    @ObservationIgnored private var lastAutoToggleInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let autoToggleDebounceDuration: Duration = .milliseconds(250)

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

        // Preserve preferences, panel layout, provider configs, and analytics from legacy identity once
        if !loadedContext.launchOptions.isSmokeTest {
            LegacyIdentityMigrator.migrateUserDefaultsIfNeeded()
        }

        let prefs = AppPreferences()
        self.preferences = prefs
        let perms = SystemPermissionChecker()
        self.permissionChecker = perms
        let acquirer = SystemTextAcquirer(
            permissions: perms,
            ownBundleIdentifier: loadedContext.configuration.bundleIdentifier
        )
        self.textAcquirer = acquirer

        let monitor = SystemShortcutMonitor(
            permissions: perms,
            pasteboardChangeCountProvider: {
                NSPasteboard.general.changeCount
            }
        )
        let shortcutManager = ShortcutManager(monitor: monitor)
        self.shortcutMonitor = shortcutManager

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

        let clipboardOps = ClipboardOperationsCoordinator(
            textAcquirer: acquirer,
            permissions: perms,
            pasteboard: SystemPasteboardProvider(),
            ownBundleIdentifier: loadedContext.configuration.bundleIdentifier,
            ownProcessIdentifier: ProcessInfo.processInfo.processIdentifier,
            frontmostAppProvider: {
                NSWorkspace.shared.frontmostApplication.map {
                    ($0.processIdentifier, $0.bundleIdentifier, $0.localizedName)
                }
            }
        )
        self.clipboardOperationsCoordinator = clipboardOps

        let keyboardService = GlobalKeyboardEventService(
            permissions: perms,
            ownProcessIdentifier: ProcessInfo.processInfo.processIdentifier,
            ownBundleIdentifier: loadedContext.configuration.bundleIdentifier
        )
        self.autoKeyboardService = keyboardService
        let coordinator = AutoTypingCoordinator(keyboardService: keyboardService)
        self.autoTypingCoordinator = coordinator

        let ocrPermManager = OCRPermissionManager()
        let ocrCapture = ScreenDisplayCapture()
        let ocrProcessor = VisionOCRProcessor()
        let ocrClipboard = OCRClipboardService(pasteboard: SystemPasteboardProvider())
        let ocrMgr = OCRManager(
            permissionManager: ocrPermManager,
            displayCapture: ocrCapture,
            ocrProcessor: ocrProcessor,
            clipboardService: ocrClipboard,
            preferredDisplayIDProvider: { [prefs] in
                prefs.preferredOCRDisplayID
            }
        )
        self.ocrManager = ocrMgr
        let controller = PanelController(assistant: assistant, autoTypingCoordinator: coordinator)
        monitor.isFloatingPanelKeyProvider = { [weak controller] in
            controller?.isFloatingPanelKey ?? false
        }
        controller.activeMode = prefs.activePanelMode
        controller.currentTheme = prefs.panelTheme
        controller.panelOpacity = prefs.panelOpacity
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
        controller.onOpenURLHandler = { url in
            let scheme = url.scheme?.lowercased()
            guard scheme == "https" || scheme == "http" else { return }
            NSWorkspace.shared.open(url)
        }
        controller.onOpenInSafariHandler = { [weak controller] in
            let url = controller?.activeWebProviderURL ?? GeminiWebController.geminiURL
            NSWorkspace.shared.open(url)
        }
        controller.onOpacityChangedHandler = { [prefs] newOpacity in
            prefs.panelOpacity = newOpacity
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
            shortcutStatusProvider: { [weak shortcutManager] in
                shortcutManager?.status ?? ShortcutStatus(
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
            },
            permissionResetManager: PermissionResetManager(
                bundleID: loadedContext.configuration.bundleIdentifier,
                permissionChecker: perms
            ),
            showFloatingPanelAction: { [weak controller] in
                controller?.show(deliberateUserAction: true)
            },
            hideFloatingPanelAction: { [weak controller] in
                controller?.hide()
            },
            isPanelVisibleProvider: { [weak controller] in
                controller?.isVisible ?? false
            },
            ocrDisplaysProvider: { [weak ocrMgr] in
                ocrMgr?.availableDisplays() ?? []
            }
        )

        self.mainWindowModel = MainWindowModel(context: loadedContext, dependencies: dependencies)

        super.init()

        shortcutManager.onAutoToggleImmediate = { [weak self] in
            self?.handleAutoToggle()
        }

        coordinator.onActiveExecutionChanged = { [weak self] isActive in
            MainActor.assumeIsolated {
                self?.updateAutoModeActivityAssertion(isActive: isActive)
            }
        }

        controller.onLocalPasteValidationHandler = { [weak self, weak controller] expectation in
            guard let self = self else {
                return expectation == .plainTextOnly ? .nativePlainText : .nativeRichOrDefault
            }
            let directive = self.clipboardOperationsCoordinator.prepareLocalSmartPaste(
                for: expectation,
                mode: self.preferences.smartPasteMode
            )
            if case .reject(let suitability) = directive {
                self.presentPasteSuitabilityFailureIfNeeded(suitability, controller: controller, announceOnlyWhenVisible: false)
            }
            return directive
        }

        controller.onThemeChangedHandler = { [prefs, weak self] newTheme in
            prefs.panelTheme = newTheme
            self?.mainWindowModel.panelTheme = newTheme
            // STRICT THEME ISOLATION:
            // Do NOT change self?.nativeMainWindow?.appearance!
            // The main window stays permanently dark.
        }

        controller.onOpenSettingsHandler = { [weak self] in
            guard let self = self else { return }
            if case .failed(let failure) = self.assistantController.phase, failure.presentation.id == "E-ACC-01" {
                self.mainWindowModel.setControlCenterSection(.permissions)
            } else if self.panelController.statusNotice?.message.contains("Accessibility") == true {
                self.mainWindowModel.setControlCenterSection(.permissions)
            }
            self.openMainWindow()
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
        controller.onVisibilityChangedHandler = { [weak self] isVisible in
            self?.mainWindowModel.isPanelVisible = isVisible
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        lifecycleLogger.info("Application did finish launching")

        shortcutMonitor.start()
        mainWindowModel.refreshOCRDisplays()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.mainWindowModel.refreshOCRDisplays()
            }
        }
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
                    FileHandle.standardOutput.write(Data("\(BrandIdentity.smokeTestMarker)\n".utf8))
                    NSApp.terminate(nil)
                } else {
                    FileHandle.standardError.write(Data("WINDOW_SMOKE_FAIL: No visible window\n".utf8))
                    exit(EXIT_FAILURE)
                }
            }
        } else {
            if !mainWindowModel.isSetupComplete {
                // LIFE-01: First launch or setup needed opens the main window
                openMainWindow()
            }
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                let (migrated, _) = await LegacyIdentityMigrator.migrateKeychainCredentialsIfNeeded(
                    targetService: self.context.configuration.bundleIdentifier
                )
                if !migrated.isEmpty {
                    await self.mainWindowModel.refresh()
                }
            }
        }
    }

    private func runDiagnoseRoutine() async {
        let stdout = FileHandle.standardOutput
        let writeLine = { (str: String) in
            stdout.write(Data((str + "\n").utf8))
        }
        writeLine("=== WINDOWS INC GEMINI DIAGNOSTICS ===")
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
        case .ocrCapture:
            lifecycleLogger.notice("Shortcut event received: ocrCapture")
            handleOCRCapture()
        case .toggleAuto:
            lifecycleLogger.notice("Shortcut event received: toggleAuto")
            handleAutoToggle()
        case .masterCopy, .geminiHandoff:
            lifecycleLogger.notice("Shortcut event received: masterCopy")
            handleMasterCopy()
        case .copyShortcut(let initialChangeCount, let isOwnApplication):
            handleCommandCopyShortcut(initialChangeCount: initialChangeCount, isOwnApplication: isOwnApplication)
        case .pasteShortcut(let isOwnApplication):
            handleCommandPasteShortcut(isOwnApplication: isOwnApplication)
        }
    }

    private func handleCommandCopyShortcut(initialChangeCount: Int?, isOwnApplication: Bool) {
        Task { @MainActor in
            let outcome = await self.clipboardOperationsCoordinator.handleCopyShortcut(
                initialChangeCount: initialChangeCount,
                isLocalOwnApp: isOwnApplication
            )

            switch outcome {
            case .copiedByTargetApp(let count):
                self.panelController.dismissStatusNotice()
                if let count = count {
                    let formatted = NumberFormatter.localizedString(from: NSNumber(value: count), number: .decimal)
                    self.postAccessibilityNotification("Copied \(formatted) characters")
                } else {
                    self.postAccessibilityNotification("Copied to clipboard")
                }

            case .copiedViaAccessibility(let count, let preservedFormatting):
                let formatted = NumberFormatter.localizedString(from: NSNumber(value: count), number: .decimal)
                let suffix = preservedFormatting ? " (formatting preserved)" : ""
                self.showNonDisruptiveNotice(
                    PanelStatusNotice(message: "Copied \(formatted) characters\(suffix)", style: .info),
                    on: self.panelController,
                    onlyWhenVisible: true,
                    autoDismissAfter: .seconds(2)
                )
                self.postAccessibilityNotification("Copied \(formatted) characters")

            case .emptyOrBlocked(let reason, _):
                self.showNonDisruptiveNotice(
                    PanelStatusNotice(message: reason, style: .info),
                    on: self.panelController,
                    onlyWhenVisible: true,
                    autoDismissAfter: .seconds(3)
                )
                self.postAccessibilityNotification(reason)

            case .selectionTooLarge(let count, let limit):
                let formattedCount = NumberFormatter.localizedString(from: NSNumber(value: count), number: .decimal)
                let formattedLimit = NumberFormatter.localizedString(from: NSNumber(value: limit), number: .decimal)
                self.showNonDisruptiveNotice(
                    PanelStatusNotice(
                        message: "Selection too large (\(formattedCount) chars; limit \(formattedLimit))",
                        style: .error
                    ),
                    on: self.panelController,
                    onlyWhenVisible: true
                )
                self.postAccessibilityNotification("Selection too large")

            case .permissionDenied:
                self.mainWindowModel.checkAccessibilityPermission()
                self.showNonDisruptiveNotice(
                    PanelStatusNotice(
                        message: "Accessibility permission needed for Smart Copy",
                        style: .warning,
                        actionTitle: "Settings"
                    ),
                    on: self.panelController,
                    onlyWhenVisible: true
                )
                self.postAccessibilityNotification("Accessibility permission needed")

            case .secureField:
                self.showNonDisruptiveNotice(
                    PanelStatusNotice(
                        message: "Cannot copy from password or secure field",
                        style: .warning
                    ),
                    on: self.panelController,
                    onlyWhenVisible: true
                )
                self.postAccessibilityNotification("Cannot copy from secure field")
            }
        }
    }

    private func showNonDisruptiveNotice(
        _ notice: PanelStatusNotice,
        on controller: PanelController?,
        onlyWhenVisible: Bool,
        autoDismissAfter: Duration? = nil
    ) {
        guard !onlyWhenVisible || (controller?.isVisible == true) else { return }
        controller?.showStatusNotice(notice, showPanelIfHidden: false, autoDismissAfter: autoDismissAfter)
    }

    private func presentPasteSuitabilityFailureIfNeeded(
        _ suitability: PasteTargetSuitability,
        controller: PanelController?,
        announceOnlyWhenVisible: Bool
    ) {
        switch suitability {
        case .suitable:
            return
        case .emptyClipboard:
            showNonDisruptiveNotice(
                PanelStatusNotice(message: "Clipboard is empty — nothing to paste", style: .info),
                on: controller,
                onlyWhenVisible: announceOnlyWhenVisible,
                autoDismissAfter: .seconds(3)
            )
            postAccessibilityNotification("Clipboard is empty")
        case .unsupportedContentForPlainTextInput:
            showNonDisruptiveNotice(
                PanelStatusNotice(message: "Clipboard does not contain plain text for this input", style: .warning),
                on: controller,
                onlyWhenVisible: announceOnlyWhenVisible
            )
            postAccessibilityNotification("Clipboard content not suitable for plain text input")
        case .noEditableInput:
            showNonDisruptiveNotice(
                PanelStatusNotice(message: "No editable input is focused for paste", style: .info),
                on: controller,
                onlyWhenVisible: announceOnlyWhenVisible
            )
            postAccessibilityNotification("No editable input focused")
        case .blockedOrRejected(let reason):
            showNonDisruptiveNotice(
                PanelStatusNotice(message: reason, style: .warning),
                on: controller,
                onlyWhenVisible: announceOnlyWhenVisible
            )
            postAccessibilityNotification(reason)
        }
    }

    private func handleCommandPasteShortcut(isOwnApplication: Bool) {
        if isOwnApplication {
            let expectation = panelController.currentPasteExpectation
            let directive = clipboardOperationsCoordinator.prepareLocalSmartPaste(
                for: expectation,
                mode: preferences.smartPasteMode
            )
            if directive.isPermitted {
                postAccessibilityNotification("Pasted from clipboard")
            }
            return
        }

        Task { @MainActor in
            let outcome = await self.clipboardOperationsCoordinator.handlePasteShortcut(
                isLocalOwnApp: false,
                targetExpectation: .externalFocusedElement
            )

            switch outcome {
            case .completed:
                self.postAccessibilityNotification("Pasted from clipboard")
            case .emptyClipboard:
                self.presentPasteSuitabilityFailureIfNeeded(
                    .emptyClipboard,
                    controller: self.panelController,
                    announceOnlyWhenVisible: true
                )
            case .unsuitableContent:
                self.presentPasteSuitabilityFailureIfNeeded(
                    .unsupportedContentForPlainTextInput,
                    controller: self.panelController,
                    announceOnlyWhenVisible: true
                )
            case .blockedOrReadOnly(let reason):
                self.presentPasteSuitabilityFailureIfNeeded(
                    .blockedOrRejected(reason: reason),
                    controller: self.panelController,
                    announceOnlyWhenVisible: true
                )
            }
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
            self.mainWindowModel.checkAccessibilityPermission()
            let result = await self.masterCopyEngine.execute(
                copyFallbackEnabled: self.preferences.copyFallbackEnabled
            )
            self.lifecycleLogger.notice("Master copy completed with state: \(result.statusDescription, privacy: .public)")

            switch result {
            case .success(let count):
                self.mainWindowModel.checkAccessibilityPermission()
                self.panelController.dismissStatusNotice()
                let formatter = NumberFormatter()
                formatter.numberStyle = .decimal
                let formatted = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
                self.postAccessibilityNotification("Copied \(formatted) characters")

            case .noSelection:
                self.panelController.showStatusNotice(
                    PanelStatusNotice(message: "No text selected to copy", style: .info)
                )
                self.postAccessibilityNotification("No text selected")

            case .permissionDenied:
                self.mainWindowModel.checkAccessibilityPermission()
                self.panelController.showStatusNotice(
                    PanelStatusNotice(
                        message: "Accessibility permission needed to copy text",
                        style: .warning,
                        actionTitle: "Settings"
                    )
                )
                self.postAccessibilityNotification("Accessibility permission needed")

            case .selectionTooLarge(let count, let limit):
                let formatter = NumberFormatter()
                formatter.numberStyle = .decimal
                let formattedCount = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
                let formattedLimit = formatter.string(from: NSNumber(value: limit)) ?? "\(limit)"
                self.panelController.showStatusNotice(
                    PanelStatusNotice(
                        message: "Selection too large (\(formattedCount) chars; limit \(formattedLimit))",
                        style: .error
                    )
                )
                self.postAccessibilityNotification("Selection too large")

            case .clipboardFailure(let reason):
                self.panelController.showStatusNotice(
                    PanelStatusNotice(
                        message: "Clipboard copy failed: \(reason)",
                        style: .error
                    )
                )
                self.postAccessibilityNotification("Clipboard copy failed")

            case .unsupportedSelection(let reason):
                self.panelController.showStatusNotice(
                    PanelStatusNotice(
                        message: "Selection not supported: \(reason)",
                        style: .warning
                    )
                )
                self.postAccessibilityNotification("Selection not supported")

            case .idle, .acquiringSelection, .copying:
                break
            }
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
        // UI-21: Closing main window keeps Windows Inc running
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
        autoTypingCoordinator.refreshPermissions()
        mainWindowModel.refreshOCRDisplays()
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            await self.mainWindowModel.refresh()
            if self.mainWindowModel.isAccessibilityGranted {
                if self.panelController.statusNotice?.message.contains("Accessibility") == true {
                    self.panelController.dismissStatusNotice()
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        autoTypingCoordinator.handleApplicationWillTerminate()
        shortcutMonitor.stop()
        lifecycleLogger.info("Application will terminate")
    }

    @ObservationIgnored private var nativeMainWindow: NSWindow?
    @ObservationIgnored private var autoModeActivityAssertion: NSObjectProtocol?

    private func updateAutoModeActivityAssertion(isActive: Bool) {
        if isActive {
            if autoModeActivityAssertion == nil {
                autoModeActivityAssertion = ProcessInfo.processInfo.beginActivity(
                    options: [.userInitiated, .latencyCritical],
                    reason: "\(BrandIdentity.appName) AUTO active keyboard replacement"
                )
                lifecycleLogger.notice("Acquired AUTO process activity assertion")
            }
        } else if let token = autoModeActivityAssertion {
            ProcessInfo.processInfo.endActivity(token)
            autoModeActivityAssertion = nil
            lifecycleLogger.notice("Released AUTO process activity assertion")
        }
    }

    func openMainWindow() {
        NSApp.activate()
        Task { @MainActor [weak self] in
            await self?.mainWindowModel.refresh()
        }
        if let window = NSApp.windows.first(where: { ($0.title == BrandIdentity.appName || $0.identifier?.rawValue == "main") && !($0 is DoomPanel) }) {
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
        window.title = "\(BrandIdentity.appName) — AI Control Center"
        window.identifier = NSUserInterfaceItemIdentifier("main")
        window.minSize = NSSize(width: 640, height: 560)
        window.maxSize = NSSize(width: 1000, height: CGFloat.greatestFiniteMagnitude)
        window.center()
        window.isReleasedWhenClosed = false
        // STRICT THEME ISOLATION: Main window is permanently darkAqua
        window.appearance = NSAppearance(named: .darkAqua)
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

    func handleOCRCapture() {
        let now = ContinuousClock.now
        guard now - lastOCRInstant >= ocrDebounceDuration else {
            lifecycleLogger.notice("Ignoring duplicate OCR capture trigger within debounce window")
            return
        }
        guard !ocrManager.isExecuting else {
            lifecycleLogger.notice("Ignoring OCR capture trigger while OCR is already executing")
            return
        }
        lastOCRInstant = now

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            _ = await self.ocrManager.execute()
            await self.mainWindowModel.loadPermissions()
        }
    }

    func handleAutoToggle() {
        let now = ContinuousClock.now
        guard now - lastAutoToggleInstant >= autoToggleDebounceDuration else {
            lifecycleLogger.notice("Ignoring duplicate AUTO toggle trigger within debounce window")
            return
        }
        lastAutoToggleInstant = now
        autoTypingCoordinator.toggleViaShortcut()
    }

    func resetPanelOpacity() {
        panelController.resetOpacity()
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

private extension NSApplication {
    func relaunch() {
        let bundleURL = Bundle.main.bundleURL
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: NSWorkspace.OpenConfiguration())
        terminate(nil)
    }
}
