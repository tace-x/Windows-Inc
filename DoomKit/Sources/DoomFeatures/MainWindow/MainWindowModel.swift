import Foundation
import SwiftUI
import DoomCore
#if canImport(WebKit)
import WebKit
#endif

public struct ProviderCardState: Identifiable, Sendable, Equatable {
    public var id: ProviderID { config.providerID }
    public var hasKey: Bool
    public var config: ProviderConfiguration
    public var availableModels: [ProviderModel]
    public var isTestingConnection: Bool
    public var connectionStatus: ProviderConnectionStatus
    public var statusMessage: String?
    public var apiKeyInput: String
    public var isReplacingKey: Bool
    public var isLoadingModels: Bool

    public init(
        config: ProviderConfiguration,
        hasKey: Bool = false,
        availableModels: [ProviderModel] = [],
        isTestingConnection: Bool = false,
        connectionStatus: ProviderConnectionStatus = .notConfigured,
        statusMessage: String? = nil,
        apiKeyInput: String = "",
        isReplacingKey: Bool = false,
        isLoadingModels: Bool = false
    ) {
        self.config = config
        self.hasKey = hasKey
        self.availableModels = availableModels
        self.isTestingConnection = isTestingConnection
        self.connectionStatus = connectionStatus
        self.statusMessage = statusMessage
        self.apiKeyInput = apiKeyInput
        self.isReplacingKey = isReplacingKey
        self.isLoadingModels = isLoadingModels
    }
}

@MainActor
@Observable
public final class MainWindowModel {
    public enum Status: Equatable, Sendable {
        case ready
        case setupNeeded
        case degraded
    }

    public struct Dependencies: Sendable {
        public let permissions: any PermissionChecking
        public let preferences: any PreferencesStoring
        public let hasAPIKeyProvider: @Sendable () async -> Bool
        public let saveAPIKeyAction: @Sendable (String) async -> Result<Void, CredentialStoreError>
        public let deleteAPIKeyAction: @Sendable () async -> Bool
        public let shortcutStatusProvider: @MainActor () -> ShortcutStatus
        public let restartAction: @MainActor () -> Void
        public let testConnectionAction: @Sendable () async -> (success: Bool, message: String)
        public let isPrivacyModeEnabledProvider: @MainActor () -> Bool
        public let setPrivacyModeAction: @MainActor (Bool) -> Void
        public let setHideLocallyFallbackAction: @MainActor (Bool) -> Void
        public let selfTestAction: @MainActor () async -> VerificationStatus

        // Multi-provider additions
        public let providerKeyStatusProvider: @Sendable (ProviderID) async -> Bool
        public let saveProviderKeyAction: @Sendable (String, ProviderID) async -> Result<Void, CredentialStoreError>
        public let deleteProviderKeyAction: @Sendable (ProviderID) async -> Bool
        public let testProviderConnectionAction: @Sendable (ProviderID) async -> (status: ProviderConnectionStatus, message: String)
        public let fetchModelsAction: @Sendable (ProviderID) async -> [ProviderModel]
        public let saveProviderConfigAction: @Sendable (ProviderConfiguration) -> Void
        public let getProviderConfigAction: @Sendable (ProviderID) -> ProviderConfiguration
        public let setActiveProviderAction: @Sendable (ProviderID) -> Void
        public let getActiveProviderAction: @Sendable () -> ProviderID
        public let saveProviderPriorityAction: @Sendable ([ProviderID]) -> Void
        public let getProviderPriorityAction: @Sendable () -> [ProviderID]
        public let saveFailoverEnabledAction: @Sendable (Bool) -> Void
        public let getFailoverEnabledAction: @Sendable () -> Bool

        // Phase 3 additions: Observability & Diagnostics
        public let fetchAnalyticsSummaryAction: @Sendable (AnalyticsTimeFilter) async -> AnalyticsSummary
        public let fetchRoutingEventsAction: @Sendable () async -> [RoutingEvent]
        public let clearAnalyticsAction: @Sendable () async -> Void
        public let runDiagnosticsAction: @Sendable () async -> DiagnosticsReport

        // Phase 4.1 additions: Workspace & Appearance
        public let setThemeAction: (@MainActor (AppTheme) -> Void)?
        public let resetLayoutAction: (@MainActor () -> Void)?

        // Phase 5 additions: Permission Control Center
        public let permissionResetManager: (any PermissionResetting)?

        // Floating panel management
        public let showFloatingPanelAction: (@MainActor () -> Void)?
        public let hideFloatingPanelAction: (@MainActor () -> Void)?
        public let isPanelVisibleProvider: (@MainActor () -> Bool)?
        public let ocrDisplaysProvider: (@MainActor () -> [OCRDisplayDescriptor])?

