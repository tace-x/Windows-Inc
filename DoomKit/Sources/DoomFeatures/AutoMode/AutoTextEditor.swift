#if canImport(AppKit) && canImport(SwiftUI)
import AppKit
import SwiftUI
import DoomCore

/// Plain-text developer-grade NSTextView supporting copy/paste/undo inside non-activating panels
/// while disabling smart quotes/dashes so prepared code and text stay exact.
@MainActor
public final class AutoPlainTextView: NSTextView {
    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, let chars = event.charactersIgnoringModifiers?.lowercased() {
            switch chars {
            case "v":
                pasteAsPlainText(nil)
                return true
            case "c":
                copy(nil)
                return true
            case "x":
                cut(nil)
                return true
            case "a":
                selectAll(nil)
                return true
            case "z":
                undoManager?.undo()
                return true
            default:
                break
            }
        } else if flags == [.command, .shift], let chars = event.charactersIgnoringModifiers?.lowercased(), chars == "z" {
            undoManager?.redo()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    public override func paste(_ sender: Any?) {
        pasteAsPlainText(sender)
    }
}

/// Native editable multiline code/text surface for AUTO mode with live start-marker (`|`) highlighting.
@MainActor
public struct AutoTextEditor: NSViewRepresentable {
    @Binding public var text: String
    public let currentTheme: AppTheme
    public let markerCharacter: Character
    public let markerCount: Int
    public let isActive: Bool
    public let placeholderText: String
    public var onFocusChanged: ((Bool) -> Void)?

    public init(
        text: Binding<String>,
        currentTheme: AppTheme,
        markerCharacter: Character = AutoTypingConfiguration.defaultMarker,
        markerCount: Int = 0,
        isActive: Bool = false,
        placeholderText: String = "Paste or type text here…\nUse a single | marker to start output after a prefix (optional).",
        onFocusChanged: ((Bool) -> Void)? = nil
    ) {
        self._text = text
        self.currentTheme = currentTheme
        self.markerCharacter = markerCharacter
        self.markerCount = markerCount
        self.isActive = isActive
        self.placeholderText = placeholderText
        self.onFocusChanged = onFocusChanged
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false

        let textStorage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)

        let textContainer = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        textContainer.widthTracksTextView = true
        layoutManager.addTextContainer(textContainer)

        let textView = AutoPlainTextView(frame: .zero, textContainer: textContainer)
        textView.delegate = context.coordinator
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.isRichText = false
        textView.importsGraphics = false
        textView.usesFontPanel = false
        textView.usesFindBar = false

        // Preserve exact ASCII/Unicode punctuation and line breaks without auto-mutating quotes/dashes
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.smartInsertDeleteEnabled = false

        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.minSize = NSSize(width: 0, height: 120)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 3.0
        textView.defaultParagraphStyle = paragraph

        context.coordinator.isUpdatingProgrammatically = true
        textView.string = text
        context.coordinator.isUpdatingProgrammatically = false
        applyStyling(to: textView)
        applyMarkerHighlighting(to: textView)
        context.coordinator.recordAppliedAppearance(
            text: text,
            theme: currentTheme,
            markerCount: markerCount
        )

        scrollView.documentView = textView
        return scrollView
    }

    public func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? NSTextView else { return }

        let textChangedInModel = (textView.string != text)
        if textChangedInModel {
            let maxUTF16Length = (text as NSString).length
            let clampedRanges: [NSValue] = textView.selectedRanges.map { value in
                let raw = value.rangeValue
                let start = min(max(0, raw.location), maxUTF16Length)
                let end = min(max(start, raw.location + raw.length), maxUTF16Length)
                return NSValue(range: NSRange(location: start, length: end - start))
            }
            context.coordinator.isUpdatingProgrammatically = true
            textView.string = text
            textView.selectedRanges = clampedRanges
            context.coordinator.isUpdatingProgrammatically = false
        }

