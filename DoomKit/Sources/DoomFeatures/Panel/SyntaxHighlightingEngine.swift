import Foundation
import SwiftUI

public struct SyntaxHighlightingEngine: Sendable {

    public static let maxHighlightCharacterCount = 200_000 // Oversize protection budget

    public init() {}

    public static func highlight(code: String, language: String?) -> AttributedString {
        var attributed = AttributedString(code)

        // Oversize protection
        guard code.count <= maxHighlightCharacterCount else {
            return attributed
        }

        guard let lang = language?.lowercased().trimmingCharacters(in: .whitespaces), !lang.isEmpty else {
            return attributed
        }

        switch lang {
        case "swift":
            highlightGeneric(
                &attributed,
                source: code,
                keywords: swiftKeywords,
                lineCommentPrefix: "//",
                blockCommentStart: "/*",
                blockCommentEnd: "*/"
            )
        case "python", "py":
            highlightGeneric(
                &attributed,
                source: code,
                keywords: pythonKeywords,
                lineCommentPrefix: "#"
            )
        case "javascript", "js", "typescript", "ts":
            highlightGeneric(
                &attributed,
                source: code,
                keywords: jsKeywords,
                lineCommentPrefix: "//",
                blockCommentStart: "/*",
                blockCommentEnd: "*/"
            )
        case "json":
            highlightJSON(&attributed, source: code)
        case "sql":
            highlightGeneric(
                &attributed,
                source: code,
                keywords: sqlKeywords,
                lineCommentPrefix: "--"
            )
        case "html", "xml":
            highlightHTML(&attributed, source: code)
        case "css":
            highlightCSS(&attributed, source: code)
        case "bash", "sh", "zsh":
            highlightGeneric(
                &attributed,
                source: code,
                keywords: bashKeywords,
                lineCommentPrefix: "#"
            )
        case "go":
            highlightGeneric(
                &attributed,
                source: code,
                keywords: goKeywords,
                lineCommentPrefix: "//",
                blockCommentStart: "/*",
                blockCommentEnd: "*/"
            )
        case "rust", "rs":
            highlightGeneric(
                &attributed,
                source: code,
                keywords: rustKeywords,
                lineCommentPrefix: "//",
                blockCommentStart: "/*",
                blockCommentEnd: "*/"
            )
        default:
            break
        }

        return attributed
    }

    private static func highlightGeneric(
        _ attributed: inout AttributedString,
        source: String,
        keywords: Set<String>,
        lineCommentPrefix: String,
        blockCommentStart: String? = nil,
        blockCommentEnd: String? = nil
    ) {
        let keywordColor = DoomTheme.rawAccentText.color
        let commentColor = DoomTheme.rawTextTertiary.color
        let stringColor = DoomTheme.rawWarning.color

        // 1. Strings
        applyRegex(
            to: &attributed,
            source: source,
            pattern: #"\"(\\.|[^\"\\])*\"|\'(\\.|[^\'\\])*\'|`(\\.|[^`\\])*`"#,
            color: stringColor
        )

        // 2. Line Comments
        let escapedPrefix = NSRegularExpression.escapedPattern(for: lineCommentPrefix)
        applyRegex(
            to: &attributed,
            source: source,
            pattern: "\(escapedPrefix).*$",
            color: commentColor,
            isItalic: true
        )

        // 3. Block Comments
        if let start = blockCommentStart, let end = blockCommentEnd {
            let escStart = NSRegularExpression.escapedPattern(for: start)
            let escEnd = NSRegularExpression.escapedPattern(for: end)
            applyRegex(
                to: &attributed,
                source: source,
                pattern: "\(escStart)[\\s\\S]*?\(escEnd)",
                color: commentColor,
                isItalic: true
            )
        }

        // 4. Keywords
        for kw in keywords {
            applyRegex(
                to: &attributed,
                source: source,
                pattern: "\\b\(NSRegularExpression.escapedPattern(for: kw))\\b",
                color: keywordColor
            )
        }
    }

    private static func highlightJSON(_ attributed: inout AttributedString, source: String) {
        let keyColor = DoomTheme.rawAccentText.color
        let stringColor = DoomTheme.rawWarning.color
        let literalColor = Color(red: 97/255, green: 175/255, blue: 239/255)

        // JSON keys: "key":
        applyRegex(
            to: &attributed,
            source: source,
            pattern: #"\"(\\.|[^\"\\])*\"(?=\s*:)"#,
            color: keyColor
        )

        // JSON string values
        applyRegex(
            to: &attributed,
            source: source,
            pattern: #":\s*\"(\\.|[^\"\\])*\""#,
            color: stringColor
        )

        // JSON numbers and booleans
        applyRegex(
            to: &attributed,
            source: source,
            pattern: #"\b(true|false|null|-?\d+(\.\d+)?([eE][+-]?\d+)?)\b"#,
            color: literalColor
        )
    }

