import Foundation
import DoomCore
import OSLog
#if canImport(CoreGraphics)
import CoreGraphics
#endif

private let ocrManagerLogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "ocr")

/// Coordinates end-to-end full-screen OCR-to-clipboard execution: permission check, full-display capture,
/// asynchronous Vision OCR, immediate buffer release, and plain-text clipboard copy.
/// Never auto-opens providers, never auto-pastes, never persists OCR results, and never logs recognized text.
@MainActor
public final class OCRManager {
    public private(set) var status: OCRStatus = .idle
    public private(set) var isExecuting: Bool = false
    public var onStatusChanged: ((OCRStatus) -> Void)?

    private let permissionManager: OCRPermissionManager
    private let displayCapture: any ScreenDisplayCapturing
    private let ocrProcessor: any VisionOCRProcessing
    private let clipboardService: any OCRClipboardWriting
    private let preferredDisplayIDProvider: @MainActor () -> UInt32?
    private let excludedWindowNumbersProvider: @MainActor () -> [Int]
    private var activeTask: Task<OCRStatus, Never>?

    public init(
        permissionManager: OCRPermissionManager,
        displayCapture: any ScreenDisplayCapturing,
        ocrProcessor: any VisionOCRProcessing,
        clipboardService: any OCRClipboardWriting,
        preferredDisplayIDProvider: @escaping @MainActor () -> UInt32? = { nil },
        excludedWindowNumbersProvider: @escaping @MainActor () -> [Int] = { [] }
    ) {
        self.permissionManager = permissionManager
        self.displayCapture = displayCapture
        self.ocrProcessor = ocrProcessor
        self.clipboardService = clipboardService
        self.preferredDisplayIDProvider = preferredDisplayIDProvider
        self.excludedWindowNumbersProvider = excludedWindowNumbersProvider
    }

    public func availableDisplays() -> [OCRDisplayDescriptor] {
        displayCapture.availableDisplays()
    }

    /// Cancels any active capture or OCR operation without modifying the clipboard.
    public func cancel() {
        activeTask?.cancel()
    }

    @discardableResult
    public func execute() async -> OCRStatus {
        guard !isExecuting else {
            ocrManagerLogger.notice("Ignoring OCR trigger while capture/recognition is already in flight")
            return status
        }

        let task = Task<OCRStatus, Never> { @MainActor [weak self] in
            guard let self else { return .cancelled }
            return await self.performPipeline()
        }
        self.activeTask = task
        let outcome = await task.value
        self.activeTask = nil
        return outcome
    }

    private func performPipeline() async -> OCRStatus {
        isExecuting = true
        defer { isExecuting = false }

        // 1. Check Screen Recording permission without resetting or bypassing TCC.
        guard permissionManager.ensurePermission() else {
            ocrManagerLogger.warning("OCR aborted: Screen Recording permission unavailable")
            return transition(to: .permissionDenied)
        }

        // 2. Capture full selected display in memory.
        transition(to: .capturing)
        await Task.yield()

        var capturedImage: CGImage?
        defer { capturedImage = nil }

        do {
            capturedImage = try await displayCapture.captureFullDisplay(
                preferredDisplayID: preferredDisplayIDProvider(),
                excludedWindowNumbers: excludedWindowNumbersProvider()
            )
        } catch {
            let outcome: OCRStatus
            switch error {
            case .cancelled:
                ocrManagerLogger.notice("OCR capture cancelled")
                outcome = .cancelled
            case .permissionDenied:
                ocrManagerLogger.warning("OCR capture denied: Screen Recording permission unavailable")
                outcome = .permissionDenied
            case .noDisplayAvailable:
                ocrManagerLogger.error("OCR capture failed: no attached display available")
                outcome = .captureFailed(reason: "No display available.")
            case .captureFailed(let reason):
                ocrManagerLogger.error("OCR capture failed: \(reason, privacy: .public)")
                outcome = .captureFailed(reason: reason)
            }
            return transition(to: outcome)
        }

        if Task.isCancelled {
            capturedImage = nil
            return transition(to: .cancelled)
        }

        // 3. Recognize text asynchronously via Vision (off MainActor) and immediately drop screenshot buffer.
        guard let imageToProcess = capturedImage else {
            return transition(to: .captureFailed(reason: "Captured image was empty."))
        }

        transition(to: .recognizing)
        let recognizedText: String
        do {
            recognizedText = try await ocrProcessor.recognizeText(in: imageToProcess)
        } catch {
            capturedImage = nil
            let outcome: OCRStatus
            switch error {
            case .cancelled:
                ocrManagerLogger.notice("OCR recognition cancelled")
                outcome = .cancelled
            case .noTextDetected:
                ocrManagerLogger.notice("OCR completed with no text detected")
                outcome = .noTextDetected
            case .invalidImage:
                ocrManagerLogger.error("OCR failed: invalid captured image")
                outcome = .ocrFailed(reason: "Captured image was invalid.")
            case .failed(let reason):
                ocrManagerLogger.error("OCR failed: \(reason, privacy: .public)")
                outcome = .ocrFailed(reason: reason)
            }
            return transition(to: outcome)
        }

        // Release full-screen image buffer immediately after recognition completes.
        capturedImage = nil

        if Task.isCancelled {
            return transition(to: .cancelled)
        }

        // 4. Write extracted text only to the system clipboard. Never touch clipboard on earlier failures.
        let trimmedForCheck = recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedForCheck.isEmpty else {
            ocrManagerLogger.notice("OCR completed with whitespace-only output")
            return transition(to: .noTextDetected)
        }

        guard clipboardService.copyPlainText(recognizedText) else {
            ocrManagerLogger.error("OCR clipboard write failed")
            return transition(to: .clipboardFailed(reason: "Could not write extracted text to clipboard."))
        }

        ocrManagerLogger.notice("OCR succeeded (\(recognizedText.count) characters)")
        return transition(to: .succeeded(characterCount: recognizedText.count))
    }

    @MainActor
    public func openScreenRecordingSettings() {
        permissionManager.openSystemSettings()
    }

    @discardableResult
    private func transition(to newStatus: OCRStatus) -> OCRStatus {
        self.status = newStatus
        onStatusChanged?(newStatus)
        return newStatus
    }
}