        if context.coordinator.needsStylingUpdate(theme: currentTheme) {
            applyStyling(to: textView)
        }
        if textChangedInModel || context.coordinator.needsHighlightUpdate(
            text: text,
            theme: currentTheme,
            markerCount: markerCount
        ) {
            applyMarkerHighlighting(to: textView)
        }
        context.coordinator.recordAppliedAppearance(
            text: text,
            theme: currentTheme,
            markerCount: markerCount
        )
    }

    private func applyStyling(to textView: NSTextView) {
        let isDark = (currentTheme == .dark)
        let textColor = isDark
            ? NSColor(srgbRed: 0xF5/255.0, green: 0xF7/255.0, blue: 0xF6/255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x11/255.0, green: 0x18/255.0, blue: 0x27/255.0, alpha: 1.0)
        let emeraldColor = isDark
            ? NSColor(srgbRed: 0x00/255.0, green: 0xC8/255.0, blue: 0x78/255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x00/255.0, green: 0xA3/255.0, blue: 0x62/255.0, alpha: 1.0)

        let monoFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.font = monoFont
        textView.textColor = textColor
        textView.insertionPointColor = emeraldColor
        textView.selectedTextAttributes = [
            .backgroundColor: emeraldColor.withAlphaComponent(isDark ? 0.25 : 0.18)
        ]
    }

    private func applyMarkerHighlighting(to textView: NSTextView) {
        guard let layoutManager = textView.layoutManager else { return }
        let fullNSString = textView.string as NSString
        let fullRange = NSRange(location: 0, length: fullNSString.length)
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: fullRange)
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)

        guard fullNSString.length > 0 else { return }

        let markerString = String(markerCharacter)
        let isDark = (currentTheme == .dark)
        let emeraldColor = isDark
            ? NSColor(srgbRed: 0x00/255.0, green: 0xE5/255.0, blue: 0x8A/255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x00/255.0, green: 0x90/255.0, blue: 0x55/255.0, alpha: 1.0)
        let errorColor = NSColor(srgbRed: 0xF0/255.0, green: 0x44/255.0, blue: 0x44/255.0, alpha: 1.0)
        let dimmedColor = isDark
            ? NSColor(srgbRed: 0x70/255.0, green: 0x7A/255.0, blue: 0x73/255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x6B/255.0, green: 0x72/255.0, blue: 0x80/255.0, alpha: 1.0)

        let accent = (markerCount > 1) ? errorColor : emeraldColor
        var searchLocation = 0
        var firstMarkerRange: NSRange?

        while searchLocation < fullNSString.length {
            let searchRange = NSRange(location: searchLocation, length: fullNSString.length - searchLocation)
            let found = fullNSString.range(of: markerString, options: [], range: searchRange)
            if found.location == NSNotFound { break }
            if firstMarkerRange == nil { firstMarkerRange = found }

            layoutManager.addTemporaryAttribute(.foregroundColor, value: accent, forCharacterRange: found)
            layoutManager.addTemporaryAttribute(.backgroundColor, value: accent.withAlphaComponent(0.22), forCharacterRange: found)
            searchLocation = found.location + found.length
        }

        // Subtly dim skipped content before single valid start marker so active boundary is unmistakable
        if markerCount == 1, let markerRange = firstMarkerRange, markerRange.location > 0 {
            let prefixRange = NSRange(location: 0, length: markerRange.location)
            layoutManager.addTemporaryAttribute(.foregroundColor, value: dimmedColor, forCharacterRange: prefixRange)
        }
    }

    @MainActor
    public final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: AutoTextEditor
        var isUpdatingProgrammatically: Bool = false
        private var lastAppliedTheme: AppTheme?
        private var lastHighlightedText: String?
        private var lastHighlightedMarkerCount: Int?

        init(_ parent: AutoTextEditor) {
            self.parent = parent
        }

        func needsStylingUpdate(theme: AppTheme) -> Bool {
            lastAppliedTheme != theme
        }

        func needsHighlightUpdate(text: String, theme: AppTheme, markerCount: Int) -> Bool {
            lastHighlightedText != text || lastAppliedTheme != theme || lastHighlightedMarkerCount != markerCount
        }

        func recordAppliedAppearance(text: String, theme: AppTheme, markerCount: Int) {
            lastAppliedTheme = theme
            lastHighlightedText = text
            lastHighlightedMarkerCount = markerCount
        }

        public func textDidChange(_ notification: Notification) {
            guard !isUpdatingProgrammatically,
                  let textView = notification.object as? NSTextView else { return }
            let newValue = textView.string
            if parent.text != newValue {
                parent.text = newValue
            }
            lastHighlightedText = newValue
            parent.applyMarkerHighlighting(to: textView)
        }

        public func textDidBeginEditing(_ notification: Notification) {
            parent.onFocusChanged?(true)
        }

        public func textDidEndEditing(_ notification: Notification) {
            parent.onFocusChanged?(false)
        }
    }
}
#endif
