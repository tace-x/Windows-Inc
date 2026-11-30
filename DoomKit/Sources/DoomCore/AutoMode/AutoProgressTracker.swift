import Foundation

/// Tracks the exact output character index within the parsed sequence.
public struct AutoProgressTracker: Equatable, Sendable {
    public private(set) var parsedResult: AutoStartMarkerParseResult
    public private(set) var currentOutputIndex: Int

    public init(rawText: String = "", marker: Character = AutoTypingConfiguration.defaultMarker) {
        self.parsedResult = AutoStartMarkerParser.parse(rawText, marker: marker)
        self.currentOutputIndex = 0
    }

    public var totalOutputCount: Int {
        parsedResult.outputCharacters.count
    }

    public var hasRemaining: Bool {
        parsedResult.validationIssue == nil && currentOutputIndex < parsedResult.outputCharacters.count
    }

    public var snapshot: AutoProgressSnapshot {
        AutoProgressSnapshot(
            hasMarker: parsedResult.hasMarker,
            skippedPrefixCount: parsedResult.skippedPrefixCount,
            startOffset: parsedResult.startOffset,
            currentOutputIndex: currentOutputIndex,
            totalOutputCount: parsedResult.outputCharacters.count
        )
    }

    public mutating func update(rawText: String, marker: Character, preserveProgress: Bool) {
        let newParsed = AutoStartMarkerParser.parse(rawText, marker: marker)
        self.parsedResult = newParsed

        if preserveProgress && newParsed.validationIssue == nil {
            self.currentOutputIndex = min(max(0, currentOutputIndex), newParsed.outputCharacters.count)
        } else {
            self.currentOutputIndex = 0
        }
    }

    public mutating func consumeNextCharacter() -> Character? {
        guard hasRemaining else { return nil }
        let char = parsedResult.outputCharacters[currentOutputIndex]
        currentOutputIndex += 1
        return char
    }

    public mutating func restart() {
        currentOutputIndex = 0
    }
}