        public init(
            permissions: any PermissionChecking,
            preferences: any PreferencesStoring,
            hasAPIKeyProvider: @escaping @Sendable () async -> Bool,
            saveAPIKeyAction: @escaping @Sendable (String) async -> Result<Void, CredentialStoreError>,
            deleteAPIKeyAction: @escaping @Sendable () async -> Bool,
            shortcutStatusProvider: @escaping @MainActor () -> ShortcutStatus = {
                ShortcutStatus(
                    activation: .active,
                    panelToggle: .available
                )
            },
            restartAction: @escaping @MainActor () -> Void = {},
            testConnectionAction: @escaping @Sendable () async -> (success: Bool, message: String) = {
                (false, "Not configured")
            },
            isPrivacyModeEnabledProvider: @escaping @MainActor () -> Bool = { false },
            setPrivacyModeAction: @escaping @MainActor (Bool) -> Void = { _ in },
            setHideLocallyFallbackAction: @escaping @MainActor (Bool) -> Void = { _ in },
            selfTestAction: @escaping @MainActor () async -> VerificationStatus = { .notVerified },
            providerKeyStatusProvider: (@Sendable (ProviderID) async -> Bool)? = nil,
            saveProviderKeyAction: (@Sendable (String, ProviderID) async -> Result<Void, CredentialStoreError>)? = nil,
            deleteProviderKeyAction: (@Sendable (ProviderID) async -> Bool)? = nil,
            testProviderConnectionAction: (@Sendable (ProviderID) async -> (status: ProviderConnectionStatus, message: String))? = nil,
            fetchModelsAction: @escaping @Sendable (ProviderID) async -> [ProviderModel] = { _ in [] },
            saveProviderConfigAction: @escaping @Sendable (ProviderConfiguration) -> Void = { _ in },
            getProviderConfigAction: @escaping @Sendable (ProviderID) -> ProviderConfiguration = { ProviderConfiguration.defaultConfiguration(for: $0) },
            setActiveProviderAction: @escaping @Sendable (ProviderID) -> Void = { _ in },
            getActiveProviderAction: @escaping @Sendable () -> ProviderID = { .gemini },
            saveProviderPriorityAction: (@Sendable ([ProviderID]) -> Void)? = nil,
            getProviderPriorityAction: (@Sendable () -> [ProviderID])? = nil,
            saveFailoverEnabledAction: (@Sendable (Bool) -> Void)? = nil,
            getFailoverEnabledAction: (@Sendable () -> Bool)? = nil,
            fetchAnalyticsSummaryAction: (@Sendable (AnalyticsTimeFilter) async -> AnalyticsSummary)? = nil,
            fetchRoutingEventsAction: (@Sendable () async -> [RoutingEvent])? = nil,
            clearAnalyticsAction: (@Sendable () async -> Void)? = nil,
            runDiagnosticsAction: (@Sendable () async -> DiagnosticsReport)? = nil,
            setThemeAction: (@MainActor (AppTheme) -> Void)? = nil,
            resetLayoutAction: (@MainActor () -> Void)? = nil,
            permissionResetManager: (any PermissionResetting)? = nil,
            showFloatingPanelAction: (@MainActor () -> Void)? = nil,
            hideFloatingPanelAction: (@MainActor () -> Void)? = nil,
            isPanelVisibleProvider: (@MainActor () -> Bool)? = nil,
            ocrDisplaysProvider: (@MainActor () -> [OCRDisplayDescriptor])? = nil
        ) {
            self.permissions = permissions
            self.preferences = preferences
            self.hasAPIKeyProvider = hasAPIKeyProvider
            self.saveAPIKeyAction = saveAPIKeyAction
            self.deleteAPIKeyAction = deleteAPIKeyAction
            self.shortcutStatusProvider = shortcutStatusProvider
            self.restartAction = restartAction
            self.testConnectionAction = testConnectionAction
            self.isPrivacyModeEnabledProvider = isPrivacyModeEnabledProvider
            self.setPrivacyModeAction = setPrivacyModeAction
            self.setHideLocallyFallbackAction = setHideLocallyFallbackAction
            self.selfTestAction = selfTestAction
            self.setThemeAction = setThemeAction
            self.resetLayoutAction = resetLayoutAction
            self.permissionResetManager = permissionResetManager
            self.showFloatingPanelAction = showFloatingPanelAction
            self.hideFloatingPanelAction = hideFloatingPanelAction
            self.isPanelVisibleProvider = isPanelVisibleProvider
            self.ocrDisplaysProvider = ocrDisplaysProvider

            self.providerKeyStatusProvider = providerKeyStatusProvider ?? { provider in
                if provider == .gemini {
                    return await hasAPIKeyProvider()
                }
                return false
            }

            self.saveProviderKeyAction = saveProviderKeyAction ?? { key, provider in
                if provider == .gemini {
                    return await saveAPIKeyAction(key)
                }
                return .success(())
            }

            self.deleteProviderKeyAction = deleteProviderKeyAction ?? { provider in
                if provider == .gemini {
                    return await deleteAPIKeyAction()
                }
                return true
            }

            self.testProviderConnectionAction = testProviderConnectionAction ?? { provider in
                if provider == .gemini {
                    let res = await testConnectionAction()
                    return (res.success ? .connected : .networkUnavailable, res.message)
                }
                return (.notConfigured, "Not configured")
            }

            self.fetchModelsAction = fetchModelsAction
            self.saveProviderConfigAction = saveProviderConfigAction
            self.getProviderConfigAction = getProviderConfigAction
            self.setActiveProviderAction = setActiveProviderAction
            self.getActiveProviderAction = getActiveProviderAction
            self.saveProviderPriorityAction = saveProviderPriorityAction ?? { preferences.providerPriority = $0 }
            self.getProviderPriorityAction = getProviderPriorityAction ?? { preferences.providerPriority }
            self.saveFailoverEnabledAction = saveFailoverEnabledAction ?? { preferences.isFailoverEnabled = $0 }
            self.getFailoverEnabledAction = getFailoverEnabledAction ?? { preferences.isFailoverEnabled }

            self.fetchAnalyticsSummaryAction = fetchAnalyticsSummaryAction ?? { filter in
                AnalyticsSummary.compute(from: [], filter: filter)
            }
            self.fetchRoutingEventsAction = fetchRoutingEventsAction ?? { [] }
            self.clearAnalyticsAction = clearAnalyticsAction ?? {}
            self.runDiagnosticsAction = runDiagnosticsAction ?? {
                DiagnosticsReport(
                    appVersion: "1.0.0",
                    appBuild: "1",
                    bundleIdentifier: BrandIdentity.unbundledFallbackBundleID,
                    operatingSystemVersion: "macOS",
                    activeProvider: .gemini,
                    providerPriority: ProviderID.defaultPriority,
                    isFailoverEnabled: true,
                    providerHealth: [:],
                    totalRequestsTracked: 0,
                    successfulRequests: 0,
                    failedRequests: 0,
                    failoverEventsCount: 0
                )
            }
        }
    }

