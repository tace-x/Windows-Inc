import Testing
import Foundation
#if canImport(AppKit) && canImport(WebKit)
import AppKit
import WebKit
@testable import DoomCore
@testable import DoomFeatures

@Suite("DoomPanel Native Copy & Paste Integration Tests", .serialized)
struct DoomPanelCopyPasteTests {

    @MainActor
    @Test("PanelController showStatusNotice with showPanelIfHidden=false preserves hidden panel state")
    func testNonDisruptiveStatusNoticePreservesHiddenVisibility() {
        let controller = PanelController()
        #expect(controller.isVisible == false)

        let notice = PanelStatusNotice(message: "Clipboard is empty — nothing to paste", style: .info)
        controller.showStatusNotice(notice, showPanelIfHidden: false, autoDismissAfter: nil)

        #expect(controller.statusNotice == notice)
        #expect(controller.isVisible == false)
    }

    @MainActor
    @Test("DoomPanel routes Command+C and Command+V to AutoPlainTextView and rejects invalid empty paste")
    func testDoomPanelLocalPasteValidationAndAutoPlainTextView() {
        let panel = DoomPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 320))
        let textView = AutoPlainTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 200))
        textView.string = "Initial line\nSecond line"
        panel.contentView = textView
        panel.makeFirstResponder(textView)

        var recordedExpectation: PasteInputExpectation?
        let shouldPermitPaste = false
        panel.onLocalPasteValidation = { expectation in
            recordedExpectation = expectation
            return shouldPermitPaste ? .nativePlainText : .reject(.emptyClipboard)
        }

        let pasteEvent = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: 0,
            windowNumber: panel.windowNumber,
            context: nil,
            characters: "v",
            charactersIgnoringModifiers: "v",
            isARepeat: false,
            keyCode: 9
        )!

        let consumedWhenBlocked = panel.performKeyEquivalent(with: pasteEvent)
        #expect(consumedWhenBlocked == true)
        #expect(recordedExpectation == .plainTextOnly)
        #expect(textView.string == "Initial line\nSecond line")
    }

    @MainActor
    @Test("DoomPanel performKeyEquivalent executes native copy/paste inside WKWebView and respects blocked sites")
    func testWKWebViewCopyPasteAndBlockedRestrictions() async throws {
        let pb = NSPasteboard.general
        let savedString = pb.string(forType: .string)
        defer {
            pb.clearContents()
            if let savedString {
                pb.setString(savedString, forType: .string)
            }
        }

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 420, height: 300), configuration: config)
        let panel = DoomPanel(contentRect: NSRect(x: 100, y: 100, width: 420, height: 300))
        panel.contentView = webView
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(webView)
        panel.currentPasteExpectationProvider = { .richOrWebContent }
        panel.onLocalPasteValidation = { _ in .nativeRichOrDefault }

        // 1. Permitted textarea copy & multiline Unicode paste
        let html = """
        <textarea id="allow"></textarea>
        <div id="richEditor" contenteditable="true"></div>
        <textarea id="blockPaste" onpaste="event.preventDefault()">KEEP_ME</textarea>
        <p id="blockCopy" oncopy="event.preventDefault()">SECRET_BLOCKED</p>
        """
        webView.loadHTMLString(html, baseURL: nil)
        try await Task.sleep(for: .milliseconds(500))

        let multilineUnicode = "Line 1\n    IndentedLine2 · മലയാളം 🚀"
        pb.clearContents()
        pb.setString(multilineUnicode, forType: .string)

        _ = try await webView.evaluateJavaScript("document.getElementById('allow').focus();")
        let pasteEvent = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: 0,
            windowNumber: panel.windowNumber,
            context: nil,
            characters: "v",
            charactersIgnoringModifiers: "v",
            isARepeat: false,
            keyCode: 9
        )!
        #expect(panel.performKeyEquivalent(with: pasteEvent) == true)
        try await Task.sleep(for: .milliseconds(250))

        let pastedIntoAllow = try await webView.evaluateJavaScript("document.getElementById('allow').value") as? String
        #expect(pastedIntoAllow == multilineUnicode)

        // 2. Native copy of selected multiline text
        _ = try await webView.evaluateJavaScript("document.getElementById('allow').select();")
        pb.clearContents()
        let initialCount = pb.changeCount
        let copyEvent = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: 0,
            windowNumber: panel.windowNumber,
            context: nil,
            characters: "c",
            charactersIgnoringModifiers: "c",
            isARepeat: false,
            keyCode: 8
        )!
        #expect(panel.performKeyEquivalent(with: copyEvent) == true)
        try await Task.sleep(for: .milliseconds(200))
        #expect(pb.changeCount != initialCount)
        #expect(pb.string(forType: .string) == multilineUnicode)

        // 3. Site blocking paste: event routed normally without circumvention
        _ = try await webView.evaluateJavaScript("document.getElementById('blockPaste').focus();")
        #expect(panel.performKeyEquivalent(with: pasteEvent) == true)
        try await Task.sleep(for: .milliseconds(200))
        let blockedValue = try await webView.evaluateJavaScript("document.getElementById('blockPaste').value") as? String
        #expect(blockedValue == "KEEP_ME")

        // 4. Site blocking copy: changeCount does not increment and stale clipboard stays isolated
        pb.clearContents()
        pb.setString("STALE_VALUE", forType: .string)
        let staleCount = pb.changeCount
        _ = try await webView.evaluateJavaScript("""
        var r = document.createRange();
        r.selectNodeContents(document.getElementById('blockCopy'));
        var s = window.getSelection(); s.removeAllRanges(); s.addRange(r);
        """)
        _ = panel.performKeyEquivalent(with: copyEvent)
        try await Task.sleep(for: .milliseconds(200))
        #expect(pb.changeCount == staleCount)
        #expect(pb.string(forType: .string) == "STALE_VALUE")

        // 5. Smart Paste Preserve Formatting vs Plain Text in contenteditable without modifying clipboard
        pb.clearContents()
        pb.setString("<b>RichBold</b>", forType: .html)
        pb.setString("RichBold", forType: .string)
        let richCount = pb.changeCount

        panel.onLocalPasteValidation = { _ in .nativeRichOrDefault }
        _ = try await webView.evaluateJavaScript("document.getElementById('richEditor').focus();")
        #expect(panel.performKeyEquivalent(with: pasteEvent) == true)
        try await Task.sleep(for: .milliseconds(250))
        let htmlWithFormatting = try await webView.evaluateJavaScript("document.getElementById('richEditor').innerHTML") as? String
        #expect(htmlWithFormatting?.contains("RichBold") == true)
        #expect(htmlWithFormatting?.contains("<b") == true)
        #expect(pb.changeCount == richCount)

        panel.onLocalPasteValidation = { _ in .nativePlainText }
        _ = try await webView.evaluateJavaScript("document.getElementById('richEditor').innerHTML = ''; document.getElementById('richEditor').focus();")
        #expect(panel.performKeyEquivalent(with: pasteEvent) == true)
        try await Task.sleep(for: .milliseconds(250))
        let plainOnlyContent = try await webView.evaluateJavaScript("document.getElementById('richEditor').innerHTML") as? String
        #expect(plainOnlyContent == "RichBold")
        #expect(pb.changeCount == richCount)

        panel.orderOut(nil)
    }
}
#endif
