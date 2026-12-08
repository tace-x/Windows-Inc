import Testing
import Foundation
import AppKit
import ApplicationServices
import DoomCore
@testable import DoomServices

@MainActor
@Suite("ClipboardOperationsCoordinator & AccessibilityPasteInspector Tests")
struct ClipboardOperationsCoordinatorTests {

    private final class MockPerms: PermissionChecking, @unchecked Sendable {
        var granted: Bool
        init(granted: Bool) { self.granted = granted }
        func accessibilityState() -> PermissionState { granted ? .granted : .notGranted }
        func isAccessibilityGranted() -> Bool { granted }
        func requestAccessibility() {}
        func openAccessibilitySettings() {}
    }

    private final class MockAcquirer: TextAcquiring, @unchecked Sendable {
        var result: Result<SelectedText, TextAcquisitionError>
        var richRTFData: Data?
        var fallbackFlagReceived: Bool?

        init(result: Result<SelectedText, TextAcquisitionError>, richRTFData: Data? = nil) {
            self.result = result
            self.richRTFData = richRTFData
        }

        func acquireSelection(copyFallbackEnabled: Bool) async throws(TextAcquisitionError) -> SelectedText {
            fallbackFlagReceived = copyFallbackEnabled
            switch result {
            case .success(let selected): return selected
            case .failure(let error): throw error
            }
        }

        func acquireRichSelection(copyFallbackEnabled: Bool) async throws(TextAcquisitionError) -> SelectedRichText {
            let selected = try await acquireSelection(copyFallbackEnabled: copyFallbackEnabled)
            return SelectedRichText(selectedText: selected, rtfData: richRTFData)
        }
    }

    private final class MockPasteboardItem: PasteboardItemDataProviding, @unchecked Sendable {
        let types: [NSPasteboard.PasteboardType]
        let dataMap: [NSPasteboard.PasteboardType: Data]
        init(types: [NSPasteboard.PasteboardType], dataMap: [NSPasteboard.PasteboardType: Data]) {
            self.types = types
            self.dataMap = dataMap
        }
        func data(forType type: NSPasteboard.PasteboardType) -> Data? { dataMap[type] }
    }

    private final class MockPasteboard: PasteboardProviding {
        var changeCount: Int = 10
        var storedString: String?
        var storedRTFData: Data?
        var hasRich: Bool = false
        var hasImage: Bool = false
        var isAccessDenied: Bool = false
        var writeStringCalled: Bool = false
        var writeRichCalled: Bool = false
        var items: [any PasteboardItemDataProviding] = []
        var restoredSnapshots: [[[NSPasteboard.PasteboardType: Data]]] = []

        func getPasteboardItems() -> [any PasteboardItemDataProviding] { items }
        func clearContents() {
            storedString = nil
            storedRTFData = nil
            hasRich = false
            hasImage = false
            items = []
            changeCount += 1
        }
        func writeSnapshot(_ snapshot: [[NSPasteboard.PasteboardType: Data]]) {
            restoredSnapshots.append(snapshot)
            if let firstString = snapshot.first?[.string], let s = String(data: firstString, encoding: .utf8) {
                storedString = s
            }
            changeCount += 1
        }
        func writeString(_ value: String) -> Bool {
            writeStringCalled = true
            storedString = value
            changeCount += 1
            return true
        }
        func writeRichText(plainText: String, rtfData: Data?) -> Bool {
            writeRichCalled = true
            if let rtfData, !rtfData.isEmpty {
                storedRTFData = rtfData
                hasRich = true
            }
            return writeString(plainText)
        }
        func readString() -> String? { storedString }
        func inspectRepresentations() -> ClipboardRepresentationSummary {
            ClipboardRepresentationSummary(
                hasPlainText: !(storedString?.isEmpty ?? true),
                hasRichText: hasRich,
                hasFileURL: false,
                hasImage: hasImage,
                isConcealedOrTransient: false
            )
        }
        func inspectContentKind() -> ClipboardContentKind {
            if let s = storedString, !s.isEmpty {
                return .text(
                    characterCount: s.count,
                    isMultiline: s.contains("\n") || s.contains("\r"),
                    containsNonASCII: !s.allSatisfy(\.isASCII)
                )
            }
            if hasImage {
                return .nonText(hasImage: true, hasFileURL: false)
            }
            return .empty
        }
    }

