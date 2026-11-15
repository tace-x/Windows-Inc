import Foundation

public struct ProviderConfiguration: Equatable, Sendable, Codable {
    public let providerID: ProviderID
    public var isEnabled: Bool
    public var selectedModel: String
    public var customBaseURL: String?
    public var lastConnectedAt: Date?
    public var lastFailedAt: Date?
    public var lastErrorCategory: String?
    public var consecutiveFailures: Int
    public var lastLatencySeconds: Double?
    public var priority: Int

    public init(
        providerID: ProviderID,
        isEnabled: Bool = true,
        selectedModel: String? = nil,
        customBaseURL: String? = nil,
        lastConnectedAt: Date? = nil,
        lastFailedAt: Date? = nil,
        lastErrorCategory: String? = nil,
        consecutiveFailures: Int = 0,
        lastLatencySeconds: Double? = nil,
        priority: Int? = nil
    ) {
        self.providerID = providerID
        self.isEnabled = isEnabled
        self.selectedModel = selectedModel ?? providerID.defaultModelID
        self.customBaseURL = customBaseURL
        self.lastConnectedAt = lastConnectedAt
        self.lastFailedAt = lastFailedAt
        self.lastErrorCategory = lastErrorCategory
        self.consecutiveFailures = consecutiveFailures
        self.lastLatencySeconds = lastLatencySeconds
        self.priority = priority ?? {
            switch providerID {
            case .gemini: return 1
            case .groq: return 2
            case .freeLLMAPI: return 3
            }
        }()
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.providerID = try container.decode(ProviderID.self, forKey: .providerID)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        self.selectedModel = try container.decodeIfPresent(String.self, forKey: .selectedModel) ?? providerID.defaultModelID
        self.customBaseURL = try container.decodeIfPresent(String.self, forKey: .customBaseURL)
        self.lastConnectedAt = try container.decodeIfPresent(Date.self, forKey: .lastConnectedAt)
        self.lastFailedAt = try container.decodeIfPresent(Date.self, forKey: .lastFailedAt)
        self.lastErrorCategory = try container.decodeIfPresent(String.self, forKey: .lastErrorCategory)
        self.consecutiveFailures = try container.decodeIfPresent(Int.self, forKey: .consecutiveFailures) ?? 0
        self.lastLatencySeconds = try container.decodeIfPresent(Double.self, forKey: .lastLatencySeconds)
        self.priority = try container.decodeIfPresent(Int.self, forKey: .priority) ?? 1
    }

    public var effectiveBaseURL: URL {
        if let custom = customBaseURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty,
           let url = URL(string: custom) {
            return url
        }
        return providerID.defaultBaseURL
    }

    public static func defaultConfiguration(for providerID: ProviderID) -> ProviderConfiguration {
        ProviderConfiguration(providerID: providerID)
    }
}
