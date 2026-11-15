import Foundation

public struct ProviderModel: Identifiable, Equatable, Sendable, Codable {
    public let id: String
    public let displayName: String
    public let providerID: ProviderID
    public let contextWindow: Int?
    public let maxOutputTokens: Int?
    public let capabilities: [String]?
    public let isAvailable: Bool
    public let supportsStreaming: Bool

    public init(
        id: String,
        displayName: String? = nil,
        providerID: ProviderID,
        contextWindow: Int? = nil,
        maxOutputTokens: Int? = nil,
        capabilities: [String]? = nil,
        isAvailable: Bool = true,
        supportsStreaming: Bool = true
    ) {
        self.id = id
        self.displayName = displayName ?? id
        self.providerID = providerID
        self.contextWindow = contextWindow
        self.maxOutputTokens = maxOutputTokens
        self.capabilities = capabilities
        self.isAvailable = isAvailable
        self.supportsStreaming = supportsStreaming
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.displayName = try container.decodeIfPresent(String.self, forKey: .displayName) ?? id
        self.providerID = try container.decode(ProviderID.self, forKey: .providerID)
        self.contextWindow = try container.decodeIfPresent(Int.self, forKey: .contextWindow)
        self.maxOutputTokens = try container.decodeIfPresent(Int.self, forKey: .maxOutputTokens)
        self.capabilities = try container.decodeIfPresent([String].self, forKey: .capabilities)
        self.isAvailable = try container.decodeIfPresent(Bool.self, forKey: .isAvailable) ?? true
        self.supportsStreaming = try container.decodeIfPresent(Bool.self, forKey: .supportsStreaming) ?? true
    }
}