    private final class MockPasteInspector: AccessibilityPasteInspecting, @unchecked Sendable {
        var snapshots: [AXFocusPasteSnapshot?] = []
        private var index = 0

        init(snapshots: [AXFocusPasteSnapshot?]) {
            self.snapshots = snapshots
        }

        func captureFocusedSnapshot(for pid: pid_t) -> AXFocusPasteSnapshot? {
            guard index < snapshots.count else { return snapshots.last ?? nil }
            let val = snapshots[index]
            index += 1
            return val
        }
    }

    @Test("Command+C leaves native copy untouched when target app already updated clipboard")
    func testNativeExternalCopyPreserved() async {
        let pb = MockPasteboard()
        pb.storedString = "Native copy result"
        let acquirer = MockAcquirer(result: .failure(.emptySelection))
        let perms = MockPerms(granted: true)

        let coordinator = ClipboardOperationsCoordinator(
            textAcquirer: acquirer,
            permissions: perms,
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (101, "com.apple.TextEdit", "TextEdit") }
        )

        pb.changeCount = 11 // Target app incremented changeCount after initialChangeCount=10
        let outcome = await coordinator.handleCopyShortcut(initialChangeCount: 10, settleAttempts: 1, stepNanoseconds: 1_000_000)

        #expect(outcome == .copiedByTargetApp(characterCount: 18))
        #expect(pb.writeStringCalled == false)
        #expect(pb.storedString == "Native copy result")
    }

    @Test("Command+C acquires multiline selection via Accessibility when website blocked native copy")
    func testAccessibilityFallbackOnBlockedNativeCopy() async {
        let pb = MockPasteboard()
        pb.storedString = "STALE_CLIPBOARD"
        let multiline = "Line 1\n    Line 2 🚀\nLine 3"
        let selected = SelectedText(
            value: multiline,
            characterCount: multiline.count,
            source: SourceApplication(localizedName: "Safari", bundleIdentifier: "com.apple.Safari"),
            method: .accessibility
        )
        let acquirer = MockAcquirer(result: .success(selected))
        let perms = MockPerms(granted: true)

        let coordinator = ClipboardOperationsCoordinator(
            textAcquirer: acquirer,
            permissions: perms,
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (202, "com.apple.Safari", "Safari") }
        )

        let outcome = await coordinator.handleCopyShortcut(initialChangeCount: 10, settleAttempts: 1, stepNanoseconds: 1_000_000)
        #expect(acquirer.fallbackFlagReceived == false) // Never recursively posts Cmd+C
        #expect(outcome == .copiedViaAccessibility(characterCount: multiline.count, preservedFormatting: false))
        #expect(pb.storedString == multiline)

        // Rich RTF preservation via Accessibility when exposed
        let attr = NSMutableAttributedString(string: multiline)
        attr.addAttribute(.font, value: NSFont.boldSystemFont(ofSize: 13), range: NSRange(location: 0, length: 4))
        let rtfData = AccessibilitySelectionReader.extractRTFData(from: attr, matchingPlainTextCount: multiline.count)
        #expect(rtfData != nil)
        let richAcquirer = MockAcquirer(result: .success(selected), richRTFData: rtfData)
        let richCoordinator = ClipboardOperationsCoordinator(
            textAcquirer: richAcquirer,
            permissions: perms,
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (101, "com.apple.TextEdit", "TextEdit") }
        )
        let richOutcome = await richCoordinator.handleCopyShortcut(initialChangeCount: pb.changeCount, settleAttempts: 1, stepNanoseconds: 1_000_000)
        #expect(richOutcome == .copiedViaAccessibility(characterCount: multiline.count, preservedFormatting: true))
        #expect(pb.storedRTFData == rtfData)
    }

    @Test("Smart Paste prepareLocalSmartPaste preserves clipboard unnecessarily and cleans/restores safely in Clean Text mode")
    func testSmartPasteModesAndTemporaryClipboardRestoration() async throws {
        let pb = MockPasteboard()
        let coordinator = ClipboardOperationsCoordinator(
            textAcquirer: MockAcquirer(result: .failure(.emptySelection)),
            permissions: MockPerms(granted: true),
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (101, "com.tace.doom", "DOOM") }
        )

        // 1. Automatic / Preserve Formatting / Plain Text never write or overwrite clipboard
        let dirty = "  \u{200B}Bold   text\u{00A0} "
        pb.storedString = dirty
        pb.hasRich = true
        pb.items = [
            MockPasteboardItem(types: [.string, .rtf], dataMap: [.string: Data(dirty.utf8), .rtf: Data("{\\rtf1}".utf8)])
        ]
        #expect(coordinator.prepareLocalSmartPaste(for: .richOrWebContent, mode: .automatic) == .nativeRichOrDefault)
        #expect(coordinator.prepareLocalSmartPaste(for: .richOrWebContent, mode: .preserveFormatting) == .nativeRichOrDefault)
        #expect(coordinator.prepareLocalSmartPaste(for: .richOrWebContent, mode: .plainText) == .nativePlainText)
        #expect(pb.writeStringCalled == false)

        // 2. Clean Text writes cleaned text transiently and restores original rich snapshot
        let directive = coordinator.prepareLocalSmartPaste(
            for: .richOrWebContent,
            mode: .cleanText,
            restoreDelayNanoseconds: 30_000_000
        )
        #expect(directive == .nativePlainText)
        #expect(pb.writeStringCalled == true)
        #expect(pb.storedString == "Bold text")

        try await Task.sleep(for: .milliseconds(80))
        #expect(pb.restoredSnapshots.count == 1)
        #expect(pb.storedString == dirty)
    }

    @Test("Command+C enforces 20,000-character limit and never overwrites stale clipboard on failure")
    func testLimitAndMissingPermissionPreserveClipboard() async {
        let pb = MockPasteboard()
        pb.storedString = "PRIOR_STALE"

        // Over 20k limit
        let overLimitAcquirer = MockAcquirer(result: .failure(.tooLong(count: 25_000, limit: 20_000)))
        let coordinatorOverLimit = ClipboardOperationsCoordinator(
            textAcquirer: overLimitAcquirer,
            permissions: MockPerms(granted: true),
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (202, "com.apple.Safari", "Safari") }
        )
        let overOutcome = await coordinatorOverLimit.handleCopyShortcut(initialChangeCount: 10, settleAttempts: 1, stepNanoseconds: 1_000_000)
        #expect(overOutcome == .selectionTooLarge(characterCount: 25_000, limit: 20_000))
        #expect(pb.writeStringCalled == false)
        #expect(pb.storedString == "PRIOR_STALE")

        // Missing Accessibility permission
        let missingPermCoordinator = ClipboardOperationsCoordinator(
            textAcquirer: overLimitAcquirer,
            permissions: MockPerms(granted: false),
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (202, "com.apple.Safari", "Safari") }
        )
        let deniedOutcome = await missingPermCoordinator.handleCopyShortcut(initialChangeCount: 10, settleAttempts: 1, stepNanoseconds: 1_000_000)
        #expect(deniedOutcome == .permissionDenied)
        #expect(pb.writeStringCalled == false)
    }

    @Test("Command+C inside DOOM own app with blocked site never returns stale clipboard")
    func testOwnAppBlockedCopyDoesNotReturnStaleClipboard() async {
        let pb = MockPasteboard()
        pb.storedString = "STALE"
        let coordinator = ClipboardOperationsCoordinator(
            textAcquirer: MockAcquirer(result: .failure(.ownApplication)),
            permissions: MockPerms(granted: true),
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (100, "com.tace.doom", "DOOM") }
        )

        let outcome = await coordinator.handleCopyShortcut(initialChangeCount: 10, isLocalOwnApp: true, settleAttempts: 1, stepNanoseconds: 1_000_000)
        #expect(outcome == .emptyOrBlocked(reason: "Nothing copied — no text selected or website restricted copying", isOwnApp: true))
        #expect(pb.writeStringCalled == false)
    }

    @Test("Command+V reports empty clipboard, Unicode/multiline acceptance, and blocked paste cleanly")
    func testPasteValidationAndBlockedDetection() async {
        let pb = MockPasteboard()
        let coordinatorEmpty = ClipboardOperationsCoordinator(
            textAcquirer: MockAcquirer(result: .failure(.emptySelection)),
            permissions: MockPerms(granted: true),
            pasteboard: pb,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (303, "com.google.Chrome", "Chrome") }
        )
        let emptyOutcome = await coordinatorEmpty.handlePasteShortcut(
            isLocalOwnApp: false,
            targetExpectation: .externalFocusedElement,
            settleNanoseconds: 1_000_000
        )
        #expect(emptyOutcome == .emptyClipboard)

        // Non-text rejected for plain-text input
        pb.hasImage = true
        let imagePlainTextOutcome = await coordinatorEmpty.handlePasteShortcut(
            isLocalOwnApp: true,
            targetExpectation: .plainTextOnly,
            settleNanoseconds: 1_000_000
        )
        #expect(imagePlainTextOutcome == .unsuitableContent(reason: "Clipboard does not contain plain text for the focused input"))

        // Multiline Unicode text accepted for writable external field (even if passive observer captures post-paste snapshot)
        let sample = "Line1\nമലയാളം 🚀"
        pb.hasImage = false
        pb.storedString = sample
        let alreadyUpdatedSnapshot = AXFocusPasteSnapshot(
            role: kAXTextAreaRole as String,
            isEnabled: true,
            isValueSettable: true,
            characterCount: sample.count,
            selectedLength: 0,
            valueHash: sample.hashValue
        )
        let acceptedCoordinator = ClipboardOperationsCoordinator(
            textAcquirer: MockAcquirer(result: .failure(.emptySelection)),
            permissions: MockPerms(granted: true),
            pasteboard: pb,
            pasteInspector: MockPasteInspector(snapshots: [alreadyUpdatedSnapshot]),
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (303, "com.apple.TextEdit", "TextEdit") }
        )
        let okOutcome = await acceptedCoordinator.handlePasteShortcut(
            isLocalOwnApp: false,
            targetExpectation: .externalFocusedElement,
            settleNanoseconds: 1_000_000
        )
        #expect(okOutcome == .completed(contentKind: .text(characterCount: sample.count, isMultiline: true, containsNonASCII: true)))

        // Read-only external text field reported cleanly
        let readOnlyInspector = MockPasteInspector(snapshots: [
            AXFocusPasteSnapshot(role: kAXTextFieldRole as String, isEnabled: true, isValueSettable: false, characterCount: 6, selectedLength: 0, valueHash: "LOCKED".hashValue)
        ])
        let readOnlyCoordinator = ClipboardOperationsCoordinator(
            textAcquirer: MockAcquirer(result: .failure(.emptySelection)),
            permissions: MockPerms(granted: true),
            pasteboard: pb,
            pasteInspector: readOnlyInspector,
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (303, "com.apple.Safari", "Safari") }
        )
        let readOnlyOutcome = await readOnlyCoordinator.handlePasteShortcut(
            isLocalOwnApp: false,
            targetExpectation: .externalFocusedElement,
            settleNanoseconds: 1_000_000
        )
        #expect(readOnlyOutcome == .blockedOrReadOnly(reason: "Focused field is read-only — paste blocked"))

        // Explicit synchronous pre-paste snapshot detects rejected paste when field remains unchanged with 0 selection
        let unchangedSnap = AXFocusPasteSnapshot(role: kAXTextFieldRole as String, isEnabled: true, isValueSettable: true, characterCount: 6, selectedLength: 0, valueHash: "BEFORE".hashValue)
        let blockedCoordinator = ClipboardOperationsCoordinator(
            textAcquirer: MockAcquirer(result: .failure(.emptySelection)),
            permissions: MockPerms(granted: true),
            pasteboard: pb,
            pasteInspector: MockPasteInspector(snapshots: [unchangedSnap]),
            ownBundleIdentifier: "com.tace.doom",
            frontmostAppProvider: { (303, "com.apple.Safari", "Safari") }
        )
        let blockedOutcome = await blockedCoordinator.handlePasteShortcut(
            isLocalOwnApp: false,
            targetExpectation: .externalFocusedElement,
            prePasteSnapshot: unchangedSnap,
            settleNanoseconds: 1_000_000
        )
        #expect(blockedOutcome == .blockedOrReadOnly(reason: "Paste was blocked or not accepted by the focused input"))
    }
}