    public let title: String
    public let versionText: String
    public let bundleIdentifierText: String
    public let phaseNote: String

    public private(set) var status: Status = .ready
    public private(set) var statusText: String = "Ready"

    public private(set) var isAccessibilityGranted: Bool = false
    public private(set) var hasAPIKey: Bool = false
    public private(set) var isPrivacyReviewed: Bool = false

    public var apiKeyInput: String = ""
    public private(set) var apiKeyStatusMessage: String?
    public private(set) var isSavingKey: Bool = false

    public private(set) var isTestingConnection: Bool = false
    public private(set) var testConnectionResult: String?
    public private(set) var isTestConnectionSuccess: Bool = false

    public var modelInput: String = ModelID.default.rawValue
    public private(set) var modelError: String?

    public var copyFallbackEnabled: Bool = false
    public var privacyState: PrivacyProtectionState = PrivacyProtectionState()
    public var isPrivacyModeEnabled: Bool {
        get { privacyState.requested }
        set { setPrivacyMode(newValue) }
    }
    public var isPrivacySheetPresented: Bool = false
    public var isRemoveKeyAlertPresented: Bool = false
    public var providerToRemoveKey: ProviderID? = nil
    public private(set) var isSelfTesting: Bool = false

    public private(set) var shortcutStatus: ShortcutStatus

    // Multi-provider state
    public var activeProviderID: ProviderID = .gemini
    public var providerStates: [ProviderID: ProviderCardState] = [:]
    public var providerPriority: [ProviderID] = ProviderID.defaultPriority
    public var isFailoverEnabled: Bool = true

    // Workspace & Theme state
    public var panelTheme: AppTheme = .dark
    public var appTheme: AppTheme = .dark
    public var restorePanelLayout: Bool = true
    public var smartPasteMode: SmartPasteMode = .automatic
    public var isPanelVisible: Bool = false
    public var availableOCRDisplays: [OCRDisplayDescriptor] = []
    public var preferredOCRDisplayID: UInt32? = nil

    // AI Control Center Section
    public enum ControlCenterSection: String, CaseIterable, Identifiable, Sendable {
        case overview = "Overview"
        case providers = "AI Providers"
        case modelLibrary = "Model Library"
        case intelligence = "Intelligence"
        case memory = "Memory"
        case automation = "Automation"
        case diagnostics = "Diagnostics"
        case permissions = "Permissions"
        case settings = "Settings"

        // Compatibility aliases:
        case routing = "Routing"
        case performance = "Performance"
        case geminiWeb = "Gemini Web"
        case autonomous = "Autonomous"
        case workspace = "Workspace"

        public var id: String { rawValue }

        public static var sidebarSections: [ControlCenterSection] {
            [
                .overview,
                .providers,
                .modelLibrary,
                .intelligence,
                .memory,
                .automation,
                .diagnostics,
                .permissions,
                .settings
            ]
        }

        public var iconName: String {
            switch self {
            case .overview: return "house"
            case .providers: return "server.rack"
            case .modelLibrary: return "cube"
            case .intelligence, .autonomous: return "brain.head.profile"
            case .memory, .performance: return "calendar"
            case .automation: return "bolt"
            case .diagnostics: return "waveform.path.ecg"
            case .permissions: return "shield"
            case .settings, .workspace: return "gearshape"
            case .routing: return "arrow.triangle.branch"
            case .geminiWeb: return "globe"
            }
        }
    }

    // AI Control Center Observability State
    public var selectedSection: ControlCenterSection = .overview
    public var analyticsSummary: AnalyticsSummary? = nil
    public var analyticsTimeFilter: AnalyticsTimeFilter = .allTime
    public var recentRoutingEvents: [RoutingEvent] = []
    public var diagnosticsReport: DiagnosticsReport? = nil
    public var isRunningDiagnostics: Bool = false
    public var isClearAnalyticsDialogPresented: Bool = false
    public var isExportDiagnosticsSheetPresented: Bool = false
    public var exportedReportText: String = ""
    public var modelSearchText: String = ""
    public var modelProviderFilter: ProviderID? = nil

    // Permission Control Center State
    public var managedPermissions: [ManagedPermissionItem] = []
    public var isResetPermissionsDialogPresented: Bool = false
    public var permissionToReset: ManagedPermissionItem? = nil
    public var isResettingPermissions: Bool = false
    public var lastPermissionResetResult: PermissionResetResult? = nil
    public var permissionResetFeedbackMessage: String? = nil

