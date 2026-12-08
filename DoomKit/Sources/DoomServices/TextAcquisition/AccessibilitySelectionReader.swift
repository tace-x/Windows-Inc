import Foundation
import AppKit
import ApplicationServices
import DoomCore
import OSLog

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "selection")

public protocol AXAttributeProviding: Sendable {
    func copyAttribute(element: AXUIElement, attribute: CFString) -> (status: AXError, value: CFTypeRef?)
    func copyParameterizedAttribute(element: AXUIElement, attribute: CFString, parameter: CFTypeRef) -> (status: AXError, value: CFTypeRef?)
    func setAttribute(element: AXUIElement, attribute: CFString, value: CFTypeRef) -> AXError
    func setMessagingTimeout(element: AXUIElement, seconds: Float) -> AXError
    func isAttributeSettable(element: AXUIElement, attribute: CFString) -> (status: AXError, settable: Bool)
}

public extension AXAttributeProviding {
    func isAttributeSettable(element: AXUIElement, attribute: CFString) -> (status: AXError, settable: Bool) {
        (.attributeUnsupported, true)
    }
}

public struct SystemAXAttributeProvider: AXAttributeProviding {
    public init() {}

    public func copyAttribute(element: AXUIElement, attribute: CFString) -> (status: AXError, value: CFTypeRef?) {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        return (status, value)
    }

    public func copyParameterizedAttribute(element: AXUIElement, attribute: CFString, parameter: CFTypeRef) -> (status: AXError, value: CFTypeRef?) {
        var value: CFTypeRef?
        let status = AXUIElementCopyParameterizedAttributeValue(element, attribute, parameter, &value)
        return (status, value)
    }

    public func setAttribute(element: AXUIElement, attribute: CFString, value: CFTypeRef) -> AXError {
        return AXUIElementSetAttributeValue(element, attribute, value)
    }

    public func setMessagingTimeout(element: AXUIElement, seconds: Float) -> AXError {
        return AXUIElementSetMessagingTimeout(element, seconds)
    }

    public func isAttributeSettable(element: AXUIElement, attribute: CFString) -> (status: AXError, settable: Bool) {
        var settable = DarwinBoolean(false)
        let status = AXUIElementIsAttributeSettable(element, attribute, &settable)
        return (status, settable.boolValue)
    }
}

public protocol AccessibilitySelectionReading: Sendable {
    func readSelectedText(from sourcePid: pid_t, bundleIdentifier: String?) async throws(TextAcquisitionError) -> String
    func readSelectedRichText(from sourcePid: pid_t, bundleIdentifier: String?) async throws(TextAcquisitionError) -> RichTextSelectionPayload
}

public extension AccessibilitySelectionReading {
    func readSelectedRichText(from sourcePid: pid_t, bundleIdentifier: String?) async throws(TextAcquisitionError) -> RichTextSelectionPayload {
        let plain = try await readSelectedText(from: sourcePid, bundleIdentifier: bundleIdentifier)
        return RichTextSelectionPayload(plainText: plain, rtfData: nil)
    }
}

public final class AccessibilitySelectionReader: AccessibilitySelectionReading, Sendable {
    private let provider: any AXAttributeProviding
    private let queue = DispatchQueue(label: "accessibility-selection-reader")

    public static let chromiumFamily: Set<String> = [
        "com.google.Chrome",
        "com.google.Chrome.beta",
        "com.google.Chrome.dev",
        "com.google.Chrome.canary",
        "org.chromium.Chromium",
        "com.microsoft.edgemac",
        "com.microsoft.edgemac.Beta",
        "com.microsoft.edgemac.Dev",
        "com.microsoft.edgemac.Canary",
        "com.brave.Browser",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "company.thebrowser.Browser"
    ]

    public init(provider: any AXAttributeProviding = SystemAXAttributeProvider()) {
        self.provider = provider
    }

    public func readSelectedText(from sourcePid: pid_t, bundleIdentifier: String?) async throws(TextAcquisitionError) -> String {
        let payload = try await readSelectedRichText(from: sourcePid, bundleIdentifier: bundleIdentifier)
        return payload.plainText
    }

