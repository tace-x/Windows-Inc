import Foundation
import DoomCore
import OSLog

private let ocrClipboardLogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "ocr-clipboard")

/// Writes plain OCR text to the macOS clipboard without modifying clipboard on failures or logging content.
@MainActor
public protocol OCRClipboardWriting: AnyObject {
    func copyPlainText(_ text: String) -> Bool
}

@MainActor
public final class OCRClipboardService: OCRClipboardWriting {
    private let pasteboard: any PasteboardProviding

    public init(pasteboard: any PasteboardProviding = SystemPasteboardProvider()) {
        self.pasteboard = pasteboard
    }

    public func copyPlainText(_ text: String) -> Bool {
        guard !text.isEmpty else {
            ocrClipboardLogger.notice("Skipping clipboard write for empty OCR result")
            return false
        }
        guard !pasteboard.isAccessDenied else {
            ocrClipboardLogger.warning("Pasteboard access denied during OCR copy")
            return false
        }
        let wrote = pasteboard.writeString(text)
        if wrote {
            ocrClipboardLogger.notice("Copied OCR text to clipboard (\(text.count) characters)")
        } else {
            ocrClipboardLogger.error("Failed to write OCR text to system pasteboard")
        }
        return wrote
    }
}