    // UI/UX Navigation & Brand
    public var isSidebarExpanded: Bool = true
    public var isStartupSequenceActive: Bool = false

    // Gemini Web State
    public var isGeminiWebEnabled: Bool = true
    public var isClearGeminiSessionAlertPresented: Bool = false
    public var geminiSessionStatusMessage: String? = nil

    // Autonomous Intelligence State
    public var isAutonomousEnabled: Bool = true
    public var autonomousLimits: TaskPlanLimits = .default
    public var activeAutonomousTask: AutonomousTask? = nil

    private let context: AppContext
    private let dependencies: Dependencies

    public init(context: AppContext, dependencies: Dependencies) {
        self.context = context
        self.dependencies = dependencies
        self.title = context.configuration.displayName
        self.versionText = context.configuration.versionDisplayString
        self.bundleIdentifierText = context.configuration.bundleIdentifier
        self.phaseNote = "\(BrandIdentity.appName) is developed by \(BrandIdentity.developerName) as an independent macOS workspace."

        self.copyFallbackEnabled = dependencies.preferences.copyFallbackEnabled
        let initialPrivacy = dependencies.isPrivacyModeEnabledProvider()
        self.privacyState = PrivacyProtectionState(
            requested: initialPrivacy,
            windowExclusionApplied: initialPrivacy,
            sharingContext: .notSure,
            verification: .notVerified,
            hideLocallyFallbackEnabled: false
        )
        self.isPrivacyReviewed = dependencies.preferences.privacyNoticeAcknowledgedVersion >= PrivacyNoticeView.noticeVersion
        if let storedModel = dependencies.preferences.modelIDOverride {
            self.modelInput = storedModel
        } else {
            self.modelInput = ModelID.default.rawValue
        }

        self.activeProviderID = dependencies.getActiveProviderAction()
        self.providerPriority = dependencies.getProviderPriorityAction()
        self.isFailoverEnabled = dependencies.getFailoverEnabledAction()
        self.shortcutStatus = dependencies.shortcutStatusProvider()
        self.isGeminiWebEnabled = dependencies.preferences.isGeminiWebEnabled
        self.isAutonomousEnabled = dependencies.preferences.isAutonomousIntelligenceEnabled
        self.autonomousLimits = dependencies.preferences.autonomousLimits
        self.panelTheme = dependencies.preferences.panelTheme
        self.appTheme = dependencies.preferences.panelTheme
        self.restorePanelLayout = dependencies.preferences.restorePanelLayout
        self.smartPasteMode = dependencies.preferences.smartPasteMode
        self.isPanelVisible = dependencies.isPanelVisibleProvider?() ?? false
        self.preferredOCRDisplayID = dependencies.preferences.preferredOCRDisplayID
        self.refreshOCRDisplays()

        let perm = dependencies.permissions.accessibilityState()
        self.isAccessibilityGranted = (perm == .granted)

        var initialStates: [ProviderID: ProviderCardState] = [:]
        for provider in ProviderID.allCases {
            let config = dependencies.getProviderConfigAction(provider)
            initialStates[provider] = ProviderCardState(config: config)
        }
        self.providerStates = initialStates

        if context.configurationIssue != nil {
            self.status = .degraded
            self.statusText = "\(BrandIdentity.appName) is running with default settings because its app information is incomplete."
        } else {
            updateStatus()
        }
    }

    public func refresh() async {
        _ = checkAccessibilityPermission()

        self.activeProviderID = dependencies.getActiveProviderAction()
        self.providerPriority = dependencies.getProviderPriorityAction()
        self.isFailoverEnabled = dependencies.getFailoverEnabledAction()

        for provider in ProviderID.allCases {
            let hasKey: Bool
            if provider == .gemini {
                hasKey = await dependencies.hasAPIKeyProvider()
            } else {
                hasKey = await dependencies.providerKeyStatusProvider(provider)
            }

            var state = providerStates[provider] ?? ProviderCardState(config: dependencies.getProviderConfigAction(provider))
            state.hasKey = hasKey
            state.config = dependencies.getProviderConfigAction(provider)
            if !hasKey {
                state.connectionStatus = .notConfigured
            }
            self.providerStates[provider] = state
        }

        self.hasAPIKey = self.providerStates[activeProviderID]?.hasKey ?? false
        self.isPrivacyReviewed = dependencies.preferences.privacyNoticeAcknowledgedVersion >= PrivacyNoticeView.noticeVersion
        self.copyFallbackEnabled = dependencies.preferences.copyFallbackEnabled
        self.isGeminiWebEnabled = dependencies.preferences.isGeminiWebEnabled
        self.isAutonomousEnabled = dependencies.preferences.isAutonomousIntelligenceEnabled
        self.autonomousLimits = dependencies.preferences.autonomousLimits
        self.panelTheme = dependencies.preferences.panelTheme
        self.appTheme = dependencies.preferences.panelTheme
        self.restorePanelLayout = dependencies.preferences.restorePanelLayout
        self.smartPasteMode = dependencies.preferences.smartPasteMode
        self.isPanelVisible = dependencies.isPanelVisibleProvider?() ?? false
        self.preferredOCRDisplayID = dependencies.preferences.preferredOCRDisplayID
        self.refreshOCRDisplays()
        let currentPrivacy = dependencies.isPrivacyModeEnabledProvider()
        self.privacyState.requested = currentPrivacy
        self.privacyState.windowExclusionApplied = currentPrivacy
        self.shortcutStatus = dependencies.shortcutStatusProvider()

        await refreshAnalytics()
        await loadPermissions()

        updateStatus()
    }

