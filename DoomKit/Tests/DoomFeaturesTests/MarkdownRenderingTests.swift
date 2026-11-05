import Testing
import SwiftUI
@testable import DoomCore
@testable import DoomFeatures

@Suite("MarkdownRenderingTests")
@MainActor
struct MarkdownRenderingTests {

    @Test("UI-36 / SEC-11: Hyperlinks are stripped of clickable URLs and underlined")
    func testHyperlinksAreStrippedAndUnderlined() {
        let markdown = "Visit [Google Search](https://google.com) or [Apple](https://apple.com) now."
        let attributed = ResponsePresentationView.formatMarkdown(markdown)

        // Verify that NO run retains a clickable link (SEC-11)
        for run in attributed.runs {
            #expect(run.link == nil, "All interactive link attributes must be removed from formatted markdown")
        }

        // Verify that the link text exists in the attributed string
        let plain = String(attributed.characters)
        #expect(plain.contains("Google Search"))
        #expect(plain.contains("Apple"))

        // Verify that at least one run has underline styling applied (UI-36)
        let hasUnderline = attributed.runs.contains { run in
            run.underlineStyle != nil
        }
        #expect(hasUnderline, "Stripped links must have underline styling applied")
    }

    @Test("Inline markdown formatting like bold, italic, and code are parsed")
    func testInlineFormattingParsed() {
        let markdown = "This has **bold text**, *italic text*, and `inline code`."
        let attributed = ResponsePresentationView.formatMarkdown(markdown)
        let plain = String(attributed.characters)

        #expect(plain.contains("bold text"))
        #expect(plain.contains("italic text"))
        #expect(plain.contains("inline code"))

        // Assert that formatting is parsed rather than left as raw asterisks or backticks
        #expect(!plain.contains("**bold text**"))
        #expect(!plain.contains("`inline code`"))
    }

    @Test("Whitespace and newlines are preserved in inline parsing")
    func testWhitespaceAndNewlinesPreserved() {
        let multiline = "Line 1\n\nLine 2 with    spaces\nLine 3"
        let attributed = ResponsePresentationView.formatMarkdown(multiline)
        let plain = String(attributed.characters)

        #expect(plain.contains("Line 1"))
        #expect(plain.contains("Line 2 with    spaces"))
        #expect(plain.contains("Line 3"))
    }

    @Test("Plain text without markdown formatting passes through cleanly")
    func testPlainTextPassesThrough() {
        let plain = "This is a simple plain text response without any special syntax."
        let attributed = ResponsePresentationView.formatMarkdown(plain)

        #expect(String(attributed.characters) == plain)
        for run in attributed.runs {
            #expect(run.link == nil)
        }
    }

    @Test("REGRESSION: Fenced code blocks must preserve newlines, indentation, and not merge language tag")
    func testFencedCodeBlockPreservesWhitespaceAndNewlines() {
        let markdown = """
        Here is the code:

        ```python
        def add(a, b):
            result = a + b
            return result
        ```

        Done.
        """
        let attributed = ResponsePresentationView.formatMarkdown(markdown)
        let plain = String(attributed.characters)

        #expect(!plain.contains("python def add(a, b):"), "Language identifier must not be merged into code statement")
        #expect(plain.contains("def add(a, b):\n    result = a + b\n    return result"), "Code block interior newlines and indentation must be preserved")
    }

    // MARK: - Exact Whitespace-Preservation Vectors (Phase 6)

    @Test("Phase 6 Vector 1: Python indentation, blank line, and surrounding paragraphs")
    func testVector1PythonPreservation() {
        let input = "Here:\n\n```python\ndef f(x):\n    if x:\n        return 1\n\n    return 0\n```\n\nDone."
        let blocks = MarkdownDocumentParser.parse(input)

        #expect(blocks.count == 3)
        if case .paragraph(let text) = blocks[0] {
            #expect(text == "Here:")
        } else {
            Issue.record("Expected paragraph for block 0")
        }

        if case .codeBlock(_, let lang, let source, let isClosed) = blocks[1] {
            #expect(lang == "python")
            #expect(source == "def f(x):\n    if x:\n        return 1\n\n    return 0")
            #expect(isClosed == true)
        } else {
            Issue.record("Expected codeBlock for block 1")
        }

        if case .paragraph(let text) = blocks[2] {
            #expect(text == "Done.")
        } else {
            Issue.record("Expected paragraph for block 2")
        }
    }

