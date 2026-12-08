import Testing
import Foundation
@testable import DoomCore

@Suite("AUTO Mode Core Tests")
@MainActor
struct AutoModeCoreTests {

    @Test("Start marker parser: no marker starts from character zero and preserves whitespace/newlines/Unicode")
    func testParserWithoutMarker() {
        let input = "  Hello, DOOM!\nLine 2 · 🚀 മലയാളം\tOK  "
        let parsed = AutoStartMarkerParser.parse(input)

        #expect(parsed.isValidToStart == true)
        #expect(parsed.hasMarker == false)
        #expect(parsed.markerCount == 0)
        #expect(parsed.skippedPrefixCount == 0)
        #expect(parsed.startOffset == 0)
        #expect(parsed.validationIssue == nil)
        #expect(String(parsed.outputCharacters) == input)
    }

    @Test("Start marker parser: single marker skips prefix and never includes marker in output")
    func testParserWithSingleMarker() {
        let input = "This content will be skipped. |This is where output begins."
        let parsed = AutoStartMarkerParser.parse(input)

        #expect(parsed.isValidToStart == true)
        #expect(parsed.hasMarker == true)
        #expect(parsed.markerCount == 1)
        #expect(parsed.skippedPrefixCount == 30)
        #expect(parsed.startOffset == 31)
        #expect(parsed.validationIssue == nil)
        #expect(String(parsed.outputCharacters) == "This is where output begins.")
        #expect(!parsed.outputCharacters.contains("|"))
    }

    @Test("Start marker parser: multiple markers produce clear validation error and prevent start")
    func testParserWithMultipleMarkers() {
        let input = "Prefix | middle | suffix"
        let parsed = AutoStartMarkerParser.parse(input)

        #expect(parsed.isValidToStart == false)
        #expect(parsed.markerCount == 2)
        #expect(parsed.validationIssue == .multipleMarkers(count: 2))
        #expect(parsed.outputCharacters.isEmpty)
    }

    @Test("Start marker parser: marker at end of text warns no remaining output")
    func testParserWithTrailingMarker() {
        let parsed = AutoStartMarkerParser.parse("Everything skipped |")

        #expect(parsed.isValidToStart == false)
        #expect(parsed.markerCount == 1)
        #expect(parsed.validationIssue == .noRemainingOutputAfterMarker)
    }

    @Test("AutoTypingEngine: exact 1-keypress-to-1-character replacement, STOP/START resume, RESTART, and completion")
    func testEngineStepByStepAndProgress() {
        let engine = AutoTypingEngine(rawText: "Skip me|Hello!\n🚀")

        #expect(engine.status == .stopped)
        #expect(engine.progress.currentOutputIndex == 0)
        #expect(engine.progress.totalOutputCount == 8) // "Hello!\n🚀"

        // Consume while stopped must produce nothing
        #expect(engine.consumeNextCharacter() == nil)

        // Start
        let startResult = engine.start()
        if case .success = startResult {} else { Issue.record("Expected start success") }
        #expect(engine.status == .active)

        // Type 3 characters one by one
        #expect(engine.consumeNextCharacter()?.character == "H")
        #expect(engine.consumeNextCharacter()?.character == "e")
        #expect(engine.consumeNextCharacter()?.character == "l")
        #expect(engine.progress.currentOutputIndex == 3)
        #expect(engine.status == .active)

        // Stop preserves progress
        engine.stop()
        #expect(engine.status == .stopped)
        #expect(engine.progress.currentOutputIndex == 3)
        #expect(engine.consumeNextCharacter() == nil)

        // Resume continues cleanly without duplicating or skipping "l" or "o"
        if case .success = engine.start() {} else { Issue.record("Expected resume success") }
        #expect(engine.consumeNextCharacter()?.character == "l")
        #expect(engine.consumeNextCharacter()?.character == "o")
        #expect(engine.progress.currentOutputIndex == 5)

        // Complete remaining 3 characters
        #expect(engine.consumeNextCharacter()?.character == "!")
        #expect(engine.consumeNextCharacter()?.character == "\n")
        let last = engine.consumeNextCharacter()
        #expect(last?.character == "🚀")
        #expect(last?.didComplete == true)
        #expect(engine.status == .completed)
        #expect(engine.progress.isCompleted == true)
        #expect(engine.canStart == false)

        // Must NOT auto-restart
        #expect(engine.consumeNextCharacter() == nil)

        // Restart returns cleanly to marker without including '|'
        engine.restart()
        #expect(engine.status == .stopped)
        #expect(engine.progress.currentOutputIndex == 0)
        #expect(engine.canStart == true)
        if case .success = engine.start() {} else { Issue.record("Expected restart-start success") }
        #expect(engine.consumeNextCharacter()?.character == "H")
    }

    @Test("AutoTypingEngine: editing text while active safely pauses and validates updated text")
    func testEditWhileActivePausesSafely() {
        let engine = AutoTypingEngine(rawText: "A|BCDE")
        if case .success = engine.start() {} else { Issue.record("Expected start success") }
        #expect(engine.consumeNextCharacter()?.character == "B")
        #expect(engine.progress.currentOutputIndex == 1)

        // User edits text while active -> must pause immediately
        let didPause = engine.updateText("A|BCDEF")
        #expect(didPause == true)
        #expect(engine.status == .pausedDueToTextChange)
        #expect(engine.progress.currentOutputIndex == 1)

        // Editing to introduce invalid multiple markers blocks resume
        _ = engine.updateText("A|BC|DEF")
        #expect(engine.validationIssue == .multipleMarkers(count: 2))
        #expect(engine.canStart == false)
        if case .failure(let issue) = engine.start() {
            #expect(issue == .multipleMarkers(count: 2))
        } else {
            Issue.record("Expected failure when multiple markers exist")
        }

        // Fixing extra marker allows resuming
        _ = engine.updateText("A|BCDEF")
        #expect(engine.canStart == true)
        if case .success = engine.start() {} else { Issue.record("Expected start success after fixing marker") }
        #expect(engine.status == .active)
    }

