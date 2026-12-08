import Foundation
import DoomCore
import OSLog

private let opsLogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "copy-paste")

/// Coordinates non-interfering `Command + C` Smart Copy fallback/reporting and `Command + V` Smart Paste validation.
/// Never logs or persists clipboard/selected text and never alters unrelated apps' native clipboard behavior.
@MainActor
public final class ClipboardOperationsCoordinator {
    public typealias FrontmostAppProvider = @Sendable () -> (pid: pid_t, bundleIdentifier: String?, localizedName: String?)?

    private let textAcquirer: any TextAcquiring
    private let permissions: any PermissionChecking
    private let pasteboard: any PasteboardProviding
    private let pasteInspector: any AccessibilityPasteInspecting
    private let ownBundleIdentifier: String?
    private let ownProcessIdentifier: pid_t?
    private let frontmostAppProvider: FrontmostAppProvider
    private var pendingRestoreTask: Task<Void, Never>?

    public init(
        textAcquirer: any TextAcquiring,
        permissions: any PermissionChecking,
        pasteboard: any PasteboardProviding,
        pasteInspector: any AccessibilityPasteInspecting = AccessibilityPasteInspector(),
        ownBundleIdentifier: String?,
        ownProcessIdentifier: pid_t? = nil,
        frontmostAppProvider: @escaping FrontmostAppProvider
    ) {
        self.textAcquirer = textAcquirer
        self.permissions = permissions
        self.pasteboard = pasteboard
        self.pasteInspector = pasteInspector
        self.ownBundleIdentifier = ownBundleIdentifier
        self.ownProcessIdentifier = ownProcessIdentifier
        self.frontmostAppProvider = frontmostAppProvider
    }

    /// Evaluates current clipboard suitability and representations for a specific focused input expectation.
    public func assessClipboard(for target: PasteInputExpectation) -> (content: ClipboardContentKind, suitability: PasteTargetSuitability) {
        let content = pasteboard.inspectContentKind()
        let suitability = ClipboardPasteValidator.evaluate(content: content, target: target)
        return (content, suitability)
    }

    /// Resolves Smart Paste strategy for local DOOM panel inputs without unnecessarily modifying system clipboard contents.
    /// When `.cleanText` requires character normalization, executes an isolated temporary clipboard transform and restores it safely.
    public func prepareLocalSmartPaste(
        for target: PasteInputExpectation,
        mode: SmartPasteMode,
        restoreDelayNanoseconds: UInt64 = 300_000_000
    ) -> LocalPasteDirective {
        let content = pasteboard.inspectContentKind()
        let representations = pasteboard.inspectRepresentations()
        let strategy = SmartPastePlanner.resolve(
            mode: mode,
            content: content,
            representations: representations,
            target: target
        )

        switch strategy {
        case .reject(let suitability):
            return .reject(suitability)
        case .executeNativeDefault:
            return .nativeRichOrDefault
        case .executePlainText:
            return .nativePlainText
        case .executeCleanedPlainText:
            guard let raw = pasteboard.readString() else {
                return representations.hasRichText ? .nativePlainText : .reject(.unsupportedContentForPlainTextInput)
            }
            let cleaned = SmartPasteTextCleaner.clean(raw)
            if cleaned.isEmpty {
                return .reject(.blockedOrRejected(reason: "Clipboard contains only empty or invisible characters"))
            }
            // Never overwrite clipboard unnecessarily if already clean
            guard cleaned != raw else {
                return .nativePlainText
            }
            // Isolated temporary clipboard transaction (separate from Master Copy; skips if concealed/too large)
            if let snapshot = try? pasteboard.capturePreservableRawSnapshot(maxBytes: ClipboardFallbackHandler.maxSnapshotBytes),
               pasteboard.writeString(cleaned) {
                let tempChangeCount = pasteboard.changeCount
                scheduleTemporaryRestore(
                    snapshot: snapshot,
                    expectedChangeCount: tempChangeCount,
                    delayNanoseconds: restoreDelayNanoseconds
                )
            }
            return .nativePlainText
        }
    }

