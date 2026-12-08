import Foundation
import ApplicationServices
import DoomCore

/// Non-invasive read-only snapshot of focused UI element metadata for verifying paste eligibility.
/// Never stores or logs text content; uses only lengths, hashes, and AX attributes.
public struct AXFocusPasteSnapshot: Equatable, Sendable {
    public let role: String?
    public let subrole: String?
    public let isEnabled: Bool?
    public let isValueSettable: Bool?
    public let characterCount: Int?
    public let selectedLength: Int?
    public let valueHash: Int?

    public init(
        role: String? = nil,
        subrole: String? = nil,
        isEnabled: Bool? = nil,
        isValueSettable: Bool? = nil,
        characterCount: Int? = nil,
        selectedLength: Int? = nil,
        valueHash: Int? = nil
    ) {
        self.role = role
        self.subrole = subrole
        self.isEnabled = isEnabled
        self.isValueSettable = isValueSettable
        self.characterCount = characterCount
        self.selectedLength = selectedLength
        self.valueHash = valueHash
    }
}

public protocol AccessibilityPasteInspecting: Sendable {
    func captureFocusedSnapshot(for pid: pid_t) -> AXFocusPasteSnapshot?
}

public extension AccessibilityPasteInspecting {
    private static func isStandardTextRole(_ role: String?) -> Bool {
        (role == (kAXTextFieldRole as String))
            || (role == (kAXTextAreaRole as String))
            || (role == "AXSearchField")
            || (role == "AXComboBox")
    }

    /// Evaluates pre-paste target readiness before the paste keystroke settles.
    static func evaluatePrePasteReadiness(before: AXFocusPasteSnapshot?) -> String? {
        if let enabled = before?.isEnabled, !enabled {
            return "Focused input is disabled — cannot paste"
        }

        guard isStandardTextRole(before?.role) else {
            return nil
        }

        if let settable = before?.isValueSettable, !settable {
            return "Focused field is read-only — paste blocked"
        }

        return nil
    }

    /// Evaluates whether a focused field explicitly rejected or blocked a text paste.
    static func evaluateBlockedPaste(
        before: AXFocusPasteSnapshot?,
        after: AXFocusPasteSnapshot?,
        pastedContent: ClipboardContentKind
    ) -> String? {
        if let enabled = (after?.isEnabled ?? before?.isEnabled), !enabled {
            return "Focused input is disabled — cannot paste"
        }

        let targetRole = after?.role ?? before?.role
        guard isStandardTextRole(targetRole) else {
            return nil
        }

        if let settable = (before?.isValueSettable ?? after?.isValueSettable), !settable {
            return "Focused field is read-only — paste blocked"
        }

        let subrole = after?.subrole ?? before?.subrole
        guard subrole != (kAXSecureTextFieldSubrole as String) else {
            return nil
        }

        if case .text(let pastedChars, _, _) = pastedContent, pastedChars > 0,
           let beforeSnap = before, let afterSnap = after,
           let bCount = beforeSnap.characterCount, let aCount = afterSnap.characterCount,
           beforeSnap.selectedLength == 0,
           bCount == aCount,
           beforeSnap.valueHash == afterSnap.valueHash,
           beforeSnap.valueHash != nil {
            return "Paste was blocked or not accepted by the focused input"
        }

        return nil
    }
}

/// Read-only AX inspector bounded by strict 0.25s IPC timeouts.
public final class AccessibilityPasteInspector: AccessibilityPasteInspecting, Sendable {
    private let provider: any AXAttributeProviding

    public init(provider: any AXAttributeProviding = SystemAXAttributeProvider()) {
        self.provider = provider
    }

    public func captureFocusedSnapshot(for pid: pid_t) -> AXFocusPasteSnapshot? {
        let appEl = AXUIElementCreateApplication(pid)
        _ = provider.setMessagingTimeout(element: appEl, seconds: 0.25)

        let (focusStatus, focusVal) = provider.copyAttribute(element: appEl, attribute: kAXFocusedUIElementAttribute as CFString)
        guard focusStatus == .success, let rawFocused = focusVal, CFGetTypeID(rawFocused) == AXUIElementGetTypeID() else {
            return nil
        }

        let focused = (rawFocused as! AXUIElement)
        _ = provider.setMessagingTimeout(element: focused, seconds: 0.25)

        let (_, roleVal) = provider.copyAttribute(element: focused, attribute: kAXRoleAttribute as CFString)
        let role = roleVal as? String

        let (_, subroleVal) = provider.copyAttribute(element: focused, attribute: kAXSubroleAttribute as CFString)
        let subrole = subroleVal as? String

        let (_, enabledVal) = provider.copyAttribute(element: focused, attribute: kAXEnabledAttribute as CFString)
        let isEnabled = enabledVal as? Bool

        let isStandardTextRole = (role == (kAXTextFieldRole as String))
            || (role == (kAXTextAreaRole as String))
            || (role == "AXSearchField")
            || (role == "AXComboBox")

        var isValueSettable: Bool? = nil
        var characterCount: Int? = nil
        var selectedLength: Int? = nil
        var valueHash: Int? = nil

        if isStandardTextRole {
            let (settableStatus, settable) = provider.isAttributeSettable(element: focused, attribute: kAXValueAttribute as CFString)
            if settableStatus == .success {
                isValueSettable = settable
            }

            let (countStatus, countVal) = provider.copyAttribute(element: focused, attribute: kAXNumberOfCharactersAttribute as CFString)
            if countStatus == .success, let count = countVal as? Int {
                characterCount = count
            }

            let (rangeStatus, rangeVal) = provider.copyAttribute(element: focused, attribute: kAXSelectedTextRangeAttribute as CFString)
            if rangeStatus == .success, let axVal = rangeVal, CFGetTypeID(axVal) == AXValueGetTypeID() {
                var range = CFRange(location: 0, length: 0)
                let cfAxVal = (axVal as! AXValue)
                if AXValueGetType(cfAxVal) == .cfRange, AXValueGetValue(cfAxVal, .cfRange, &range) {
                    selectedLength = range.length
                }
            }

            if subrole != (kAXSecureTextFieldSubrole as String) {
                let (valStatus, valObj) = provider.copyAttribute(element: focused, attribute: kAXValueAttribute as CFString)
                if valStatus == .success, let str = valObj as? String {
                    valueHash = str.hashValue
                    if characterCount == nil {
                        characterCount = str.count
                    }
                }
            }
        }

        return AXFocusPasteSnapshot(
            role: role,
            subrole: subrole,
            isEnabled: isEnabled,
            isValueSettable: isValueSettable,
            characterCount: characterCount,
            selectedLength: selectedLength,
            valueHash: valueHash
        )
    }
}
