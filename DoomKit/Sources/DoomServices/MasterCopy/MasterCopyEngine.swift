import Foundation
import DoomCore
import OSLog

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "master-copy")

@MainActor
public final class MasterCopyEngine {
    public private(set) var state: MasterCopyState = .idle
    public var onStateChanged: ((MasterCopyState) -> Void)?

    private let textAcquirer: any TextAcquiring
    private let permissions: any PermissionChecking
    private let copyToClipboard: @Sendable (String) -> Bool

    public init(
        textAcquirer: any TextAcquiring,
        permissions: any PermissionChecking,
        copyToClipboard: @escaping @Sendable (String) -> Bool
    ) {
        self.textAcquirer = textAcquirer
        self.permissions = permissions
        self.copyToClipboard = copyToClipboard
    }

    @discardableResult
    public func execute(copyFallbackEnabled: Bool = true) async -> MasterCopyState {
        let t0 = ContinuousClock.now
        logger.notice("Master copy shortcut activated")

        // Step 1: Check permissions
        guard permissions.accessibilityState() == .granted else {
            logger.warning("Master copy aborted: Accessibility permission not granted")
            let newState = MasterCopyState.permissionDenied
            transition(to: newState)
            return newState
        }

        transition(to: .acquiringSelection)

        // Step 2: Acquire selection via established text acquirer
        let text: String
        do {
            let selectedText = try await textAcquirer.acquireSelection(copyFallbackEnabled: copyFallbackEnabled)
            text = selectedText.value
            let acqDuration = ContinuousClock.now - t0
            logger.notice("Master copy acquired selection (\(text.count) characters) in \(acqDuration)")
        } catch {
            let errorDuration = ContinuousClock.now - t0
            let newState: MasterCopyState
            switch error {
            case .emptySelection:
                logger.notice("Master copy: No text selected (duration: \(errorDuration))")
                newState = .noSelection
            case .tooLong(let count, let limit):
                logger.notice("Master copy: Selection exceeds limit (\(count) chars, limit \(limit))")
                newState = .selectionTooLarge(characterCount: count, limit: limit)
            case .accessibilityNotGranted:
                logger.warning("Master copy: Accessibility permission denied")
                newState = .permissionDenied
            case .ownApplication:
                logger.notice("Master copy: Source is DOOM itself, ignoring")
                newState = .noSelection
            case .unsupported(let reason):
                logger.notice("Master copy: Unsupported source: \(reason)")
                newState = .unsupportedSelection(reason: reason)
            case .editorSelectionUnavailable:
                logger.notice("Master copy: Editor selection unavailable")
                newState = .unsupportedSelection(reason: "Editor selection unavailable")
            case .timedOut:
                logger.notice("Master copy: Acquisition timed out")
                newState = .unsupportedSelection(reason: "Timed out")
            default:
                logger.notice("Master copy acquisition failed with error: \(error.localizedDescription)")
                newState = .unsupportedSelection(reason: error.localizedDescription)
            }
            transition(to: newState)
            return newState
        }

        transition(to: .copying)

        // Step 3: Copy directly to system clipboard (DO NOT restore previous clipboard)
        let writeStart = ContinuousClock.now
        let success = copyToClipboard(text)
        let writeDuration = ContinuousClock.now - writeStart
        let totalDuration = ContinuousClock.now - t0

        if success {
            logger.notice("Master copy successfully wrote \(text.count) characters to clipboard in \(writeDuration) (total: \(totalDuration))")
            let newState = MasterCopyState.success(characterCount: text.count)
            transition(to: newState)
            return newState
        } else {
            logger.error("Master copy failed to write to system clipboard (write duration: \(writeDuration))")
            let newState = MasterCopyState.clipboardFailure(reason: "Clipboard write failed")
            transition(to: newState)
            return newState
        }
    }

    private func transition(to newState: MasterCopyState) {
        self.state = newState
        onStateChanged?(newState)
    }
}
