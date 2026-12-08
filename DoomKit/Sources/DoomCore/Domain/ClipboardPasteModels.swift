import Foundation

/// User-configurable Smart Paste transformation mode applied inside DOOM without altering global shortcuts.
public enum SmartPasteMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case automatic
    case plainText
    case preserveFormatting
    case cleanText

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .automatic:
            return "Automatic"
        case .plainText:
            return "Plain Text"
        case .preserveFormatting:
            return "Preserve Formatting"
        case .cleanText:
            return "Clean Text"
        }
    }

    public var summary: String {
        switch self {
        case .automatic:
            return "Use the best compatible clipboard representation for the focused input."
        case .plainText:
            return "Remove rich formatting before pasting while preserving multiline text and Unicode."
        case .preserveFormatting:
            return "Retain supported rich text and formatting when the target input accepts it."
        case .cleanText:
            return "Remove unwanted whitespace, blank-line runs, and invisible formatting characters."
        }
    }
}

/// Representation capabilities present on the system pasteboard without exposing payload content.
public struct ClipboardRepresentationSummary: Equatable, Sendable {
    public let hasPlainText: Bool
    public let hasRichText: Bool
    public let hasFileURL: Bool
    public let hasImage: Bool
    public let isConcealedOrTransient: Bool

    public init(
        hasPlainText: Bool = false,
        hasRichText: Bool = false,
        hasFileURL: Bool = false,
        hasImage: Bool = false,
        isConcealedOrTransient: Bool = false
    ) {
        self.hasPlainText = hasPlainText
        self.hasRichText = hasRichText
        self.hasFileURL = hasFileURL
        self.hasImage = hasImage
        self.isConcealedOrTransient = isConcealedOrTransient
    }

    public var isEmpty: Bool {
        !hasPlainText && !hasRichText && !hasFileURL && !hasImage && !isConcealedOrTransient
    }

    public var hasNonTextRepresentation: Bool {
        hasImage || hasFileURL
    }
}

/// Pure text cleaner used by Smart Paste `.cleanText` mode.
public enum SmartPasteTextCleaner {
    private static let strippedFormatScalars: Set<Unicode.Scalar> = [
        "\u{00AD}", // Soft hyphen
        "\u{180E}", // Mongolian vowel separator
        "\u{200B}", // Zero-width space
        "\u{200C}", // Zero-width non-joiner
        "\u{200E}", // Left-to-right mark
        "\u{200F}", // Right-to-left mark
        "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}", // Bidi embeddings/overrides
        "\u{2060}", // Word joiner
        "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}", // Bidi isolates
        "\u{FEFF}"  // Byte order mark / ZWNBSP
    ]

    private static let unicodeHorizontalSpaces: Set<Unicode.Scalar> = [
        "\u{00A0}", "\u{1680}", "\u{2000}", "\u{2001}", "\u{2002}", "\u{2003}",
        "\u{2004}", "\u{2005}", "\u{2006}", "\u{2007}", "\u{2008}", "\u{2009}",
        "\u{200A}", "\u{202F}", "\u{205F}", "\u{3000}", "\t"
    ]

    public static func clean(_ input: String) -> String {
        guard !input.isEmpty else { return "" }

        let newlineNormalized = input
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{2028}", with: "\n")
            .replacingOccurrences(of: "\u{2029}", with: "\n")

        let scalars = Array(newlineNormalized.unicodeScalars)
        var filtered = String.UnicodeScalarView()
        filtered.reserveCapacity(scalars.count)

        for index in scalars.indices {
            let scalar = scalars[index]
            if strippedFormatScalars.contains(scalar) {
                continue
            }
            if scalar == "\u{200D}" {
                let prevEmoji = index > 0 && scalars[index - 1].properties.isEmoji
                let nextEmoji = (index + 1) < scalars.count && scalars[index + 1].properties.isEmoji
                if !(prevEmoji && nextEmoji) {
                    continue
                }
            }
            if unicodeHorizontalSpaces.contains(scalar) {
                filtered.append(" ")
                continue
            }
            filtered.append(scalar)
        }

        let lines = String(filtered).components(separatedBy: "\n")
        var cleanedLines: [String] = []
        cleanedLines.reserveCapacity(lines.count)
        var consecutiveEmptyCount = 0

        for rawLine in lines {
            let collapsed = collapseHorizontalSpaces(rawLine.trimmingCharacters(in: CharacterSet(charactersIn: " ")))
            if collapsed.isEmpty {
                if cleanedLines.isEmpty { continue }
                consecutiveEmptyCount += 1
                if consecutiveEmptyCount <= 1 {
                    cleanedLines.append("")
                }
            } else {
                consecutiveEmptyCount = 0
                cleanedLines.append(collapsed)
            }
        }

        while cleanedLines.last?.isEmpty == true {
            cleanedLines.removeLast()
        }

        return cleanedLines.joined(separator: "\n")
    }

    private static func collapseHorizontalSpaces(_ line: String) -> String {
        var result = ""
        result.reserveCapacity(line.count)
        var previousWasSpace = false
        for char in line {
            if char == " " {
                if !previousWasSpace {
                    result.append(char)
                    previousWasSpace = true
                }
            } else {
                result.append(char)
                previousWasSpace = false
            }
        }
        return result
    }
}

/// Privacy-safe summary of current clipboard contents (never retains copied/pasted strings).
public enum ClipboardContentKind: Equatable, Sendable {
    case empty
    case text(characterCount: Int, isMultiline: Bool, containsNonASCII: Bool)
    case nonText(hasImage: Bool, hasFileURL: Bool)
    case concealedOrProtected
}

