import Foundation

/// Configuration parameters governing DOOM AUTO key-replacement mode.
public struct AutoTypingConfiguration: Equatable, Sendable {
    public static let defaultMarker: Character = "|"

    public let markerCharacter: Character
    public let stopOnTextEditWhileActive: Bool
    public let preserveProgressOnStop: Bool

    public init(
        markerCharacter: Character = Self.defaultMarker,
        stopOnTextEditWhileActive: Bool = true,
        preserveProgressOnStop: Bool = true
    ) {
        self.markerCharacter = markerCharacter
        self.stopOnTextEditWhileActive = stopOnTextEditWhileActive
        self.preserveProgressOnStop = preserveProgressOnStop
    }

    public static let `default` = AutoTypingConfiguration()
}
