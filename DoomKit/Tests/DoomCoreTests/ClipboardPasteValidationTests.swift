import Testing
import Foundation
@testable import DoomCore

@Suite("Clipboard Paste Validation & Domain Tests")
struct ClipboardPasteValidationTests {

    @Test("Empty clipboard is rejected across editable targets without modifying clipboard")
    func testEmptyClipboardValidation() {
        #expect(ClipboardPasteValidator.evaluate(content: .empty, target: .plainTextOnly) == .emptyClipboard)
        #expect(ClipboardPasteValidator.evaluate(content: .empty, target: .richOrWebContent) == .emptyClipboard)
        #expect(ClipboardPasteValidator.evaluate(content: .empty, target: .externalFocusedElement) == .emptyClipboard)
    }

    @Test("Plain text, multiline text, and Unicode text pass validation")
    func testMultilineAndUnicodeSuitability() {
        let singleLine = ClipboardContentKind.text(characterCount: 12, isMultiline: false, containsNonASCII: false)
        let multilineUnicode = ClipboardContentKind.text(characterCount: 84, isMultiline: true, containsNonASCII: true)

        #expect(ClipboardPasteValidator.evaluate(content: singleLine, target: .plainTextOnly) == .suitable)
        #expect(ClipboardPasteValidator.evaluate(content: multilineUnicode, target: .plainTextOnly) == .suitable)
        #expect(ClipboardPasteValidator.evaluate(content: multilineUnicode, target: .richOrWebContent) == .suitable)
        #expect(ClipboardPasteValidator.evaluate(content: multilineUnicode, target: .externalFocusedElement) == .suitable)
    }

    @Test("Non-text content is rejected for plain-text inputs but allowed for rich web inputs")
    func testNonTextSuitability() {
        let imageClipboard = ClipboardContentKind.nonText(hasImage: true, hasFileURL: false)
        #expect(ClipboardPasteValidator.evaluate(content: imageClipboard, target: .plainTextOnly) == .unsupportedContentForPlainTextInput)
        #expect(ClipboardPasteValidator.evaluate(content: imageClipboard, target: .richOrWebContent) == .suitable)
        #expect(ClipboardPasteValidator.evaluate(content: imageClipboard, target: .externalFocusedElement) == .suitable)
    }

    @Test("Read-only target rejects paste clearly")
    func testReadOnlyTargetRejectsPaste() {
        let text = ClipboardContentKind.text(characterCount: 5, isMultiline: false, containsNonASCII: false)
        #expect(ClipboardPasteValidator.evaluate(content: text, target: .readOnly) == .noEditableInput)
    }

    @Test("SmartPasteTextCleaner strips invisible formatting chars, NBSP, excess spaces, and blank-line runs while preserving Unicode and emoji clusters")
    func testSmartPasteTextCleaner() {
        let dirty = " \u{FEFF}\u{200B}Hello   \u{00A0}world\u{00AD}  \r\n\r\n\r\n  മലയാളം  👨‍👩‍👧 \u{202A}test\u{202C}   \n\n  "
        let cleaned = SmartPasteTextCleaner.clean(dirty)
        #expect(cleaned == "Hello world\n\nമലയാളം 👨‍👩‍👧 test")
    }

    @Test("SmartPastePlanner resolves Automatic, Plain Text, Preserve Formatting, and Clean Text across target types")
    func testSmartPastePlannerModes() {
        let textContent = ClipboardContentKind.text(characterCount: 10, isMultiline: true, containsNonASCII: false)
        let richRep = ClipboardRepresentationSummary(hasPlainText: true, hasRichText: true)
        let imageRep = ClipboardRepresentationSummary(hasPlainText: false, hasRichText: false, hasImage: true)
        let imageContent = ClipboardContentKind.nonText(hasImage: true, hasFileURL: false)

        // Rich HTML on Web target
        #expect(SmartPastePlanner.resolve(mode: .automatic, content: textContent, representations: richRep, target: .richOrWebContent) == .executeNativeDefault)
        #expect(SmartPastePlanner.resolve(mode: .preserveFormatting, content: textContent, representations: richRep, target: .richOrWebContent) == .executeNativeDefault)
        #expect(SmartPastePlanner.resolve(mode: .plainText, content: textContent, representations: richRep, target: .richOrWebContent) == .executePlainText)
        #expect(SmartPastePlanner.resolve(mode: .cleanText, content: textContent, representations: richRep, target: .richOrWebContent) == .executeCleanedPlainText)

        // Plain-text-only input (AUTO editor) always uses plain or cleaned plain text
        #expect(SmartPastePlanner.resolve(mode: .preserveFormatting, content: textContent, representations: richRep, target: .plainTextOnly) == .executePlainText)
        #expect(SmartPastePlanner.resolve(mode: .automatic, content: imageContent, representations: imageRep, target: .plainTextOnly) == .reject(.unsupportedContentForPlainTextInput))

        // Image clipboard in Plain Text / Clean Text Smart Paste is rejected rather than silently failing
        #expect(SmartPastePlanner.resolve(mode: .automatic, content: imageContent, representations: imageRep, target: .richOrWebContent) == .executeNativeDefault)
        #expect(SmartPastePlanner.resolve(mode: .plainText, content: imageContent, representations: imageRep, target: .richOrWebContent) == .reject(.blockedOrRejected(reason: "Plain Text Smart Paste requires text content on clipboard")))
    }
}