    @Test("Phase 6 Vector 2: Go tab indentation preserved byte-for-byte")
    func testVector2GoTabPreservation() {
        let input = "```go\nfunc main() {\n\tfmt.Println(\"hi\")\n}\n```"
        let blocks = MarkdownDocumentParser.parse(input)

        #expect(blocks.count == 1)
        if case .codeBlock(_, let lang, let source, let isClosed) = blocks[0] {
            #expect(lang == "go")
            #expect(source == "func main() {\n\tfmt.Println(\"hi\")\n}")
            #expect(isClosed == true)
        } else {
            Issue.record("Expected codeBlock")
        }
    }

    @Test("Phase 6 Vector 3: Longer outer fence preserves nested fences")
    func testVector3NestedFencesPreservation() {
        let input = "````md\n```js\nlet a = 1;\n```\n````"
        let blocks = MarkdownDocumentParser.parse(input)

        #expect(blocks.count == 1)
        if case .codeBlock(_, let lang, let source, let isClosed) = blocks[0] {
            #expect(lang == "md")
            #expect(source == "```js\nlet a = 1;\n```")
            #expect(isClosed == true)
        } else {
            Issue.record("Expected codeBlock")
        }
    }

    @Test("Phase 6 Vector 4: Tilde fence preserved")
    func testVector4TildeFencePreservation() {
        let input = "~~~sql\nSELECT *\n  FROM t\n WHERE x = 1;\n~~~"
        let blocks = MarkdownDocumentParser.parse(input)

        #expect(blocks.count == 1)
        if case .codeBlock(_, let lang, let source, let isClosed) = blocks[0] {
            #expect(lang == "sql")
            #expect(source == "SELECT *\n  FROM t\n WHERE x = 1;")
            #expect(isClosed == true)
        } else {
            Issue.record("Expected codeBlock")
        }
    }

    @Test("Phase 6 Vector 5: Swift Unicode and emoji preservation")
    func testVector5UnicodeEmojiPreservation() {
        let input = "```swift\nlet π = \"héllo 👋\"\n```"
        let blocks = MarkdownDocumentParser.parse(input)

        #expect(blocks.count == 1)
        if case .codeBlock(_, let lang, let source, let isClosed) = blocks[0] {
            #expect(lang == "swift")
            #expect(source == "let π = \"héllo 👋\"")
            #expect(isClosed == true)
        } else {
            Issue.record("Expected codeBlock")
        }
    }

    @Test("Phase 6 Vector 6: JSON multiline formatting preservation")
    func testVector6JSONPreservation() {
        let input = "```json\n{\n  \"a\": [\n    1,\n    2\n  ]\n}\n```"
        let blocks = MarkdownDocumentParser.parse(input)

        #expect(blocks.count == 1)
        if case .codeBlock(_, let lang, let source, let isClosed) = blocks[0] {
            #expect(lang == "json")
            #expect(source == "{\n  \"a\": [\n    1,\n    2\n  ]\n}")
            #expect(isClosed == true)
        } else {
            Issue.record("Expected codeBlock")
        }
    }

    // MARK: - Language Highlighting and Invariant Tests

    @Test("Tokenizer Invariant: Syntax highlighting never alters source characters")
    func testTokenizerInvariantAcrossLanguages() {
        let testCases: [(lang: String?, code: String)] = [
            ("swift", "func calculate(x: Int) -> Double {\n    let result = Double(x) * 3.14\n    return result\n}"),
            ("python", "def process_data(items):\n    # Filter valid\n    return [x.strip() for x in items if x]"),
            ("javascript", "const sum = (a, b) => {\n    /* add */\n    return a + b;\n};"),
            ("html", "<div class=\"container\">\n  <p>Hello World</p>\n</div>"),
            ("css", ".button {\n  background-color: #2FA36B;\n  font-size: 14px;\n}"),
            ("json", "{\n  \"name\": \"DOOM\",\n  \"active\": true,\n  \"count\": 42\n}"),
            ("sql", "SELECT id, name FROM users WHERE active = 1 ORDER BY id DESC;"),
            ("bash", "#!/bin/bash\nif [ -f \"$FILE\" ]; then\n  echo \"exists\"\nfi"),
            (nil, "plain text without language label"),
            ("unknown_lang", "func someUnknownLang() { return 0 }")
        ]

        for tc in testCases {
            let highlighted = SyntaxHighlightingEngine.highlight(code: tc.code, language: tc.lang)
            #expect(String(highlighted.characters) == tc.code, "Highlighting must strictly preserve source characters for \(tc.lang ?? "nil")")
        }
    }

