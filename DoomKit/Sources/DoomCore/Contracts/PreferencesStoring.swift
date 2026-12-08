import Foundation

public protocol PreferencesStoring: Sendable {
    var privacyNoticeAcknowledgedVersion: Int { get nonmutating set }
    var copyFallbackEnabled: Bool { get nonmutating set }
    var modelIDOverride: String? { get nonmutating set }
    var activeProviderID: ProviderID { get nonmutating set }
    var providerPriority: [ProviderID] { get nonmutating set }
    var isFailoverEnabled: Bool { get nonmutating set }
    var activePanelMode: PanelMode { get nonmutating set }
    var isGeminiWebEnabled: Bool { get nonmutating set }
    var isAutonomousIntelligenceEnabled: Bool { get nonmutating set }
    var autonomousLimits: TaskPlanLimits { get nonmutating set }
    var appTheme: AppTheme { get nonmutating set }
    var panelTheme: AppTheme { get nonmutating set }
    var restorePanelLayout: Bool { get nonmutating set }
    var lastPanelOrigin: PanelPoint? { get nonmutating set }
    var lastPanelSize: PanelSize? { get nonmutating set }
    var lastDoomPanelSize: PanelSize? { get nonmutating set }
    var lastGeminiPanelSize: PanelSize? { get nonmutating set }
    var panelOpacity: Double { get nonmutating set }
    var smartPasteMode: SmartPasteMode { get nonmutating set }
    var preferredOCRDisplayID: UInt32? { get nonmutating set }
    func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration
    func saveProviderConfiguration(_ configuration: ProviderConfiguration)
}

extension PreferencesStoring {
    public var activeProviderID: ProviderID {
        get { .gemini }
        nonmutating set {}
    }

    public var providerPriority: [ProviderID] {
        get { ProviderID.defaultPriority }
        nonmutating set {}
    }

    public var isFailoverEnabled: Bool {
        get { true }
        nonmutating set {}
    }

    public var activePanelMode: PanelMode {
        get { .doom }
        nonmutating set {}
    }

    public var isGeminiWebEnabled: Bool {
        get { true }
        nonmutating set {}
    }

    public var isAutonomousIntelligenceEnabled: Bool {
        get { true }
        nonmutating set {}
    }

    public var autonomousLimits: TaskPlanLimits {
        get { .default }
        nonmutating set {}
    }

    public var appTheme: AppTheme {
        get { .dark }
        nonmutating set {}
    }

    public var panelTheme: AppTheme {
        get { appTheme }
        nonmutating set { appTheme = newValue }
    }

    public var restorePanelLayout: Bool {
        get { true }
        nonmutating set {}
    }

    public var lastPanelOrigin: PanelPoint? {
        get { nil }
        nonmutating set {}
    }

    public var lastPanelSize: PanelSize? {
        get { nil }
        nonmutating set {}
    }

    public var lastDoomPanelSize: PanelSize? {
        get { nil }
        nonmutating set {}
    }

    public var lastGeminiPanelSize: PanelSize? {
        get { nil }
        nonmutating set {}
    }

    public var panelOpacity: Double {
        get { 1.0 }
        nonmutating set {}
    }

    public var smartPasteMode: SmartPasteMode {
        get { .automatic }
        nonmutating set {}
    }

    public var preferredOCRDisplayID: UInt32? {
        get { nil }
        nonmutating set {}
    }

    public func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        ProviderConfiguration.defaultConfiguration(for: providerID)
    }

    public func saveProviderConfiguration(_ configuration: ProviderConfiguration) {}
}
