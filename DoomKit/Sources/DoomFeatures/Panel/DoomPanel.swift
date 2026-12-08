#if canImport(AppKit)
import AppKit
import DoomCore

public final class DoomPanel: NSPanel {
    public var wasMovedByUser: Bool = false
    public var onCancelOrClose: (() -> Void)?
    public var onLocalPasteValidation: ((PasteInputExpectation) -> LocalPasteDirective)?
    public var currentPasteExpectationProvider: (() -> PasteInputExpectation)?

    public override var canBecomeKey: Bool {
        true
    }

    public override var canBecomeMain: Bool {
        false
    }

    public override func mouseDragged(with event: NSEvent) {
        wasMovedByUser = true
        super.mouseDragged(with: event)
    }

    public override func cancelOperation(_ sender: Any?) {
        if let onCancelOrClose = onCancelOrClose {
            onCancelOrClose()
        } else {
            super.cancelOperation(sender)
        }
    }

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased()

        // Handle ⌘W when panel is key (UI_SPECIFICATION.md §3.7)
        if flags == .command && key == "w" {
            if let onCancelOrClose = onCancelOrClose {
                onCancelOrClose()
                return true
            }
        }

        // Route standard Copy/Paste/Edit actions cleanly inside non-activating DOOM panel
        // (essential for embedded WKWebView and selectable panel content when NSApp.isActive == false).
        let isEditingTextView = (firstResponder is NSTextView)
        if flags == .command, let key = key {
            switch key {
            case "c":
                if isEditingTextView {
                    return super.performKeyEquivalent(with: event)
                }
                return NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self)
            case "v":
                let expectation: PasteInputExpectation = isEditingTextView
                    ? .plainTextOnly
                    : (currentPasteExpectationProvider?() ?? .richOrWebContent)
                let directive = onLocalPasteValidation?(expectation)
                    ?? (isEditingTextView ? .nativePlainText : .nativeRichOrDefault)

                switch directive {
                case .reject:
                    return true
                case .nativePlainText:
                    let handled = NSApp.sendAction(#selector(NSTextView.pasteAsPlainText(_:)), to: nil, from: self)
                    if !handled {
                        _ = onLocalPasteValidation?(.readOnly)
                    }
                    return true
                case .nativeRichOrDefault:
                    if isEditingTextView {
                        return NSApp.sendAction(#selector(NSTextView.pasteAsPlainText(_:)), to: nil, from: self)
                    }
                    let handled = NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self)
                    if !handled {
                        _ = onLocalPasteValidation?(.readOnly)
                    }
                    return true
                }
            case "x":
                if !isEditingTextView {
                    return NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self)
                }
            case "a":
                if !isEditingTextView {
                    return NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self)
                }
            case "z":
                if !isEditingTextView {
                    return NSApp.sendAction(Selector(("undo:")), to: nil, from: self)
                }
            default:
                break
            }
        } else if flags == [.command, .shift], key == "z", !isEditingTextView {
            return NSApp.sendAction(Selector(("redo:")), to: nil, from: self)
        }

        return super.performKeyEquivalent(with: event)
    }

    public init(contentRect: NSRect, sharingType: NSWindow.SharingType = .readOnly) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView, .resizable],
            backing: .buffered,
            defer: false
        )

        self.titleVisibility = .hidden
        self.titlebarAppearsTransparent = true
        self.standardWindowButton(.closeButton)?.isHidden = true
        self.standardWindowButton(.miniaturizeButton)?.isHidden = true
        self.standardWindowButton(.zoomButton)?.isHidden = true

        self.level = .floating
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.hidesOnDeactivate = false
        self.becomesKeyOnlyIfNeeded = true
        self.isMovable = true
        self.isMovableByWindowBackground = false
        self.isReleasedWhenClosed = false
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = true
        self.sharingType = sharingType
        self.setAccessibilityLabel("\(BrandIdentity.appName) response panel")
    }

    public override var sharingType: NSWindow.SharingType {
        get {
            super.sharingType
        }
        set {
            if super.sharingType != newValue {
                super.sharingType = newValue
            }
        }
    }
}
#endif