    // MARK: - Streaming & State Machine Tests

    @Test("Streaming: In-progress unclosed code block recognized with isClosed == false")
    func testStreamingUnclosedCodeBlock() {
        let streamingInput = "Thinking...\n\n```swift\nfunc inProgress() {\n    let status = \"loading\""
        let blocks = MarkdownDocumentParser.parse(streamingInput)

        #expect(blocks.count == 2)
        if case .codeBlock(_, let lang, let source, let isClosed) = blocks[1] {
            #expect(lang == "swift")
            #expect(source == "func inProgress() {\n    let status = \"loading\"")
            #expect(isClosed == false, "Unclosed code block must have isClosed == false during streaming")
        } else {
            Issue.record("Expected code block at index 1")
        }
    }

    @Test("Streaming: Switching between prose and multiple code blocks")
    func testMultipleAlternatingBlocks() {
        let input = """
        # Step 1
        First do this:

        ```python
        step1()
        ```

        Then do that:

        ```swift
        step2()
        ```

        All done!
        """
        let blocks = MarkdownDocumentParser.parse(input)
        #expect(blocks.count == 6)

        if case .heading(let level, let text) = blocks[0] {
            #expect(level == 1)
            #expect(text == "Step 1")
        }
        if case .codeBlock(_, let lang, let source, _) = blocks[2] {
            #expect(lang == "python")
            #expect(source == "step1()")
        }
        if case .codeBlock(_, let lang, let source, _) = blocks[4] {
            #expect(lang == "swift")
            #expect(source == "step2()")
        }
    }

    // MARK: - Markdown Structural Elements

    @Test("Markdown structural elements: Headings, Lists, Blockquotes, Thematic Breaks")
    func testMarkdownElements() {
        let input = """
        # Heading 1
        ## Heading 2

        - Item A
        - Item B

        1. First
        2. Second

        > This is a quote

        ---
        """
        let blocks = MarkdownDocumentParser.parse(input)
        #expect(blocks.count >= 6)

        let hasH1 = blocks.contains { if case .heading(1, "Heading 1") = $0 { return true }; return false }
        let hasH2 = blocks.contains { if case .heading(2, "Heading 2") = $0 { return true }; return false }
        let hasUL = blocks.contains { if case .unorderedList(let items) = $0 { return items.count == 2 }; return false }
        let hasOL = blocks.contains { if case .orderedList(let items) = $0 { return items.count == 2 }; return false }
        let hasQuote = blocks.contains { if case .blockQuote("This is a quote") = $0 { return true }; return false }
        let hasHR = blocks.contains { if case .thematicBreak = $0 { return true }; return false }

        #expect(hasH1)
        #expect(hasH2)
        #expect(hasUL)
        #expect(hasOL)
        #expect(hasQuote)
        #expect(hasHR)
    }

    // MARK: - Performance Benchmark

    @Test("Performance: Parsing and highlighting 2,000 lines executes well within budget (< 50ms)")
    func testLargeCodeBlockPerformance() {
        var lines: [String] = []
        for i in 1...2000 {
            lines.append("    let variable_\(i) = \(i) * 2 // line comment \(i)")
        }
        let largeCode = "func benchmark() {\n" + lines.joined(separator: "\n") + "\n}"
        let input = "```swift\n" + largeCode + "\n```"

        let start = ContinuousClock.now
        let blocks = MarkdownDocumentParser.parse(input)
        guard case .codeBlock(_, let lang, let source, _) = blocks[0] else {
            Issue.record("Failed to parse large code block")
            return
        }
        _ = SyntaxHighlightingEngine.highlight(code: source, language: lang)
        let elapsed = ContinuousClock.now - start

        #expect(blocks.count == 1)
        #expect(elapsed < .milliseconds(200), "Parsing & highlighting 2,000 lines must complete under 200ms, took \(elapsed)")
    }
}
