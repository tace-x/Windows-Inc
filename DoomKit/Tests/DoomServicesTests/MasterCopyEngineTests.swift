import Testing
import Foundation
import DoomCore
@testable import DoomServices

@MainActor
struct MasterCopyEngineTests {
    private struct FakePerms: PermissionChecking, Sendable {
        let granted: Bool
        func accessibilityState() -> PermissionState { granted ? .granted : .notGranted }
        func isAccessibilityGranted() -> Bool { granted }
        func requestAccessibility() {}
        func openAccessibilitySettings() {}
    }

    private final class MockAcquirer: TextAcquiring {
        var result: Result<SelectedText, TextAcquisitionError>

        init(result: Result<SelectedText, TextAcquisitionError>) {
            self.result = result
        }

        func acquireSelection(copyFallbackEnabled: Bool) async throws(TextAcquisitionError) -> SelectedText {
            switch result {
            case .success(let text):
                return text
            case .failure(let err):
                throw err
            }
        }
    }

    private final class MockClipboard: @unchecked Sendable {
        var content: String?
        var shouldSucceed: Bool = true
        var wasCalled: Bool = false

        func copy(_ text: String) -> Bool {
            wasCalled = true
            if shouldSucceed {
                content = text
                return true
            }
            return false
        }
    }

    @Test("MasterCopyEngine copies valid text to clipboard and returns copied state")
    func validCopy() async {
        let selected = SelectedText(
            value: "Hello, World! 12345",
            characterCount: 19,
            source: SourceApplication(localizedName: "TextEdit", bundleIdentifier: "com.apple.TextEdit"),
            method: .accessibility
        )
        let acquirer = MockAcquirer(result: .success(selected))
        let perms = FakePerms(granted: true)
        let clipboard = MockClipboard()

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        let state = await engine.execute()
        #expect(state == .copied(characterCount: 19))
        #expect(clipboard.content == "Hello, World! 12345")
        #expect(state.statusDescription == "Copied successfully · 19 characters")
    }

    @Test("MasterCopyEngine preserves Malayalam Unicode script and complex indentation")
    func malayalamScriptAndIndentation() async {
        let malayalam = """
        ഫംഗ്ഷൻ test() {
            നമസ്കാരം("ലോകം");
        \tതിരികെ 100;
        }
        """
        let selected = SelectedText(
            value: malayalam,
            characterCount: malayalam.count,
            source: SourceApplication(localizedName: "Xcode", bundleIdentifier: "com.apple.dt.Xcode"),
            method: .accessibility
        )
        let acquirer = MockAcquirer(result: .success(selected))
        let perms = FakePerms(granted: true)
        let clipboard = MockClipboard()

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        let state = await engine.execute()
        #expect(state == .copied(characterCount: malayalam.count))
        #expect(clipboard.content == malayalam)
    }

    @Test("MasterCopyEngine handles empty selection without overwriting clipboard")
    func emptySelection() async {
        let acquirer = MockAcquirer(result: .failure(.emptySelection))
        let perms = FakePerms(granted: true)
        let clipboard = MockClipboard()

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        let state = await engine.execute()
        #expect(state == .noSelection)
        #expect(clipboard.wasCalled == false)
        #expect(state.statusDescription == "No text selected")
    }

    @Test("MasterCopyEngine handles oversized selection")
    func oversizedSelection() async {
        let acquirer = MockAcquirer(result: .failure(.tooLong(count: 25000, limit: 20000)))
        let perms = FakePerms(granted: true)
        let clipboard = MockClipboard()

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        let state = await engine.execute()
        #expect(state == .selectionTooLarge(characterCount: 25000, limit: 20000))
        #expect(clipboard.wasCalled == false)
    }

    @Test("MasterCopyEngine handles permission denied")
    func permissionDenied() async {
        let selected = SelectedText(
            value: "Some text",
            characterCount: 9,
            source: SourceApplication(localizedName: "Safari", bundleIdentifier: "com.apple.Safari"),
            method: .accessibility
        )
        let acquirer = MockAcquirer(result: .success(selected))
        let perms = FakePerms(granted: false)
        let clipboard = MockClipboard()

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        let state = await engine.execute()
        #expect(state == .permissionDenied)
        #expect(clipboard.wasCalled == false)
    }

    @Test("MasterCopyEngine handles clipboard write failure")
    func clipboardFailure() async {
        let selected = SelectedText(
            value: "Test",
            characterCount: 4,
            source: SourceApplication(localizedName: "Safari", bundleIdentifier: "com.apple.Safari"),
            method: .accessibility
        )
        let acquirer = MockAcquirer(result: .success(selected))
        let perms = FakePerms(granted: true)
        let clipboard = MockClipboard()
        clipboard.shouldSucceed = false

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        let state = await engine.execute()
        #expect(state == .failed(reason: "Clipboard write failed"))
    }

    @Test("MasterCopyEngine handles unsupported selection and editor unavailable")
    func unsupportedAndEditorSelection() async {
        let acquirer = MockAcquirer(result: .failure(.editorSelectionUnavailable))
        let perms = FakePerms(granted: true)
        let clipboard = MockClipboard()

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        let state = await engine.execute()
        #expect(state == .unsupportedSelection(reason: "Editor selection unavailable"))
        #expect(clipboard.wasCalled == false)
    }

    @Test("MasterCopyEngine records full state transitions via onStateChanged")
    func stateTransitions() async {
        let selected = SelectedText(
            value: "Code snippet",
            characterCount: 12,
            source: SourceApplication(localizedName: "Terminal", bundleIdentifier: "com.apple.Terminal"),
            method: .accessibility
        )
        let acquirer = MockAcquirer(result: .success(selected))
        let perms = FakePerms(granted: true)
        let clipboard = MockClipboard()

        let engine = MasterCopyEngine(
            textAcquirer: acquirer,
            permissions: perms,
            copyToClipboard: { text in
                clipboard.copy(text)
            }
        )

        var observedStates: [MasterCopyState] = []
        engine.onStateChanged = { newState in
            observedStates.append(newState)
        }

        let finalState = await engine.execute()
        #expect(finalState == .success(characterCount: 12))
        #expect(observedStates == [
            .acquiringSelection,
            .copying,
            .success(characterCount: 12)
        ])
    }

    @Test("MasterCopyState provides correct status descriptions across all states")
    func statusDescriptions() {
        #expect(MasterCopyState.idle.statusDescription == "Ready")
        #expect(MasterCopyState.acquiringSelection.statusDescription == "Reading selection…")
        #expect(MasterCopyState.copying.statusDescription == "Copying to clipboard…")
        #expect(MasterCopyState.success(characterCount: 42).statusDescription == "Copied successfully · 42 characters")
        #expect(MasterCopyState.noSelection.statusDescription == "No text selected")
        #expect(MasterCopyState.permissionDenied.statusDescription == "Accessibility permission needed")
        #expect(MasterCopyState.selectionTooLarge(characterCount: 50000, limit: 20000).statusDescription.contains("Selection too large"))
        #expect(MasterCopyState.unsupportedSelection(reason: "No window").statusDescription == "Selection not supported: No window")
        #expect(MasterCopyState.clipboardFailure(reason: "Timeout").statusDescription == "Clipboard copy failed: Timeout")
    }
}
