import AppKit
import Foundation
import DoomCore
import OSLog

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "selection")

public protocol PasteboardItemDataProviding: Sendable {
    var types: [NSPasteboard.PasteboardType] { get }
    func data(forType type: NSPasteboard.PasteboardType) -> Data?
}

public protocol PasteboardProviding: AnyObject {
    var changeCount: Int { get }
    func getPasteboardItems() -> [any PasteboardItemDataProviding]
    func clearContents()
    func writeSnapshot(_ snapshot: [[NSPasteboard.PasteboardType: Data]])
    func writeString(_ value: String) -> Bool
    func writeRichText(plainText: String, rtfData: Data?) -> Bool
    func readString() -> String?
    func inspectContentKind() -> ClipboardContentKind
    func inspectRepresentations() -> ClipboardRepresentationSummary
    var isAccessDenied: Bool { get }
}

public extension PasteboardProviding {
    func writeString(_ value: String) -> Bool {
        false
    }

    func writeRichText(plainText: String, rtfData: Data?) -> Bool {
        writeString(plainText)
    }

    func capturePreservableRawSnapshot(maxBytes: Int = ClipboardFallbackHandler.maxSnapshotBytes) throws(TextAcquisitionError) -> [[String: Data]] {
        let items = getPasteboardItems()
        let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        let transient = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
        var snapshot: [[String: Data]] = []
        var totalBytes = 0

        for item in items {
            var itemDict: [String: Data] = [:]
            for type in item.types {
                if type == concealed || type == transient {
                    throw TextAcquisitionError.clipboardNotPreservable
                }
                guard let data = item.data(forType: type) else {
                    throw TextAcquisitionError.clipboardNotPreservable
                }
                totalBytes += data.count
                if totalBytes > maxBytes {
                    throw TextAcquisitionError.clipboardNotPreservable
                }
                itemDict[type.rawValue] = data
            }
            snapshot.append(itemDict)
        }
        return snapshot
    }

    func writeRawSnapshot(_ snapshot: [[String: Data]]) {
        let mapped: [[NSPasteboard.PasteboardType: Data]] = snapshot.map { dict in
            var result: [NSPasteboard.PasteboardType: Data] = [:]
            for (rawKey, data) in dict {
                result[NSPasteboard.PasteboardType(rawValue: rawKey)] = data
            }
            return result
        }
        writeSnapshot(mapped)
    }

    func inspectRepresentations() -> ClipboardRepresentationSummary {
        SystemPasteboardProvider.classifyRepresentations(items: getPasteboardItems(), plainText: readString())
    }

    func inspectContentKind() -> ClipboardContentKind {
        let rep = inspectRepresentations()
        if rep.isConcealedOrTransient {
            return .concealedOrProtected
        }
        if let str = readString(), !str.isEmpty {
            let isMultiline = str.contains("\n") || str.contains("\r")
            let containsNonASCII = !str.allSatisfy(\.isASCII)
            return .text(
                characterCount: str.count,
                isMultiline: isMultiline,
                containsNonASCII: containsNonASCII
            )
        }
        if rep.hasRichText {
            return .text(characterCount: 1, isMultiline: false, containsNonASCII: false)
        }
        if rep.hasNonTextRepresentation {
            return .nonText(hasImage: rep.hasImage, hasFileURL: rep.hasFileURL)
        }
        return .empty
    }
}

extension NSPasteboardItem: PasteboardItemDataProviding {}

public final class SystemPasteboardProvider: PasteboardProviding {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int {
        pasteboard.changeCount
    }

    public func getPasteboardItems() -> [any PasteboardItemDataProviding] {
        return pasteboard.pasteboardItems ?? []
    }

    public func clearContents() {
        pasteboard.clearContents()
    }

    public func writeSnapshot(_ snapshot: [[NSPasteboard.PasteboardType: Data]]) {
        pasteboard.clearContents()
        guard !snapshot.isEmpty else { return }

        var items: [NSPasteboardItem] = []
        for itemDict in snapshot {
            let item = NSPasteboardItem()
            for (type, data) in itemDict {
                item.setData(data, forType: type)
            }
            items.append(item)
        }
        pasteboard.writeObjects(items)
    }

