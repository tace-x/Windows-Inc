import Foundation

/// Parsed representation of prepared text and optional `|` start marker.
public struct AutoStartMarkerParseResult: Equatable, Sendable {
    public let rawText: String
    public let markerCharacter: Character
    public let markerCount: Int
    public let hasMarker: Bool
    public let skippedPrefixCount: Int
    public let startOffset: Int
    public let outputCharacters: [Character]
    public let validationIssue: AutoValidationIssue?

    public var isValidToStart: Bool {
        validationIssue == nil && !outputCharacters.isEmpty
    }
}

/// Detects, validates, and extracts output sequence around the `|` start marker.
public enum AutoStartMarkerParser {
    public static func parse(
        _ text: String,
        marker: Character = AutoTypingConfiguration.defaultMarker
    ) -> AutoStartMarkerParseResult {
        if text.isEmpty {
            return AutoStartMarkerParseResult(
                rawText: text,
                markerCharacter: marker,
                markerCount: 0,
                hasMarker: false,
                skippedPrefixCount: 0,
                startOffset: 0,
                outputCharacters: [],
                validationIssue: .emptyText
            )
        }

        var markerIndices: [String.Index] = []
        var idx = text.startIndex
        while idx < text.endIndex {
            if text[idx] == marker {
                markerIndices.append(idx)
            }
            idx = text.index(after: idx)
        }

        if markerIndices.count > 1 {
            return AutoStartMarkerParseResult(
                rawText: text,
                markerCharacter: marker,
                markerCount: markerIndices.count,
                hasMarker: true,
                skippedPrefixCount: 0,
                startOffset: 0,
                outputCharacters: [],
                validationIssue: .multipleMarkers(count: markerIndices.count)
            )
        }

        if let markerIndex = markerIndices.first {
            let skippedCount = text.distance(from: text.startIndex, to: markerIndex)
            let afterMarkerIndex = text.index(after: markerIndex)
            let outputChars = Array(text[afterMarkerIndex...])
            let issue: AutoValidationIssue? = outputChars.isEmpty ? .noRemainingOutputAfterMarker : nil

            return AutoStartMarkerParseResult(
                rawText: text,
                markerCharacter: marker,
                markerCount: 1,
                hasMarker: true,
                skippedPrefixCount: skippedCount,
                startOffset: skippedCount + 1,
                outputCharacters: outputChars,
                validationIssue: issue
            )
        }

        // No marker present: output begins at character zero.
        let outputChars = Array(text)
        return AutoStartMarkerParseResult(
            rawText: text,
            markerCharacter: marker,
            markerCount: 0,
            hasMarker: false,
            skippedPrefixCount: 0,
            startOffset: 0,
            outputCharacters: outputChars,
            validationIssue: nil
        )
    }
}