    private func updateStatus() {
        if context.configurationIssue != nil {
            self.status = .degraded
            self.statusText = "\(BrandIdentity.appName) is running with default settings because its app information is incomplete."
            return
        }

        let keyConfigured = providerStates[activeProviderID]?.hasKey ?? hasAPIKey

        if isAccessibilityGranted && keyConfigured && isPrivacyReviewed {
            self.status = .ready
            self.statusText = "Ready"
        } else {
            self.status = .setupNeeded
            self.statusText = "Setup needed"
        }
    }

    public var isSetupComplete: Bool {
        let keyConfigured = providerStates[activeProviderID]?.hasKey ?? hasAPIKey
        return isAccessibilityGranted && keyConfigured && isPrivacyReviewed
    }

    public func requestAccessibility() {
        dependencies.permissions.requestAccessibility()
    }

    public func openAccessibilitySettings() {
        dependencies.permissions.openAccessibilitySettings()
    }

    // MARK: - Legacy Gemini Key Actions (Forward to .gemini)

    public func saveAPIKey(_ keyText: String) async {
        await saveAPIKey(keyText, for: .gemini)
    }

    public func removeAPIKey() async {
        await removeAPIKey(for: .gemini)
    }

    public func testConnection() async {
        await testConnection(for: activeProviderID)
    }

    // MARK: - Multi-Provider Actions

    public func saveAPIKey(_ keyText: String, for provider: ProviderID) async {
        let trimmed = keyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isSavingKey = true
        let result: Result<Void, CredentialStoreError>
        if provider == .gemini {
            result = await dependencies.saveAPIKeyAction(trimmed)
        } else {
            result = await dependencies.saveProviderKeyAction(trimmed, provider)
        }
        isSavingKey = false

        switch result {
        case .success:
            if var state = providerStates[provider] {
                state.hasKey = true
                state.apiKeyInput = ""
                state.isReplacingKey = false
                state.statusMessage = "Saved in Keychain"
                state.connectionStatus = .notConfigured
                providerStates[provider] = state
            }
            if provider == activeProviderID {
                self.hasAPIKey = true
                self.apiKeyInput = ""
                self.apiKeyStatusMessage = "Saved in Keychain"
            }
        case .failure(let error):
            let msg = MessageCatalog.presentation(for: error).message
            if var state = providerStates[provider] {
                state.statusMessage = msg
                providerStates[provider] = state
            }
            if provider == activeProviderID {
                self.apiKeyStatusMessage = msg
            }
        }
        updateStatus()
    }

    public func removeAPIKey(for provider: ProviderID) async {
        let success: Bool
        if provider == .gemini {
            success = await dependencies.deleteAPIKeyAction()
        } else {
            success = await dependencies.deleteProviderKeyAction(provider)
        }

        if success {
            if var state = providerStates[provider] {
                state.hasKey = false
                state.apiKeyInput = ""
                state.statusMessage = nil
                state.connectionStatus = .notConfigured
                providerStates[provider] = state
            }
            if provider == activeProviderID {
                self.hasAPIKey = false
                self.apiKeyInput = ""
                self.apiKeyStatusMessage = nil
                self.testConnectionResult = nil
            }
        }
        updateStatus()
    }

    public func testConnection(for provider: ProviderID) async {
        guard var state = providerStates[provider] else { return }
        guard state.hasKey else { return }
        guard !state.isTestingConnection else { return }

        state.isTestingConnection = true
        state.statusMessage = nil
        providerStates[provider] = state

        if provider == activeProviderID {
            isTestingConnection = true
            testConnectionResult = nil
        }

        defer {
            if var s = providerStates[provider] {
                s.isTestingConnection = false
                providerStates[provider] = s
            }
            if provider == activeProviderID {
                isTestingConnection = false
            }
        }

        let (connStatus, message) = await dependencies.testProviderConnectionAction(provider)

        if var s = providerStates[provider] {
            s.connectionStatus = connStatus
            s.statusMessage = message
            providerStates[provider] = s
        }

        if provider == activeProviderID {
            isTestConnectionSuccess = connStatus.isConnected
            testConnectionResult = message
        }
    }

    public func fetchModels(for provider: ProviderID) async {
        guard var state = providerStates[provider] else { return }
        state.isLoadingModels = true
        providerStates[provider] = state
        defer {
            if var s = providerStates[provider] {
                s.isLoadingModels = false
                providerStates[provider] = s
            }
        }

        let models = await dependencies.fetchModelsAction(provider)
        if !models.isEmpty, var s = providerStates[provider] {
            s.availableModels = models
            providerStates[provider] = s
        }
    }

    public func setSelectedModel(_ modelID: String, for provider: ProviderID) {
        guard var state = providerStates[provider] else { return }
        state.config.selectedModel = modelID
        providerStates[provider] = state
        dependencies.saveProviderConfigAction(state.config)

        if provider == .gemini {
            setModel(modelID)
        }
    }