    public func writeString(_ value: String) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(value, forType: .string)
    }

    public func writeRichText(plainText: String, rtfData: Data?) -> Bool {
        guard let rtfData, !rtfData.isEmpty else {
            return writeString(plainText)
        }
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setData(rtfData, forType: .rtf)
        item.setString(plainText, forType: .string)
        return pasteboard.writeObjects([item])
    }

    public func readString() -> String? {
        pasteboard.string(forType: .string)
    }

    public func inspectRepresentations() -> ClipboardRepresentationSummary {
        let items = pasteboard.pasteboardItems ?? []
        return Self.classifyRepresentations(items: items, plainText: pasteboard.string(forType: .string))
    }

    static func classifyRepresentations(
        items: [any PasteboardItemDataProviding],
        plainText: String?
    ) -> ClipboardRepresentationSummary {
        let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        let transient = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
        var isProtected = false
        var hasRich = false
        var hasImage = false
        var hasFile = false

        for item in items {
            for type in item.types {
                if type == concealed || type == transient { isProtected = true }
                if type == .rtf || type == .rtfd || type == .html { hasRich = true }
                if type == .png || type == .tiff { hasImage = true }
                if type == .fileURL { hasFile = true }
            }
        }
        let hasPlain = !(plainText?.isEmpty ?? true)
        return ClipboardRepresentationSummary(
            hasPlainText: hasPlain,
            hasRichText: hasRich,
            hasFileURL: hasFile,
            hasImage: hasImage,
            isConcealedOrTransient: isProtected
        )
    }

    public var isAccessDenied: Bool {
        if #available(macOS 15.4, *) {
            // Check for pasteboard accessBehavior if restricted by system
            return false
        }
        return false
    }
}

@MainActor
public protocol ClipboardFallbackHandling: AnyObject {
    func acquireViaClipboard(sourcePid: pid_t) async throws(TextAcquisitionError) -> (text: String, restoreSkipped: Bool)
}

@MainActor
public final class ClipboardFallbackHandler: ClipboardFallbackHandling {
    private let pasteboard: any PasteboardProviding

    public static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    public static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
    nonisolated public static let maxSnapshotBytes: Int = 50 * 1024 * 1024 // 50 MB
    nonisolated public static let syntheticCopyEventTag: Int64 = 0x444F4F4D_435059

    public init(pasteboard: any PasteboardProviding = SystemPasteboardProvider()) {
        self.pasteboard = pasteboard
    }

    public func acquireViaClipboard(sourcePid: pid_t) async throws(TextAcquisitionError) -> (text: String, restoreSkipped: Bool) {
        // Step 1: Check access denial
        if pasteboard.isAccessDenied {
            throw TextAcquisitionError.clipboardAccessDenied
        }

        // Step 2: SNAPSHOT
        let c0 = pasteboard.changeCount
        let rawSnapshot = try pasteboard.capturePreservableRawSnapshot(maxBytes: Self.maxSnapshotBytes)

        // Step 3: Cancellation check before copy
        if Task.isCancelled {
            throw TextAcquisitionError.cancelled
        }

        // Step 4: POST COPY
        let (cKeyCode, _) = KeyCodeResolver.currentKeyCodeForC()
        postCommandC(to: sourcePid, keyCode: UInt16(cKeyCode))

        // Step 5: WAIT for pasteboard change (every 20ms up to 600ms)
        var changed = false
        for _ in 0..<30 {
            try? await Task.sleep(nanoseconds: 20_000_000) // 20 ms
            if pasteboard.changeCount != c0 {
                changed = true
                break
            }
        }

        guard changed else {
            // Nothing was copied -> clipboardCopyFailed; no restore needed
            throw TextAcquisitionError.clipboardCopyFailed
        }

        // Step 6: READ
        let c1 = pasteboard.changeCount
        let rawString = pasteboard.readString()

        // Step 7: RESTORE (always runs after copy changed clipboard)
        var restoreSkipped = false
        if pasteboard.changeCount == c1 {
            pasteboard.writeRawSnapshot(rawSnapshot)
        } else {
            restoreSkipped = true
            logger.notice("Clipboard changed again after DOOM copy; skipping restore")
        }

        // Check cancellation after copy
        if Task.isCancelled {
            throw TextAcquisitionError.cancelled
        }

        guard let text = rawString else {
            throw TextAcquisitionError.notText
        }

        return (text, restoreSkipped)
    }

    private func postCommandC(to pid: pid_t, keyCode: UInt16) {
        let src = CGEventSource(stateID: .combinedSessionState)
        if let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true) {
            down.flags = [.maskCommand]
            down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticCopyEventTag)
            down.postToPid(pid)
        }
        if let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false) {
            up.flags = []
            up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticCopyEventTag)
            up.postToPid(pid)
        }
    }
}
