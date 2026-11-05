import Foundation

public struct MarkdownDocumentParser: Sendable {

    public init() {}

    public static func parse(_ markdown: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []

        // Normalize CRLF to LF internally while parsing lines, or preserve line endings
        let lines = markdown.components(separatedBy: "\n")
        var lineIndex = 0
        var codeBlockCounter = 0

        var currentParagraphLines: [String] = []

        func flushParagraph() {
            guard !currentParagraphLines.isEmpty else { return }
            let text = currentParagraphLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                blocks.append(.paragraph(text: text))
            }
            currentParagraphLines.removeAll()
        }

        while lineIndex < lines.count {
            let line = lines[lineIndex]
            let trimmedLeading = line.trimmingCharacters(in: .whitespaces)

            // 1. Check for fenced code block start
            if let fence = detectOpeningFence(line) {
                flushParagraph()
                codeBlockCounter += 1
                let blockId = "code-\(codeBlockCounter)"
                let language = fence.language.isEmpty ? nil : fence.language

                var codeLines: [String] = []
                var isClosed = false
                lineIndex += 1

                while lineIndex < lines.count {
                    let currentLine = lines[lineIndex]
                    if isClosingFence(currentLine, fenceChar: fence.char, minLength: fence.length) {
                        isClosed = true
                        lineIndex += 1
                        break
                    } else {
                        codeLines.append(currentLine)
                        lineIndex += 1
                    }
                }

                let codeContent = codeLines.joined(separator: "\n")
                blocks.append(.codeBlock(
                    id: blockId,
                    language: language,
                    code: codeContent,
                    isClosed: isClosed
                ))
                continue
            }

            // 2. Blank line flushes paragraph
            if trimmedLeading.isEmpty {
                flushParagraph()
                lineIndex += 1
                continue
            }

            // 3. Thematic break (---, ***, ___)
            if isThematicBreak(trimmedLeading) {
                flushParagraph()
                blocks.append(.thematicBreak)
                lineIndex += 1
                continue
            }

            // 4. Heading (# through ######)
            if let heading = detectHeading(trimmedLeading) {
                flushParagraph()
                blocks.append(.heading(level: heading.level, text: heading.text))
                lineIndex += 1
                continue
            }

            // 5. Blockquote (> ...)
            if trimmedLeading.hasPrefix(">") {
                flushParagraph()
                var quoteLines: [String] = []
                while lineIndex < lines.count {
                    let qLine = lines[lineIndex].trimmingCharacters(in: .whitespaces)
                    if qLine.hasPrefix(">") {
                        let stripped = qLine.dropFirst().trimmingCharacters(in: .whitespaces)
                        quoteLines.append(String(stripped))
                        lineIndex += 1
                    } else if qLine.isEmpty {
                        break
                    } else {
                        // Continuation line of blockquote
                        quoteLines.append(qLine)
                        lineIndex += 1
                    }
                }
                blocks.append(.blockQuote(text: quoteLines.joined(separator: "\n")))
                continue
            }

            // 6. Unordered list (- , * , + )
            if isUnorderedListMarker(trimmedLeading) {
                flushParagraph()
                var items: [String] = []
                while lineIndex < lines.count {
                    let lLine = lines[lineIndex].trimmingCharacters(in: .whitespaces)
                    if let itemText = stripUnorderedMarker(lLine) {
                        items.append(itemText)
                        lineIndex += 1
                    } else if lLine.isEmpty {
                        break
                    } else if !items.isEmpty {
                        // Continuation
                        items[items.count - 1] += " " + lLine
                        lineIndex += 1
                    } else {
                        break
                    }
                }
                blocks.append(.unorderedList(items: items))
                continue
            }

            // 7. Ordered list (1. , 2. )
            if isOrderedListMarker(trimmedLeading) {
                flushParagraph()
                var items: [String] = []
                while lineIndex < lines.count {
                    let lLine = lines[lineIndex].trimmingCharacters(in: .whitespaces)
                    if let itemText = stripOrderedMarker(lLine) {
                        items.append(itemText)
                        lineIndex += 1
                    } else if lLine.isEmpty {
                        break
                    } else if !items.isEmpty {
                        items[items.count - 1] += " " + lLine
                        lineIndex += 1
                    } else {
                        break
                    }
                }
                blocks.append(.orderedList(items: items))
                continue
            }

            // 8. Plain paragraph line
            currentParagraphLines.append(line)
            lineIndex += 1
        }

        flushParagraph()
        return blocks
    }

    private struct FenceInfo {
        let char: Character
        let length: Int
        let language: String
    }

    private static func detectOpeningFence(_ line: String) -> FenceInfo? {
        let trimmedLeading = line.trimmingCharacters(in: .whitespaces)
        guard let firstChar = trimmedLeading.first, firstChar == "`" || firstChar == "~" else {
            return nil
        }

        var count = 0
        for ch in trimmedLeading {
            if ch == firstChar {
                count += 1
            } else {
                break
            }
        }

        guard count >= 3 else { return nil }

        let remainder = trimmedLeading.dropFirst(count).trimmingCharacters(in: .whitespaces)
        // If backtick fence, remainder must not contain backticks
        if firstChar == "`" && remainder.contains("`") {
            return nil
        }

        let lang = remainder.components(separatedBy: .whitespaces).first ?? ""
        return FenceInfo(char: firstChar, length: count, language: lang)
    }

    private static func isClosingFence(_ line: String, fenceChar: Character, minLength: Int) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let firstChar = trimmed.first, firstChar == fenceChar else {
            return false
        }

        var count = 0
        for ch in trimmed {
            if ch == fenceChar {
                count += 1
            } else {
                break
            }
        }

        guard count >= minLength else { return false }
        let rest = trimmed.dropFirst(count).trimmingCharacters(in: .whitespaces)
        return rest.isEmpty
    }

    private static func isThematicBreak(_ trimmed: String) -> Bool {
        let cleaned = trimmed.replacingOccurrences(of: " ", with: "")
        guard cleaned.count >= 3 else { return false }
        if cleaned.allSatisfy({ $0 == "-" }) || cleaned.allSatisfy({ $0 == "*" }) || cleaned.allSatisfy({ $0 == "_" }) {
            return true
        }
        return false
    }

    private static func detectHeading(_ trimmed: String) -> (level: Int, text: String)? {
        guard trimmed.hasPrefix("#") else { return nil }
        var count = 0
        for ch in trimmed {
            if ch == "#" {
                count += 1
            } else {
                break
            }
        }
        guard count >= 1 && count <= 6 else { return nil }
        let remainder = trimmed.dropFirst(count)
        guard remainder.hasPrefix(" ") || remainder.isEmpty else { return nil }
        return (level: count, text: remainder.trimmingCharacters(in: .whitespaces))
    }

    private static func isUnorderedListMarker(_ trimmed: String) -> Bool {
        return trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ")
    }

    private static func stripUnorderedMarker(_ trimmed: String) -> String? {
        if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
            return String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    private static func isOrderedListMarker(_ trimmed: String) -> Bool {
        return stripOrderedMarker(trimmed) != nil
    }

    private static func stripOrderedMarker(_ trimmed: String) -> String? {
        let parts = trimmed.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, let first = parts.first, Int(first) != nil else {
            return nil
        }
        let remainder = parts[1]
        guard remainder.hasPrefix(" ") else { return nil }
        return String(remainder.dropFirst()).trimmingCharacters(in: .whitespaces)
    }
}