    public func setCustomBaseURL(_ url: String, for provider: ProviderID) {
        guard var state = providerStates[provider] else { return }
        state.config.customBaseURL = url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : url
        providerStates[provider] = state
        dependencies.saveProviderConfigAction(state.config)
    }

    public func setProviderEnabled(_ enabled: Bool, for provider: ProviderID) {
        guard var state = providerStates[provider] else { return }
        if !enabled {
            // Must support a minimum of one enabled provider
            let otherEnabledCount = providerStates.values.filter { $0.id != provider && $0.config.isEnabled }.count
            if otherEnabledCount == 0 {
                return
            }
        }
        state.config.isEnabled = enabled
        providerStates[provider] = state
        dependencies.saveProviderConfigAction(state.config)
    }

    public func setFailoverEnabled(_ enabled: Bool) {
        self.isFailoverEnabled = enabled
        dependencies.saveFailoverEnabledAction(enabled)
    }

    public func moveProviderUp(_ provider: ProviderID) {
        guard let index = providerPriority.firstIndex(of: provider), index > 0 else { return }
        var list = providerPriority
        list.swapAt(index, index - 1)
        self.providerPriority = list
        dependencies.saveProviderPriorityAction(list)
    }

    public func moveProviderDown(_ provider: ProviderID) {
        guard let index = providerPriority.firstIndex(of: provider), index < providerPriority.count - 1 else { return }
        var list = providerPriority
        list.swapAt(index, index + 1)
        self.providerPriority = list
        dependencies.saveProviderPriorityAction(list)
    }

    public func moveProvider(from source: IndexSet, to destination: Int) {
        var list = providerPriority
        list.move(fromOffsets: source, toOffset: destination)
        self.providerPriority = list
        dependencies.saveProviderPriorityAction(list)
    }

    public func setActiveProvider(_ provider: ProviderID) {
        self.activeProviderID = provider
        dependencies.setActiveProviderAction(provider)
        self.hasAPIKey = providerStates[provider]?.hasKey ?? false
        updateStatus()
    }

    public func acknowledgePrivacyNotice() {
        dependencies.preferences.privacyNoticeAcknowledgedVersion = PrivacyNoticeView.noticeVersion
        self.isPrivacyReviewed = true
        self.isPrivacySheetPresented = false
        updateStatus()
    }

    public func setCopyFallback(_ enabled: Bool) {
        dependencies.preferences.copyFallbackEnabled = enabled
        self.copyFallbackEnabled = enabled
    }

    public func setPrivacyMode(_ enabled: Bool) {
        guard self.privacyState.requested != enabled else { return }
        self.privacyState.requested = enabled
        self.privacyState.windowExclusionApplied = enabled
        dependencies.setPrivacyModeAction(enabled)
    }

    public func setSharingContext(_ context: SharingContext) {
        self.privacyState.sharingContext = context
    }

    public func setHideLocallyFallback(_ enabled: Bool) {
        guard self.privacyState.hideLocallyFallbackEnabled != enabled else { return }
        self.privacyState.hideLocallyFallbackEnabled = enabled
        dependencies.setHideLocallyFallbackAction(enabled)
    }

    public func setFallbackMode(_ mode: FallbackMode) {
        self.privacyState.fallbackMode = mode
        dependencies.setHideLocallyFallbackAction(mode == .localHideWhileSharing)
    }

    public func recordUserConfirmation(method: String, osBuild: String, browserVersion: String, date: String) {
        self.privacyState.userConfirmationRecord = UserConfirmationRecord(
            method: method,
            osBuild: osBuild,
            browserVersion: browserVersion,
            date: date
        )
    }

    public func invalidateUserConfirmation() {
        self.privacyState.userConfirmationRecord = nil
    }

    public func runSelfTest() async {
        guard !isSelfTesting else { return }
        isSelfTesting = true
        defer { isSelfTesting = false }
        let result = await dependencies.selfTestAction()
        self.privacyState.verification = result
    }

    public func setModel(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = ModelID(rawValue: trimmed)
        if model.isValid {
            self.modelError = nil
            self.modelInput = trimmed
            dependencies.preferences.modelIDOverride = (trimmed == ModelID.default.rawValue) ? nil : trimmed
        } else {
            self.modelError = MessageCatalog.presentation(forInvalidModel: ()).message
        }
    }

    public func resetModel() {
        self.modelInput = ModelID.default.rawValue
        self.modelError = nil
        dependencies.preferences.modelIDOverride = nil
    }

    public func restart() {
        dependencies.restartAction()
    }

    // MARK: - AI Control Center Navigation & Actions

    public func setControlCenterSection(_ section: ControlCenterSection) {
        self.selectedSection = section
        if section == .permissions {
            Task {
                await loadPermissions()
            }
        }
    }

    public func toggleSidebar() {
        self.isSidebarExpanded.toggle()
    }

    @discardableResult
    public func checkAccessibilityPermission() -> Bool {
        let perm = dependencies.permissions.accessibilityState()
        let isGranted = (perm == .granted)
        if self.isAccessibilityGranted != isGranted {
            self.isAccessibilityGranted = isGranted
            updateStatus()
        }
        if let idx = managedPermissions.firstIndex(where: { $0.id == "accessibility" }) {
            let current = managedPermissions[idx]
            let newStatus: DetailedPermissionStatus = isGranted ? .granted : .notGranted
            if current.status != newStatus {
                managedPermissions[idx] = ManagedPermissionItem(
                    id: current.id,
                    service: current.service,
                    displayName: current.displayName,
                    whyNeeded: current.whyNeeded,
                    status: newStatus,
                    canReset: current.canReset,
                    reauthorizationGuide: current.reauthorizationGuide,
                    settingsURLString: current.settingsURLString
                )
            }
        }
        return isGranted
    }