/// Target input expectation used to verify clipboard suitability prior to pasting.
public enum PasteInputExpectation: Equatable, Sendable {
    case plainTextOnly
    case richOrWebContent
    case readOnly
    case externalFocusedElement
}

/// Result of evaluating clipboard content against a focused input target.
public enum PasteTargetSuitability: Equatable, Sendable {
    case suitable
    case emptyClipboard
    case unsupportedContentForPlainTextInput
    case noEditableInput
    case blockedOrRejected(reason: String)

    public var isPermitted: Bool {
        self == .suitable
    }
}

/// Accessible selection payload carrying validated plain text and optional RTF formatting data.
public struct RichTextSelectionPayload: Equatable, Sendable {
    public let plainText: String
    public let rtfData: Data?

    public init(plainText: String, rtfData: Data? = nil) {
        self.plainText = plainText
        self.rtfData = rtfData
    }
}

/// Validated selection paired with optional rich formatting bytes retrieved via Accessibility APIs.
public struct SelectedRichText: Equatable, Sendable {
    public let selectedText: SelectedText
    public let rtfData: Data?

    public init(selectedText: SelectedText, rtfData: Data? = nil) {
        self.selectedText = selectedText
        self.rtfData = rtfData
    }
}

/// Strategy resolved for a paste operation under a given `SmartPasteMode` and clipboard summary.
public enum SmartPasteStrategy: Equatable, Sendable {
    case reject(PasteTargetSuitability)
    case executeNativeDefault
    case executePlainText
    case executeCleanedPlainText
}

/// Synchronous paste action directive returned by local validation to `DoomPanel`.
public enum LocalPasteDirective: Equatable, Sendable {
    case nativeRichOrDefault
    case nativePlainText
    case reject(PasteTargetSuitability)

    public var isPermitted: Bool {
        switch self {
        case .nativeRichOrDefault, .nativePlainText:
            return true
        case .reject:
            return false
        }
    }
}

/// Pure decision engine combining `SmartPasteMode`, clipboard representations, and focused target capability.
public enum SmartPastePlanner {
    public static func resolve(
        mode: SmartPasteMode,
        content: ClipboardContentKind,
        representations: ClipboardRepresentationSummary,
        target: PasteInputExpectation
    ) -> SmartPasteStrategy {
        let baseSuitability = ClipboardPasteValidator.evaluate(content: content, target: target)
        guard baseSuitability.isPermitted else {
            return .reject(baseSuitability)
        }

        if representations.isConcealedOrTransient || content == .concealedOrProtected {
            switch target {
            case .plainTextOnly, .richOrWebContent:
                return .reject(.blockedOrRejected(reason: "Clipboard contains protected or transient items"))
            case .externalFocusedElement:
                return .executeNativeDefault
            case .readOnly:
                return .reject(.noEditableInput)
            }
        }

        // Plain-text-only inputs (e.g. AUTO editor) always strip formatting and only accept text.
        if target == .plainTextOnly {
            guard representations.hasPlainText || isTextKind(content) else {
                return .reject(.unsupportedContentForPlainTextInput)
            }
            return mode == .cleanText ? .executeCleanedPlainText : .executePlainText
        }

        switch mode {
        case .automatic:
            return .executeNativeDefault
        case .preserveFormatting:
            return .executeNativeDefault
        case .plainText:
            if !representations.hasPlainText && !representations.hasRichText && representations.hasNonTextRepresentation {
                return .reject(.blockedOrRejected(reason: "Plain Text Smart Paste requires text content on clipboard"))
            }
            return .executePlainText
        case .cleanText:
            if !representations.hasPlainText && !representations.hasRichText && representations.hasNonTextRepresentation {
                return .reject(.blockedOrRejected(reason: "Clean Text Smart Paste requires text content on clipboard"))
            }
            return .executeCleanedPlainText
        }
    }

    private static func isTextKind(_ kind: ClipboardContentKind) -> Bool {
        if case .text = kind { return true }
        return false
    }
}

/// Evaluates whether current clipboard content is suitable for the active input target.
public enum ClipboardPasteValidator {
    public static func evaluate(
        content: ClipboardContentKind,
        target: PasteInputExpectation
    ) -> PasteTargetSuitability {
        if target == .readOnly {
            return .noEditableInput
        }

        switch content {
        case .empty:
            return .emptyClipboard
        case .text(let count, _, _):
            return count > 0 ? .suitable : .emptyClipboard
        case .nonText:
            switch target {
            case .plainTextOnly:
                return .unsupportedContentForPlainTextInput
            case .richOrWebContent, .externalFocusedElement:
                return .suitable
            case .readOnly:
                return .noEditableInput
            }
        case .concealedOrProtected:
            return .suitable
        }
    }
}

/// Outcome of a `Command + C` Smart Copy check/execution cycle.
public enum CopyExecutionOutcome: Equatable, Sendable {
    case copiedByTargetApp(characterCount: Int?)
    case copiedViaAccessibility(characterCount: Int, preservedFormatting: Bool)
    case emptyOrBlocked(reason: String, isOwnApp: Bool)
    case selectionTooLarge(characterCount: Int, limit: Int)
    case permissionDenied
    case secureField
}

/// Outcome of a `Command + V` paste cycle.
public enum PasteExecutionOutcome: Equatable, Sendable {
    case completed(contentKind: ClipboardContentKind)
    case emptyClipboard
    case unsuitableContent(reason: String)
    case blockedOrReadOnly(reason: String)
}
