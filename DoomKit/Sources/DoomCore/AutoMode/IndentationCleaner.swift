import Foundation

/// Pure, deterministic text-processing utility for DOOM AUTO mode.
/// Removes leading ASCII spaces (`" "`) and tabs (`"\t"`) from every line
/// so target editors with auto-indentation do not double-indent prepared code,
/// while preserving blank lines, line endings, inline/trailing whitespace,
/// string contents after leading characters, and the `|` start marker.
public enum IndentationCleaner {
    public static func clean(_ text: String) -> String {
        guard !text.isEmpty else { return "" }

        let scalars = text.unicodeScalars
        var result = String.UnicodeScalarView()
        result.reserveCapacity(scalars.count)

        var index = scalars.startIndex
        var atLineStart = true

        while index < scalars.endIndex {
            let scalar = scalars[index]

            if atLineStart {
                if scalar == " " || scalar == "\t" {
                    scalars.formIndex(after: &index)
                    continue
                }
                atLineStart = false
            }

            result.append(scalar)

            if scalar == "\n" {
                atLineStart = true
            } else if scalar == "\r" {
                let nextIndex = scalars.index(after: index)
                if nextIndex < scalars.endIndex && scalars[nextIndex] == "\n" {
                    result.append(scalars[nextIndex])
                    index = scalars.index(after: nextIndex)
                    atLineStart = true
                    continue
                }
                atLineStart = true
            }

            scalars.formIndex(after: &index)
        }

        return String(result)
    }
}