    public func loadPermissions() async {
        let isGranted = checkAccessibilityPermission()
        if let manager = dependencies.permissionResetManager {
            var items = await manager.inspectPermissions()
            if let idx = items.firstIndex(where: { $0.id == "accessibility" }) {
                let current = items[idx]
                items[idx] = ManagedPermissionItem(
                    id: current.id,
                    service: current.service,
                    displayName: current.displayName,
                    whyNeeded: current.whyNeeded,
                    status: isGranted ? .granted : .notGranted,
                    canReset: current.canReset,
                    reauthorizationGuide: current.reauthorizationGuide,
                    settingsURLString: current.settingsURLString
                )
            }
            self.managedPermissions = items
        } else {
            let accStatus: DetailedPermissionStatus = isGranted ? .granted : .notGranted
            self.managedPermissions = [
                ManagedPermissionItem(
                    id: "accessibility",
                    service: "Accessibility",
                    displayName: "Accessibility",
                    whyNeeded: "Acquires selected text from foreground macOS applications for instant AI answers and Smart Copy shortcuts.",
                    status: accStatus,
                    canReset: true,
                    reauthorizationGuide: "Trigger selection or shortcut, then toggle \(BrandIdentity.appName) ON in System Settings > Privacy & Security > Accessibility.",
                    settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
                ),
                ManagedPermissionItem(
                    id: "screenCapture",
                    service: "ScreenCapture",
                    displayName: "Screen Recording",
                    whyNeeded: "Captures selected screen regions for OCR to clipboard (Control+M) and detects active screen sharing for display privacy.",
                    status: .statusUnavailable,
                    canReset: true,
                    reauthorizationGuide: "Toggle \(BrandIdentity.appName) ON in System Settings > Privacy & Security > Screen & System Audio Recording.",
                    settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
                ),
                ManagedPermissionItem(
                    id: "inputMonitoring",
                    service: "ListenEvent",
                    displayName: "Input Monitoring",
                    whyNeeded: "Permits global keyboard chord and shortcut observation (fn + Control + Option, Control+Shift+B, Control+M, Command+C/V) when running in background.",
                    status: .requiresUserAction,
                    canReset: true,
                    reauthorizationGuide: "If global shortcuts are unresponsive, verify \(BrandIdentity.appName) is listed in System Settings > Privacy & Security > Input Monitoring.",
                    settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
                ),
                ManagedPermissionItem(
                    id: "automation",
                    service: "AppleEvents",
                    displayName: "Automation (Apple Events)",
                    whyNeeded: "Allows autonomous intelligence tasks to communicate with scriptable macOS applications when requested.",
                    status: .notDetermined,
                    canReset: true,
                    reauthorizationGuide: "Click Allow on macOS authorization dialogs during automated multi-application actions.",
                    settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
                )
            ]
        }
        updateStatus()
    }

    public func resetSinglePermission(_ item: ManagedPermissionItem) async {
        guard !isResettingPermissions else { return }
        isResettingPermissions = true
        defer { isResettingPermissions = false }

        if let manager = dependencies.permissionResetManager {
            let result = await manager.resetPermission(service: item.service)
            self.lastPermissionResetResult = result
            if result.isSuccess {
                self.permissionResetFeedbackMessage = "PERMISSIONS RESET INITIATED · \(item.displayName) reset completed. Relaunch \(BrandIdentity.appName) or trigger the feature to reauthorize."
            } else {
                self.permissionResetFeedbackMessage = "RESET FAILED: \(result.output)"
            }
        } else {
            self.lastPermissionResetResult = PermissionResetResult(
                service: item.service,
                exitCode: -1,
                output: "Permission reset manager unavailable",
                isSuccess: false
            )
            self.permissionResetFeedbackMessage = "Permission reset manager unavailable in current context."
        }
        await loadPermissions()
    }

    public func resetAllPermissions() async {
        guard !isResettingPermissions else { return }
        isResettingPermissions = true
        defer { isResettingPermissions = false }

        if let manager = dependencies.permissionResetManager {
            let result = await manager.resetAllPermissions()
            self.lastPermissionResetResult = result
            if result.isSuccess {
                self.permissionResetFeedbackMessage = "PERMISSIONS RESET INITIATED · All \(BrandIdentity.appName) permissions reset. Relaunch \(BrandIdentity.appName) or trigger features to reauthorize."
            } else {
                self.permissionResetFeedbackMessage = "RESET FAILED: \(result.output)"
            }
        } else {
            self.lastPermissionResetResult = PermissionResetResult(
                service: "All",
                exitCode: -1,
                output: "Permission reset manager unavailable",
                isSuccess: false
            )
            self.permissionResetFeedbackMessage = "Permission reset manager unavailable in current context."
        }
        await loadPermissions()
    }

    public func openPermissionSettings(urlString: String?) {
        #if canImport(AppKit)
        if !isAccessibilityGranted {
            dependencies.permissions.requestAccessibility()
        }
        if let str = urlString, let url = URL(string: str) {
            NSWorkspace.shared.open(url)
        } else {
            dependencies.permissions.openAccessibilitySettings()
        }
        #endif
    }

