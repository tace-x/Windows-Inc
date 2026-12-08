import Foundation

/// Pure state machine coordinating sequence validation, safe edit pausing, and step-by-step emission.
@MainActor
public final class AutoTypingEngine {
    public let configuration: AutoTypingConfiguration
    public private(set) var rawText: String
    public private(set) var status: AutoTypingStatus = .stopped
    public private(set) var tracker: AutoProgressTracker

    public init(
        rawText: String = "",
        configuration: AutoTypingConfiguration = .default
    ) {
        self.configuration = configuration
        self.rawText = rawText
        self.tracker = AutoProgressTracker(rawText: rawText, marker: configuration.markerCharacter)
    }

    public var parsedResult: AutoStartMarkerParseResult {
        tracker.parsedResult
    }

    public var validationIssue: AutoValidationIssue? {
        tracker.parsedResult.validationIssue
    }

    public var progress: AutoProgressSnapshot {
        tracker.snapshot
    }

    public var canStart: Bool {
        guard tracker.parsedResult.isValidToStart else { return false }
        switch status {
        case .stopped, .paused, .pausedDueToTextChange:
            return tracker.hasRemaining
        case .active, .completed, .cancelled:
            return false
        }
    }

    /// Updates editor content safely. If AUTO is active and text changed, pauses immediately for validation.
    /// Returns `true` if active processing was paused because of this edit.
    @discardableResult
    public func updateText(_ newText: String) -> Bool {
        guard newText != rawText else { return false }
        let wasActive = (status == .active)
        rawText = newText

        if wasActive && configuration.stopOnTextEditWhileActive {
            tracker.update(
                rawText: newText,
                marker: configuration.markerCharacter,
                preserveProgress: configuration.preserveProgressOnStop
            )
            status = .pausedDueToTextChange
            return true
        }

        let shouldPreserve = (status != .completed && status != .cancelled) && configuration.preserveProgressOnStop
        tracker.update(
            rawText: newText,
            marker: configuration.markerCharacter,
            preserveProgress: shouldPreserve
        )

        if status == .cancelled {
            status = .stopped
        } else if status == .completed && tracker.hasRemaining {
            status = .stopped
        }
        return false
    }

    /// Validates text and enters `.active` state.
    public func start() -> Result<Void, AutoValidationIssue> {
        if let issue = tracker.parsedResult.validationIssue {
            if status == .active {
                status = .stopped
            }
            return .failure(issue)
        }

        guard tracker.hasRemaining else {
            status = .completed
            return .failure(.noRemainingOutputAfterMarker)
        }

        status = .active
        return .success(())
    }

    /// Stops processing immediately while preserving the current character index.
    public func stop() {
        if status == .active {
            status = .stopped
        }
    }

    /// Pauses active processing immediately while preserving exact character index, marker, and text.
    public func pause() {
        if status == .active {
            status = .paused
        }
    }

    /// Cancels the AUTO session while preserving prepared text; cancelled state remains cancelled on shortcut toggle.
    public func cancel() {
        status = .cancelled
    }

    /// Marks AUTO as paused due to an external safety condition while preserving progress.
    public func pauseSafely() {
        if status == .active {
            status = .paused
        }
    }

    /// Rewinds progress back to the starting position (immediately after `|` or index zero) and ensures inactive state.
    public func restart() {
        tracker.restart()
        if let issue = tracker.parsedResult.validationIssue, issue == .emptyText {
            status = .stopped
        } else {
            status = .stopped
        }
    }

    /// Advances by exactly one character for a single physical keypress.
    /// Transitions automatically to `.completed` once the final character is emitted.
    public func consumeNextCharacter() -> (character: Character, didComplete: Bool)? {
        guard status == .active else { return nil }
        guard let nextChar = tracker.consumeNextCharacter() else {
            status = .completed
            return nil
        }

        let didComplete = !tracker.hasRemaining
        if didComplete {
            status = .completed
        }
        return (nextChar, didComplete)
    }
}