    private static func highlightHTML(_ attributed: inout AttributedString, source: String) {
        let tagColor = DoomTheme.rawAccentText.color
        let stringColor = DoomTheme.rawWarning.color
        let commentColor = DoomTheme.rawTextTertiary.color

        // Comments
        applyRegex(to: &attributed, source: source, pattern: #"<!--[\s\S]*?-->"#, color: commentColor, isItalic: true)

        // Tags
        applyRegex(to: &attributed, source: source, pattern: #"</?[a-zA-Z0-9\-]+(\s+[a-zA-Z0-9\-]+(\s*=\s*(\"[^\"]*\"|'[^']*'|[^\s>]+))?)*\s*/?>"#, color: tagColor)

        // Strings inside attributes
        applyRegex(to: &attributed, source: source, pattern: #"\"(\\.|[^\"\\])*\"|\'(\\.|[^\'\\])*\'"#, color: stringColor)
    }

    private static func highlightCSS(_ attributed: inout AttributedString, source: String) {
        let propColor = DoomTheme.rawAccentText.color
        let commentColor = DoomTheme.rawTextTertiary.color
        let stringColor = DoomTheme.rawWarning.color

        // Comments
        applyRegex(to: &attributed, source: source, pattern: #"/\*[\s\S]*?\*/"#, color: commentColor, isItalic: true)

        // CSS properties
        applyRegex(to: &attributed, source: source, pattern: #"[a-zA-Z\-]+(?=\s*:)"#, color: propColor)

        // CSS strings
        applyRegex(to: &attributed, source: source, pattern: #"\"(\\.|[^\"\\])*\"|\'(\\.|[^\'\\])*\'"#, color: stringColor)
    }

    private static func applyRegex(
        to attributed: inout AttributedString,
        source: String,
        pattern: String,
        color: Color,
        isItalic: Bool = false
    ) {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else {
            return
        }
        let nsRange = NSRange(source.startIndex..<source.endIndex, in: source)
        let matches = regex.matches(in: source, options: [], range: nsRange)

        for match in matches {
            guard let range = Range(match.range, in: source),
                  let attrStart = AttributedString.Index(range.lowerBound, within: attributed),
                  let attrEnd = AttributedString.Index(range.upperBound, within: attributed) else {
                continue
            }
            attributed[attrStart..<attrEnd].foregroundColor = color
            if isItalic {
                attributed[attrStart..<attrEnd].font = .system(size: 12, weight: .regular, design: .monospaced).italic()
            }
        }
    }

    // Language keywords
    private static let swiftKeywords: Set<String> = [
        "func", "let", "var", "struct", "class", "enum", "protocol", "extension", "actor",
        "guard", "if", "else", "switch", "case", "default", "for", "in", "while", "repeat",
        "return", "throw", "throws", "try", "await", "async", "public", "private", "internal",
        "fileprivate", "static", "mutating", "init", "self", "Self", "true", "false", "nil",
        "import", "typealias", "defer", "where", "as", "is"
    ]

    private static let pythonKeywords: Set<String> = [
        "def", "class", "import", "from", "as", "return", "if", "elif", "else", "for", "while",
        "in", "try", "except", "finally", "raise", "with", "yield", "lambda", "pass", "break",
        "continue", "True", "False", "None", "async", "await", "is", "not", "and", "or", "global",
        "nonlocal", "assert", "del"
    ]

    private static let jsKeywords: Set<String> = [
        "function", "const", "let", "var", "class", "import", "export", "from", "default",
        "return", "if", "else", "switch", "case", "for", "of", "in", "while", "do", "try",
        "catch", "finally", "throw", "async", "await", "new", "this", "typeof", "instanceof",
        "true", "false", "null", "undefined", "yield", "static", "extends", "super"
    ]

    private static let sqlKeywords: Set<String> = [
        "SELECT", "FROM", "WHERE", "INSERT", "INTO", "UPDATE", "DELETE", "JOIN", "INNER",
        "LEFT", "RIGHT", "OUTER", "ON", "GROUP", "BY", "ORDER", "HAVING", "LIMIT", "OFFSET",
        "CREATE", "TABLE", "DROP", "ALTER", "ADD", "COLUMN", "PRIMARY", "KEY", "FOREIGN",
        "REFERENCES", "INDEX", "VIEW", "AS", "AND", "OR", "NOT", "NULL", "IS", "IN", "BETWEEN",
        "LIKE", "EXISTS", "UNION", "ALL", "CASE", "WHEN", "THEN", "END", "DISTINCT", "COUNT",
        "AVG", "SUM", "MIN", "MAX"
    ]

    private static let bashKeywords: Set<String> = [
        "if", "then", "else", "elif", "fi", "case", "esac", "for", "select", "while", "until",
        "do", "done", "in", "function", "time", "echo", "exit", "return", "export", "local",
        "source", "alias"
    ]

    private static let goKeywords: Set<String> = [
        "func", "package", "import", "var", "const", "type", "struct", "interface", "map",
        "chan", "go", "select", "case", "default", "defer", "return", "if", "else", "for",
        "range", "switch", "break", "continue", "fallthrough", "nil", "true", "false"
    ]

    private static let rustKeywords: Set<String> = [
        "fn", "let", "mut", "struct", "enum", "impl", "trait", "pub", "use", "mod", "crate",
        "if", "else", "match", "for", "while", "loop", "return", "break", "continue", "async",
        "await", "unsafe", "where", "self", "Self", "true", "false"
    ]
}

