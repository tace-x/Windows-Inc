import Foundation
import DoomCore
import OSLog

private let logger = Logger(subsystem: "doom", category: "master-copy")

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
        // Step 1: Check permissions
        guard permissions.accessibilityState() == .granted else {
            logger.warning("Master copy aborted: Accessibility permission not granted")
            let newState = MasterCopyState.permissionDenied
            transition(to: newState)
            return newState
        }

        transition(to: .acquiring)

        // Step 2: Acquire selection via established text acquirer
        do {
            let selectedText = try await textAcquirer.acquireSelection(copyFallbackEnabled: copyFallbackEnabled)
            let text = selectedText.value

            // Step 3: Copy directly to system clipboard (DO NOT restore previous clipboard)
            let success = copyToClipboard(text)
            if success {
                logger.notice("Master copy successfully copied \(text.count) characters to system clipboard")
                let newState = MasterCopyState.copied(characterCount: text.count)
                transition(to: newState)
                return newState
            } else {
                logger.error("Master copy failed to write to system clipboard")
                let newState = MasterCopyState.failed(reason: "Clipboard write failed")
                transition(to: newState)
                return newState
            }
        } catch {
            let newState: MasterCopyState
            switch error {
            case .emptySelection:
                logger.notice("Master copy: No text selected")
                newState = .noSelection
            case .tooLong(let count, let limit):
                logger.notice("Master copy: Selection exceeds limit (\(count) chars, limit \(limit))")
                newState = .selectionTooLarge(characterCount: count, limit: limit)
            case .accessibilityNotGranted:
                newState = .permissionDenied
            case .ownApplication:
                newState = .noSelection
            default:
                logger.notice("Master copy acquisition failed: \(error.localizedDescription)")
                newState = .failed(reason: error.localizedDescription)
            }
            transition(to: newState)
            return newState
        }
    }

    private func transition(to newState: MasterCopyState) {
        self.state = newState
        onStateChanged?(newState)
    }
}