    @Test("AutoTypingEngine: CRLF line breaks count as single newline grapheme cluster step")
    func testCRLFHandling() {
        let engine = AutoTypingEngine(rawText: "A\r\nB")
        if case .success = engine.start() {} else { Issue.record("Expected start success") }
        #expect(engine.consumeNextCharacter()?.character == "A")
        let nl = engine.consumeNextCharacter()
        #expect(nl?.character == "\r\n")
        #expect(engine.consumeNextCharacter()?.character == "B")
        #expect(engine.status == .completed)
    }

    @Test("IndentationCleaner removes leading 4-space Python and 2-space JS indentation and nested blocks")
    func testIndentationCleanerPythonAndJavaScript() {
        let python = """
            def hello():
                name = "DOOM"
                if name:
                    print(name)
        """
        let expectedPython = """
        def hello():
        name = "DOOM"
        if name:
        print(name)
        """
        #expect(IndentationCleaner.clean(python) == expectedPython)

        let javascript = """
          function greet(user) {
            if (user) {
              return user + "!";
            }
          }
        """
        let expectedJS = """
        function greet(user) {
        if (user) {
        return user + "!";
        }
        }
        """
        #expect(IndentationCleaner.clean(javascript) == expectedJS)
    }

    @Test("IndentationCleaner handles tabs, mixed tabs/spaces, blank lines, CRLF, and unindented text")
    func testIndentationCleanerTabsMixedBlankAndUnindented() {
        let tabbed = "\t\tfunc run() {\n\t\t  \treturn 42\n\t}"
        #expect(IndentationCleaner.clean(tabbed) == "func run() {\nreturn 42\n}")

        let blankPreserved = "    alpha\n\n    \n        beta\n"
        #expect(IndentationCleaner.clean(blankPreserved) == "alpha\n\n\nbeta\n")

        let crlf = "    line1\r\n        line2\r\n"
        #expect(IndentationCleaner.clean(crlf) == "line1\r\nline2\r\n")

        let alreadyClean = "lineA\nlineB   trailing"
        #expect(IndentationCleaner.clean(alreadyClean) == alreadyClean)
        #expect(IndentationCleaner.clean("") == "")
    }

    @Test("IndentationCleaner preserves | start marker, multiline comments, and spaces inside string literals")
    func testIndentationCleanerMarkerCommentsAndStrings() {
        let marked = """
            import os

            |def main():
                    print("DOOM")
        """
        let expectedMarked = """
        import os

        |def main():
        print("DOOM")
        """
        let cleaned = IndentationCleaner.clean(marked)
        #expect(cleaned == expectedMarked)

        let parsed = AutoStartMarkerParser.parse(cleaned)
        #expect(parsed.isValidToStart == true)
        #expect(parsed.hasMarker == true)
        #expect(parsed.markerCount == 1)
        #expect(String(parsed.outputCharacters) == "def main():\nprint(\"DOOM\")")

        let commentsAndStrings = "    /*\n     * comment line\n     */\n        let s = \"   leading spaces inside string\""
        let expectedCS = "/*\n* comment line\n*/\nlet s = \"   leading spaces inside string\""
        #expect(IndentationCleaner.clean(commentsAndStrings) == expectedCS)
    }

    @Test("AutoTypingEngine supports immediate pause, index/marker preservation on resume, and terminal cancel")
    func testEnginePauseAndCancelSemantics() {
        let engine = AutoTypingEngine(rawText: "Hdr|ABCD")
        if case .success = engine.start() {} else { Issue.record("Expected start success") }
        #expect(engine.consumeNextCharacter()?.character == "A")
        #expect(engine.consumeNextCharacter()?.character == "B")
        #expect(engine.progress.currentOutputIndex == 2)

        // Immediate pause preserves exact index, marker, and text and blocks further output
        engine.pause()
        #expect(engine.status == .paused)
        #expect(engine.progress.currentOutputIndex == 2)
        #expect(engine.rawText == "Hdr|ABCD")
        #expect(engine.parsedResult.hasMarker == true)
        #expect(engine.consumeNextCharacter() == nil)
        #expect(engine.canStart == true)

        // Resuming continues at "C" (never restarts or skips)
        if case .success = engine.start() {} else { Issue.record("Expected resume success") }
        #expect(engine.consumeNextCharacter()?.character == "C")
        #expect(engine.progress.currentOutputIndex == 3)

        // Cancel locks execution until explicit restart or text edit
        engine.cancel()
        #expect(engine.status == .cancelled)
        #expect(engine.canStart == false)
        #expect(engine.consumeNextCharacter() == nil)
        #expect(engine.rawText == "Hdr|ABCD")

        engine.restart()
        #expect(engine.status == .stopped)
        #expect(engine.progress.currentOutputIndex == 0)
        #expect(engine.canStart == true)

        #expect(AutoExecutionState.ready.displayTitle == "READY")
        #expect(AutoExecutionState.running.displayTitle == "RUNNING")
        #expect(AutoExecutionState.paused.displayTitle == "PAUSED")
        #expect(AutoExecutionState.completed.displayTitle == "COMPLETED")
        #expect(AutoExecutionState.cancelled.displayTitle == "CANCELLED")
        #expect(AutoExecutionState.error.displayTitle == "ERROR")
    }
}