    public func setAnalyticsTimeFilter(_ filter: AnalyticsTimeFilter) async {
        self.analyticsTimeFilter = filter
        await refreshAnalytics()
    }

    public func refreshAnalytics() async {
        self.analyticsSummary = await dependencies.fetchAnalyticsSummaryAction(analyticsTimeFilter)
        self.recentRoutingEvents = await dependencies.fetchRoutingEventsAction()
    }

    public func clearAnalytics() async {
        await dependencies.clearAnalyticsAction()
        await refreshAnalytics()
    }

    public func runDiagnostics() async {
        guard !isRunningDiagnostics else { return }
        isRunningDiagnostics = true
        defer { isRunningDiagnostics = false }
        let report = await dependencies.runDiagnosticsAction()
        self.diagnosticsReport = report
        self.exportedReportText = report.formattedPlainText()
    }

    public func prepareExportDiagnostics() {
        if let report = diagnosticsReport {
            self.exportedReportText = report.formattedPlainText()
        }
        self.isExportDiagnosticsSheetPresented = true
    }

    public func selectModel(_ modelID: String, for providerID: ProviderID) {
        setSelectedModel(modelID, for: providerID)
    }

    public var allAvailableModels: [(providerID: ProviderID, model: ProviderModel)] {
        var result: [(providerID: ProviderID, model: ProviderModel)] = []
        for id in ProviderID.allCases {
            if let state = providerStates[id] {
                for model in state.availableModels {
                    result.append((providerID: id, model: model))
                }
            }
        }
        return result
    }

    public var filteredModels: [(providerID: ProviderID, model: ProviderModel)] {
        allAvailableModels.filter { item in
            if let filter = modelProviderFilter, item.providerID != filter {
                return false
            }
            if !modelSearchText.isEmpty {
                let query = modelSearchText.lowercased()
                let matchesName = item.model.displayName.lowercased().contains(query)
                let matchesID = item.model.id.lowercased().contains(query)
                let matchesCap = item.model.capabilities?.contains(where: { $0.lowercased().contains(query) }) ?? false
                return matchesName || matchesID || matchesCap
            }
            return true
        }
    }

    public func setGeminiWebEnabled(_ enabled: Bool) {
        self.isGeminiWebEnabled = enabled
        dependencies.preferences.isGeminiWebEnabled = enabled
    }

    public func setAutonomousEnabled(_ enabled: Bool) {
        self.isAutonomousEnabled = enabled
        dependencies.preferences.isAutonomousIntelligenceEnabled = enabled
    }

    public func setPanelTheme(_ theme: AppTheme) {
        self.panelTheme = theme
        self.appTheme = theme
        dependencies.preferences.panelTheme = theme
        dependencies.preferences.appTheme = theme
        dependencies.setThemeAction?(theme)
    }

    public func setAppTheme(_ theme: AppTheme) {
        setPanelTheme(theme)
    }

    public func setTheme(_ theme: AppTheme) {
        setPanelTheme(theme)
    }

    public func setRestorePanelLayout(_ restore: Bool) {
        self.restorePanelLayout = restore
        dependencies.preferences.restorePanelLayout = restore
    }

    public func setSmartPasteMode(_ mode: SmartPasteMode) {
        self.smartPasteMode = mode
        dependencies.preferences.smartPasteMode = mode
    }

    public func refreshOCRDisplays() {
        guard let provider = dependencies.ocrDisplaysProvider else {
            self.availableOCRDisplays = []
            return
        }
        let displays = provider()
        self.availableOCRDisplays = displays
        if let preferredID = self.preferredOCRDisplayID,
           !displays.contains(where: { $0.displayID == preferredID }) {
            self.preferredOCRDisplayID = nil
            dependencies.preferences.preferredOCRDisplayID = nil
        }
    }

    public func setPreferredOCRDisplay(_ displayID: UInt32?) {
        self.preferredOCRDisplayID = displayID
        dependencies.preferences.preferredOCRDisplayID = displayID
    }

    public func resetPanelLayout() {
        dependencies.resetLayoutAction?()
        dependencies.preferences.lastPanelOrigin = nil
        dependencies.preferences.lastPanelSize = nil
        dependencies.preferences.lastDoomPanelSize = nil
        dependencies.preferences.lastGeminiPanelSize = nil
    }

    public func resetLayout() {
        resetPanelLayout()
    }

    public func closeFloatingPanel() {
        dependencies.hideFloatingPanelAction?()
        self.isPanelVisible = false
    }

    public func reopenFloatingPanel() {
        dependencies.showFloatingPanelAction?()
        self.isPanelVisible = true
    }

    public func toggleFloatingPanel() {
        if isPanelVisible {
            closeFloatingPanel()
        } else {
            reopenFloatingPanel()
        }
    }

    public func updateAutonomousLimits(_ limits: TaskPlanLimits) {
        self.autonomousLimits = limits
        dependencies.preferences.autonomousLimits = limits
    }

    public func clearGeminiSession() async {
        #if canImport(WebKit)
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await store.removeData(ofTypes: types, modifiedSince: .distantPast)
        self.geminiSessionStatusMessage = "Gemini Web session cookies and cached data cleared."
        #endif
    }
}