    public func readSelectedRichText(from sourcePid: pid_t, bundleIdentifier: String?) async throws(TextAcquisitionError) -> RichTextSelectionPayload {
        do {
            return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<RichTextSelectionPayload, Error>) in
                queue.async {
                    do {
                        let payload = try self.performRead(pid: sourcePid, bundleIdentifier: bundleIdentifier)
                        continuation.resume(returning: payload)
                    } catch let error as TextAcquisitionError {
                        continuation.resume(throwing: error)
                    } catch {
                        continuation.resume(throwing: TextAcquisitionError.unsupported(reason: "unexpected"))
                    }
                }
            }
        } catch let error as TextAcquisitionError {
            throw error
        } catch {
            throw TextAcquisitionError.unsupported(reason: "unexpected")
        }
    }

    private func performRead(pid: pid_t, bundleIdentifier: String?) throws(TextAcquisitionError) -> RichTextSelectionPayload {
        let appEl = AXUIElementCreateApplication(pid)
        _ = provider.setMessagingTimeout(element: appEl, seconds: 1.0)

        let isChromium = bundleIdentifier.map { Self.chromiumFamily.contains($0) } ?? false
        if isChromium {
            try ensureChromiumWebAccessibility(appEl: appEl)
        }

        var focusedElement: AXUIElement?
        do {
            focusedElement = try copyFocusedElement(appEl: appEl)
        } catch {
            throw error
        }

        if focusedElement == nil && !isChromium {
            // Electron best-effort retry: set AXManualAccessibility = true once and poll up to 1.0s
            let manualAttr = "AXManualAccessibility" as CFString
            _ = provider.setAttribute(element: appEl, attribute: manualAttr, value: kCFBooleanTrue)
            for _ in 0..<10 {
                Thread.sleep(forTimeInterval: 0.1)
                if let el = try copyFocusedElement(appEl: appEl) {
                    focusedElement = el
                    break
                }
            }
        }

        guard let focused = focusedElement else {
            throw TextAcquisitionError.unsupported(reason: "noFocusedElement")
        }

        _ = provider.setMessagingTimeout(element: focused, seconds: 1.0)

        // Step 6: Secure check (never read password fields)
        if try isSecureField(focused) {
            throw TextAcquisitionError.secureField
        }

        // Web area ancestors (traversing up to 12 hops to cover iframes and nested frames)
        let webAreaAncestors = try findWebAreaAncestors(element: focused)
        let isEditor = isEditorElement(focused: focused, webAreaAncestors: webAreaAncestors, isChromium: isChromium)

        // Step 7: Strategy A (kAXSelectedTextAttribute)
        if let text = try strategyA(focused: focused) {
            return RichTextSelectionPayload(plainText: text, rtfData: nil)
        }

        // Step 8: Strategy B (kAXSelectedTextRangeAttribute + optional attributed range)
        var hadZeroRange = false
        if let payload = try strategyB(focused: focused, hadZeroRange: &hadZeroRange) {
            return payload
        }

        // Step 9: Strategy C (web content: AXSelectedTextMarkerRange + optional attributed marker range)
        var hadEmptyWebMarker = false
        if let payload = try strategyC(candidates: [focused] + webAreaAncestors, hadEmptyWebMarker: &hadEmptyWebMarker) {
            return payload
        }

        // Step 10: Decision on failure classification
        if isEditor {
            throw TextAcquisitionError.editorSelectionUnavailable
        }

        if hadZeroRange && webAreaAncestors.isEmpty && !isChromium {
            throw TextAcquisitionError.emptySelection
        }

        if hadEmptyWebMarker && !isEditor {
            throw TextAcquisitionError.emptySelection
        }

        if hadZeroRange && !isChromium {
            throw TextAcquisitionError.emptySelection
        }

        throw TextAcquisitionError.unsupported(reason: "attributesUnsupported")
    }

    private func findWebAreaAncestors(element: AXUIElement) throws(TextAcquisitionError) -> [AXUIElement] {
        var ancestors: [AXUIElement] = []
        var current = element
        for _ in 0..<12 {
            let (parentStatus, parentVal) = provider.copyAttribute(element: current, attribute: kAXParentAttribute as CFString)
            if parentStatus == .cannotComplete {
                throw TextAcquisitionError.timedOut
            }
            guard parentStatus == .success, let parent = parentVal, CFGetTypeID(parent) == AXUIElementGetTypeID() else { break }
            let parentEl = (parent as! AXUIElement)

            let (roleStatus, roleVal) = provider.copyAttribute(element: parentEl, attribute: kAXRoleAttribute as CFString)
            if roleStatus == .cannotComplete {
                throw TextAcquisitionError.timedOut
            }
            if roleStatus == .success, let roleStr = roleVal as? String, roleStr == "AXWebArea" {
                ancestors.append(parentEl)
            }
            current = parentEl
        }
        return ancestors
    }

    private func isEditorElement(focused: AXUIElement, webAreaAncestors: [AXUIElement], isChromium: Bool) -> Bool {
        // 1. Role description
        let (roleDescStatus, roleDescVal) = provider.copyAttribute(element: focused, attribute: "AXRoleDescription" as CFString)
        if roleDescStatus == .success, let rd = roleDescVal as? String {
            let lower = rd.lowercased()
            if lower == "editor" || lower.contains("code editor") || lower.contains("source code") {
                return true
            }
        }

        // 2. Description attribute (e.g. Monaco says "The editor is not accessible at this time." or "Editor content;Press Alt+F1...")
        let (descStatus, descVal) = provider.copyAttribute(element: focused, attribute: kAXDescriptionAttribute as CFString)
        if descStatus == .success, let d = descVal as? String {
            let lower = d.lowercased()
            if lower.contains("editor") || lower.contains("alt+f1") || lower.contains("not accessible") {
                return true
            }
        }

        // 3. DOM Class List (e.g. Monaco inputarea, CodeMirror, Ace)
        let (classStatus, classVal) = provider.copyAttribute(element: focused, attribute: "AXDOMClassList" as CFString)
        if classStatus == .success, let classes = classVal as? [String] {
            for c in classes {
                let lower = c.lowercased()
                if lower.contains("inputarea") || lower.contains("monaco") || lower.contains("codemirror") || lower.contains("ace_") || lower.contains("cm-content") || lower.contains("cm-editor") {
                    return true
                }
            }
        }

        // 4. In web content (Chromium or with AXWebArea ancestor), an AXTextArea or AXTextField proxy without a standard form label
        if !webAreaAncestors.isEmpty || isChromium {
            let (roleStatus, roleVal) = provider.copyAttribute(element: focused, attribute: kAXRoleAttribute as CFString)
            if roleStatus == .success, let r = roleVal as? String, r == "AXTextArea" || r == "AXTextField" {
                let (titleStatus, titleVal) = provider.copyAttribute(element: focused, attribute: kAXTitleAttribute as CFString)
                let title = (titleStatus == .success) ? (titleVal as? String) : nil
                if title == nil || title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
                    // Check if parent has role description "editor"
                    let (parentStatus, parentVal) = provider.copyAttribute(element: focused, attribute: kAXParentAttribute as CFString)
                    if parentStatus == .success, let parent = parentVal, CFGetTypeID(parent) == AXUIElementGetTypeID() {
                        let parentEl = (parent as! AXUIElement)
                        let (pDescStatus, pDescVal) = provider.copyAttribute(element: parentEl, attribute: "AXRoleDescription" as CFString)
                        if pDescStatus == .success, let prd = pDescVal as? String, prd.lowercased().contains("editor") {
                            return true
                        }
                    }
                }
            }
        }

        return false
    }

    private func copyFocusedElement(appEl: AXUIElement) throws(TextAcquisitionError) -> AXUIElement? {
        let (status, value) = provider.copyAttribute(element: appEl, attribute: kAXFocusedUIElementAttribute as CFString)
        if status == .cannotComplete {
            throw TextAcquisitionError.timedOut
        }
        if status == .success, let val = value, CFGetTypeID(val) == AXUIElementGetTypeID() {
            return (val as! AXUIElement)
        }
        return nil
    }

    private func ensureChromiumWebAccessibility(appEl: AXUIElement) throws(TextAcquisitionError) {
        let enhancedAttr = "AXEnhancedUserInterface" as CFString
        let (copyStatus, copyVal) = provider.copyAttribute(element: appEl, attribute: enhancedAttr)
        if copyStatus == .cannotComplete {
            throw TextAcquisitionError.timedOut
        }

        let isAlreadyEnhanced = (copyStatus == .success) && ((copyVal as? Bool) == true || (copyVal as? Int) == 1)
        if !isAlreadyEnhanced {
            _ = provider.setAttribute(element: appEl, attribute: enhancedAttr, value: kCFBooleanTrue)

            // Retry step 5 every 100ms for up to 2.5s until a focused element appears
            for _ in 0..<25 {
                Thread.sleep(forTimeInterval: 0.1)
                if (try copyFocusedElement(appEl: appEl)) != nil {
                    break
                }
            }
        }
    }

    private func isSecureField(_ element: AXUIElement) throws(TextAcquisitionError) -> Bool {
        let (roleStatus, roleVal) = provider.copyAttribute(element: element, attribute: kAXRoleAttribute as CFString)
        if roleStatus == .cannotComplete {
            throw TextAcquisitionError.timedOut
        }
        let (subroleStatus, subroleVal) = provider.copyAttribute(element: element, attribute: kAXSubroleAttribute as CFString)
        if subroleStatus == .cannotComplete {
            throw TextAcquisitionError.timedOut
        }

        let role = (roleStatus == .success) ? (roleVal as? String) : nil
        let subrole = (subroleStatus == .success) ? (subroleVal as? String) : nil

        return role == (kAXTextFieldRole as String) && subrole == (kAXSecureTextFieldSubrole as String)
    }

    // MARK: - Strategy A

    private func strategyA(focused: AXUIElement) throws(TextAcquisitionError) -> String? {
        let (status, val) = provider.copyAttribute(element: focused, attribute: kAXSelectedTextAttribute as CFString)
        if status == .cannotComplete {
            throw TextAcquisitionError.timedOut
        }
        if status == .success, let str = val as? String {
            if !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return str
            }
        }
        return nil
    }

    // MARK: - Strategy B

    private func strategyB(focused: AXUIElement, hadZeroRange: inout Bool) throws(TextAcquisitionError) -> RichTextSelectionPayload? {
        let (status, val) = provider.copyAttribute(element: focused, attribute: kAXSelectedTextRangeAttribute as CFString)
        if status == .cannotComplete {
            throw TextAcquisitionError.timedOut
        }
        guard status == .success, let axVal = val else { return nil }

        var range = CFRange(location: 0, length: 0)
        guard CFGetTypeID(axVal) == AXValueGetTypeID() else { return nil }
        let axValue = axVal as! AXValue
        guard AXValueGetType(axValue) == .cfRange, AXValueGetValue(axValue, .cfRange, &range) else { return nil }

        if range.length == 0 {
            hadZeroRange = true
            return nil
        }

        // Range > 0: copyParameterized
        let (paramStatus, paramVal) = provider.copyParameterizedAttribute(
            element: focused,
            attribute: kAXStringForRangeParameterizedAttribute as CFString,
            parameter: axValue
        )
        if paramStatus == .cannotComplete {
            throw TextAcquisitionError.timedOut
        }

        if paramStatus == .success, let str = paramVal as? String {
            if !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let (attrStatus, attrVal) = provider.copyParameterizedAttribute(
                    element: focused,
                    attribute: kAXAttributedStringForRangeParameterizedAttribute as CFString,
                    parameter: axValue
                )
                let rtf = (attrStatus == .success) ? Self.extractRTFData(from: attrVal, matchingPlainTextCount: str.count) : nil
                return RichTextSelectionPayload(plainText: str, rtfData: rtf)
            }
        }

        return nil
    }

    // MARK: - Strategy C

    private func strategyC(candidates: [AXUIElement], hadEmptyWebMarker: inout Bool) throws(TextAcquisitionError) -> RichTextSelectionPayload? {
        let markerRangeAttr = "AXSelectedTextMarkerRange" as CFString
        let stringForMarkerAttr = "AXStringForTextMarkerRange" as CFString
        let attrStringForMarkerAttr = "AXAttributedStringForTextMarkerRange" as CFString

        for candidate in candidates {
            let (status, markerVal) = provider.copyAttribute(element: candidate, attribute: markerRangeAttr)
            if status == .cannotComplete {
                throw TextAcquisitionError.timedOut
            }
            guard status == .success, let marker = markerVal else { continue }

            let (strStatus, strVal) = provider.copyParameterizedAttribute(
                element: candidate,
                attribute: stringForMarkerAttr,
                parameter: marker
            )
            if strStatus == .cannotComplete {
                throw TextAcquisitionError.timedOut
            }

            if strStatus == .success, let str = strVal as? String {
                if !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let (attrStatus, attrVal) = provider.copyParameterizedAttribute(
                        element: candidate,
                        attribute: attrStringForMarkerAttr,
                        parameter: marker
                    )
                    let rtf = (attrStatus == .success) ? Self.extractRTFData(from: attrVal, matchingPlainTextCount: str.count) : nil
                    return RichTextSelectionPayload(plainText: str, rtfData: rtf)
                } else {
                    hadEmptyWebMarker = true
                }
            }
        }

        return nil
    }

    /// Converts an `AXAttributedString` into normalized RTF bytes only when actual visual formatting attributes exist.
    static func extractRTFData(from rawValue: CFTypeRef?, matchingPlainTextCount expectedCount: Int? = nil) -> Data? {
        guard let attributed = rawValue as? NSAttributedString,
              attributed.length > 0,
              attributed.string.count <= SelectionLimits.maxCharacters else {
            return nil
        }
        if let expectedCount, attributed.string.count != expectedCount {
            // Avoid mismatching truncated/stale AX attributed payloads
            return nil
        }

        let mutable = NSMutableAttributedString(string: attributed.string)
        let fullRange = NSRange(location: 0, length: attributed.length)
        var hasFormatting = false

        attributed.enumerateAttributes(in: fullRange, options: []) { attrs, range, _ in
            var normalized: [NSAttributedString.Key: Any] = [:]

            if let font = attrs[.font] as? NSFont {
                normalized[.font] = font
                hasFormatting = true
            } else if let axFont = attrs[NSAttributedString.Key("AXFont")] as? [String: Any],
                      let fontName = axFont["AXFontName"] as? String {
                let fontSize = (axFont["AXFontSize"] as? NSNumber)?.doubleValue ?? NSFont.systemFontSize
                if let font = NSFont(name: fontName, size: CGFloat(fontSize)) {
                    normalized[.font] = font
                    hasFormatting = true
                }
            }

            if let color = attrs[.foregroundColor] as? NSColor {
                normalized[.foregroundColor] = color
                hasFormatting = true
            } else if let rawColor = attrs[NSAttributedString.Key("AXForegroundColor")],
                      CFGetTypeID(rawColor as CFTypeRef) == CGColor.typeID,
                      let nsColor = NSColor(cgColor: (rawColor as! CGColor)) {
                normalized[.foregroundColor] = nsColor
                hasFormatting = true
            }

            if let bg = attrs[.backgroundColor] as? NSColor {
                normalized[.backgroundColor] = bg
                hasFormatting = true
            }
            if let underline = attrs[.underlineStyle] as? Int, underline != 0 {
                normalized[.underlineStyle] = underline
                hasFormatting = true
            } else if let axUnderline = attrs[NSAttributedString.Key("AXUnderline")] as? Int, axUnderline != 0 {
                normalized[.underlineStyle] = NSUnderlineStyle.single.rawValue
                hasFormatting = true
            }
            if let strike = attrs[.strikethroughStyle] as? Int, strike != 0 {
                normalized[.strikethroughStyle] = strike
                hasFormatting = true
            }
            if let link = attrs[.link] {
                normalized[.link] = link
                hasFormatting = true
            } else if let axLink = attrs[NSAttributedString.Key("AXLink")] {
                normalized[.link] = axLink
                hasFormatting = true
            }

            if !normalized.isEmpty {
                mutable.addAttributes(normalized, range: range)
            }
        }

        guard hasFormatting else { return nil }
        return try? mutable.data(
            from: NSRange(location: 0, length: mutable.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
    }
}
