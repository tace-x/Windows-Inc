import Foundation

public protocol PreferencesStoring: Sendable {
    var privacyNoticeAcknowledgedVersion: Int { get nonmutating set }
    var copyFallbackEnabled: Bool { get nonmutating set }
    var modelIDOverride: String? { get nonmutating set }
    var activeProviderID: ProviderID { get nonmutating set }
    var providerPriority: [ProviderID] { get nonmutating set }
    var isFailoverEnabled: Bool { get nonmutating set }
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

    public func providerConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        ProviderConfiguration.defaultConfiguration(for: providerID)
    }

    public func saveProviderConfiguration(_ configuration: ProviderConfiguration) {}
}