    private func scheduleTemporaryRestore(
        snapshot: [[String: Data]],
        expectedChangeCount: Int,
        delayNanoseconds: UInt64
    ) {
        pendingRestoreTask?.cancel()
        pendingRestoreTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard !Task.isCancelled, let self = self else { return }
            guard self.pasteboard.changeCount == expectedChangeCount else {
                opsLogger.notice("Clipboard changed after temporary Smart Paste clean transform; skipping restore")
                return
            }
            self.pasteboard.writeRawSnapshot(snapshot)
        }
    }

    /// Observes whether the target app's native `Command + C` populated the clipboard;
    /// if unchanged and permitted, attempts Accessibility selection acquisition cleanly with the 20,000-character limit
    /// and preserves rich formatting when exposed by the target application.
    public func handleCopyShortcut(
        initialChangeCount: Int?,
        isLocalOwnApp: Bool? = nil,
        settleAttempts: Int = 8,
        stepNanoseconds: UInt64 = 20_000_000
    ) async -> CopyExecutionOutcome {
        let frontApp = frontmostAppProvider()
        let resolvedOwnApp = isLocalOwnApp ?? (frontApp?.bundleIdentifier != nil && frontApp?.bundleIdentifier == ownBundleIdentifier)

        if let initialCount = initialChangeCount {
            if pasteboard.changeCount == initialCount {
                for _ in 0..<settleAttempts {
                    try? await Task.sleep(nanoseconds: stepNanoseconds)
                    if pasteboard.changeCount != initialCount {
                        break
                    }
                }
            }

            if pasteboard.changeCount != initialCount {
                let kind = pasteboard.inspectContentKind()
                let charCount: Int?
                if case .text(let count, _, _) = kind {
                    charCount = count
                } else {
                    charCount = nil
                }
                opsLogger.notice("Native Command+C updated system clipboard")
                return .copiedByTargetApp(characterCount: charCount)
            }
        }

        // Clipboard changeCount stayed identical: either no selection or website/app prevented native copy.
        if resolvedOwnApp {
            opsLogger.notice("Command+C inside DOOM produced no clipboard change (empty or website-restricted)")
            return .emptyOrBlocked(
                reason: "Nothing copied — no text selected or website restricted copying",
                isOwnApp: true
            )
        }

        guard permissions.accessibilityState() == .granted else {
            opsLogger.notice("Command+C fallback aborted: Accessibility permission missing")
            return .permissionDenied
        }

        // Accessibility-only read (copyFallbackEnabled: false prevents re-posting synthetic Cmd+C!)
        do {
            let richSelection = try await textAcquirer.acquireRichSelection(copyFallbackEnabled: false)
            let selectedText = richSelection.selectedText
            if pasteboard.writeRichText(plainText: selectedText.value, rtfData: richSelection.rtfData) {
                let hasFormatting = richSelection.rtfData != nil
                opsLogger.notice("Accessibility Smart Copy wrote \(selectedText.characterCount) chars (rich=\(hasFormatting, privacy: .public))")
                return .copiedViaAccessibility(
                    characterCount: selectedText.characterCount,
                    preservedFormatting: hasFormatting
                )
            } else {
                return .emptyOrBlocked(reason: "Clipboard write failed", isOwnApp: false)
            }
        } catch {
            switch error {
            case .tooLong(let count, let limit):
                return .selectionTooLarge(characterCount: count, limit: limit)
            case .accessibilityNotGranted:
                return .permissionDenied
            case .secureField:
                return .secureField
            case .ownApplication:
                return .emptyOrBlocked(
                    reason: "Nothing copied — no text selected or website restricted copying",
                    isOwnApp: true
                )
            case .emptySelection:
                return .emptyOrBlocked(reason: "No text selected", isOwnApp: false)
            case .unsupported(let reason):
                return .emptyOrBlocked(reason: "Selection blocked or unsupported (\(reason))", isOwnApp: false)
            case .editorSelectionUnavailable:
                return .emptyOrBlocked(reason: "Copy restricted or editor selection unavailable", isOwnApp: false)
            case .timedOut:
                return .emptyOrBlocked(reason: "Accessibility selection timed out", isOwnApp: false)
            case .noSourceApplication,
                 .clipboardFallbackDisabled,
                 .selectionRetrievalFailed,
                 .clipboardAccessDenied,
                 .clipboardNotPreservable,
                 .clipboardCopyFailed,
                 .notText,
                 .cancelled:
                return .emptyOrBlocked(reason: "Copy unavailable", isOwnApp: false)
            }
        }
    }

    /// Evaluates clipboard suitability and non-invasively inspects whether the target field is read-only, disabled, or rejected paste.
    public func handlePasteShortcut(
        isLocalOwnApp: Bool,
        targetExpectation: PasteInputExpectation,
        prePasteSnapshot: AXFocusPasteSnapshot? = nil,
        settleNanoseconds: UInt64 = 150_000_000
    ) async -> PasteExecutionOutcome {
        let (content, suitability) = assessClipboard(for: targetExpectation)

        switch suitability {
        case .emptyClipboard:
            opsLogger.notice("Command+V observed with empty clipboard")
            return .emptyClipboard
        case .unsupportedContentForPlainTextInput:
            return .unsuitableContent(reason: "Clipboard does not contain plain text for the focused input")
        case .noEditableInput:
            return .blockedOrReadOnly(reason: "No editable input is focused for paste")
        case .blockedOrRejected(let reason):
            return .blockedOrReadOnly(reason: reason)
        case .suitable:
            break
        }

        if isLocalOwnApp {
            if let pre = prePasteSnapshot,
               let immediateBlock = AccessibilityPasteInspector.evaluatePrePasteReadiness(before: pre) {
                return .blockedOrReadOnly(reason: immediateBlock)
            }
            return .completed(contentKind: content)
        }

        guard permissions.accessibilityState() == .granted,
              let resolvedPid = frontmostAppProvider()?.pid else {
            return .completed(contentKind: content)
        }

        // Only evaluate deterministic target readiness (disabled/read-only) for passive global events
        // unless an explicit pre-paste snapshot was captured before the keystroke was dispatched.
        if let pre = prePasteSnapshot {
            if let immediateBlock = AccessibilityPasteInspector.evaluatePrePasteReadiness(before: pre) {
                opsLogger.notice("Detected blocked or read-only target during Command+V")
                return .blockedOrReadOnly(reason: immediateBlock)
            }
            try? await Task.sleep(nanoseconds: settleNanoseconds)
            let after = pasteInspector.captureFocusedSnapshot(for: resolvedPid)
            if let blocked = AccessibilityPasteInspector.evaluateBlockedPaste(before: pre, after: after, pastedContent: content) {
                opsLogger.notice("Detected blocked or read-only target during Command+V")
                return .blockedOrReadOnly(reason: blocked)
            }
        } else {
            let current = pasteInspector.captureFocusedSnapshot(for: resolvedPid)
            if let readOnlyOrDisabled = AccessibilityPasteInspector.evaluatePrePasteReadiness(before: current) {
                opsLogger.notice("Detected disabled or read-only target during Command+V")
                return .blockedOrReadOnly(reason: readOnlyOrDisabled)
            }
        }

        return .completed(contentKind: content)
    }
}
