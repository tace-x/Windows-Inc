import Testing
import Foundation
import CoreGraphics
import AppKit
import DoomCore
@testable import DoomServices

private final class MockOCRPermissionProvider: OCRPermissionProviding, @unchecked Sendable {
    var hasPermission: Bool = true
    var requestResult: Bool = true
    var requestCount: Int = 0
    var openSettingsCount: Int = 0

    func hasScreenRecordingPermission() -> Bool {
        hasPermission
    }

    @MainActor
    func requestScreenRecordingPermission() -> Bool {
        requestCount += 1
        return requestResult
    }

    @MainActor
    func openScreenRecordingSettings() {
        openSettingsCount += 1
    }
}

private final class MockDisplayCapture: ScreenDisplayCapturing, @unchecked Sendable {
    var displays: [OCRDisplayDescriptor] = []
    var captureResult: Result<CGImage, OCRCaptureError> = .failure(.captureFailed("Unconfigured"))
    var delayNanoseconds: UInt64 = 0
    private(set) var captureCallCount: Int = 0
    private(set) var lastPreferredDisplayID: UInt32? = nil
    private(set) var lastExcludedWindowNumbers: [Int] = []

    @MainActor
    func availableDisplays() -> [OCRDisplayDescriptor] {
        displays
    }

    @MainActor
    func captureFullDisplay(
        preferredDisplayID: UInt32?,
        excludedWindowNumbers: [Int]
    ) async throws(OCRCaptureError) -> CGImage {
        captureCallCount += 1
        lastPreferredDisplayID = preferredDisplayID
        lastExcludedWindowNumbers = excludedWindowNumbers

        if delayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            if Task.isCancelled {
                throw .cancelled
            }
        }

        switch captureResult {
        case .success(let image):
            return image
        case .failure(let error):
            throw error
        }
    }
}

private final class MockVisionOCRProcessor: VisionOCRProcessing, @unchecked Sendable {
    var result: Result<String, OCRProcessingError> = .success("Recognized Sample Text")
    var delayNanoseconds: UInt64 = 0
    private(set) var callCount: Int = 0

    func recognizeText(in image: CGImage) async throws(OCRProcessingError) -> String {
        callCount += 1
        if delayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            if Task.isCancelled {
                throw .cancelled
            }
        }

        switch result {
        case .success(let text):
            return text
        case .failure(let error):
            throw error
        }
    }
}

private final class MockOCRClipboardWriter: OCRClipboardWriting, @unchecked Sendable {
    var shouldSucceed: Bool = true
    var storedText: String? = "INITIAL_CLIPBOARD"
    private(set) var writeCallCount: Int = 0

    func copyPlainText(_ text: String) -> Bool {
        writeCallCount += 1
        guard shouldSucceed else {
            return false
        }
        storedText = text
        return true
    }
}

private final class MockOCRPasteboard: PasteboardProviding, @unchecked Sendable {
    var changeCount: Int = 1
    var items: [any PasteboardItemDataProviding] = []
    var stringContent: String? = "EXISTING_CLIPBOARD"
    var isAccessDenied: Bool = false
    var writeStringCallCount: Int = 0
    var writeStringResult: Bool = true

    func getPasteboardItems() -> [any PasteboardItemDataProviding] {
        items
    }

    func clearContents() {
        items = []
        stringContent = nil
        changeCount += 1
    }

    func writeSnapshot(_ snapshot: [[NSPasteboard.PasteboardType: Data]]) {
        changeCount += 1
    }

    func readString() -> String? {
        stringContent
    }

    func writeString(_ string: String) -> Bool {
        writeStringCallCount += 1
        guard writeStringResult else { return false }
        stringContent = string
        changeCount += 1
        return true
    }
}

@Suite("Full-Screen OCR Workflow Tests", .serialized)
struct OCRWorkflowTests {

    private static func makeTextImage(
        lines: [String],
        width: Int = 1100,
        height: Int = 420
    ) -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!

        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let graphicsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphicsContext

        let font = NSFont.systemFont(ofSize: 34, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black
        ]

        var currentY = CGFloat(height) - 90
        for line in lines {
            let attr = NSAttributedString(string: line, attributes: attributes)
            attr.draw(at: NSPoint(x: 60, y: currentY))
            currentY -= 68
        }

        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()!
    }

    private static func makeBlankImage(width: Int = 640, height: Int = 480) -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0.96, green: 0.97, blue: 0.98, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    @Test("OCRDisplayResolver prioritizes explicit preference, then active display, then primary display")
    func testOCRDisplayResolverPriority() {
        let builtIn = OCRDisplayDescriptor(
            displayID: 1,
            name: "Built-in Retina Display",
            widthPoints: 1512,
            heightPoints: 982,
            scaleFactor: 2.0,
            isPrimary: true,
            isActive: false
        )
        let external = OCRDisplayDescriptor(
            displayID: 2,
            name: "Studio Display",
            widthPoints: 2560,
            heightPoints: 1440,
            scaleFactor: 2.0,
            isPrimary: false,
            isActive: true
        )

        #expect(
            OCRDisplayResolver.resolveTargetDisplay(preferredDisplayID: 1, displays: [builtIn, external])?.displayID == 1
        )
        #expect(
            OCRDisplayResolver.resolveTargetDisplay(preferredDisplayID: nil, displays: [builtIn, external])?.displayID == 2
        )
        #expect(
            OCRDisplayResolver.resolveTargetDisplay(preferredDisplayID: 999, displays: [builtIn, external])?.displayID == 2
        )

        let inactivePrimary = OCRDisplayDescriptor(
            displayID: 10,
            name: "Primary",
            widthPoints: 1920,
            heightPoints: 1080,
            scaleFactor: 1.0,
            isPrimary: true,
            isActive: false
        )
        let inactiveSecondary = OCRDisplayDescriptor(
            displayID: 11,
            name: "Secondary",
            widthPoints: 1920,
            heightPoints: 1080,
            scaleFactor: 1.0,
            isPrimary: false,
            isActive: false
        )
        #expect(
            OCRDisplayResolver.resolveTargetDisplay(
                preferredDisplayID: nil,
                displays: [inactiveSecondary, inactivePrimary]
            )?.displayID == 10
        )
        #expect(OCRDisplayResolver.resolveTargetDisplay(preferredDisplayID: nil, displays: []) == nil)
        #expect(builtIn.displaySummary == "Built-in Retina Display · 1512×982 (Retina 2x, Primary)")
    }

    @Test("FullDisplayCapturePlanner computes Retina-scaled full-display pixel dimensions")
    func testFullDisplayCapturePlannerRetinaScaling() {
        let retina = FullDisplayCapturePlanner.makeConfiguration(
            displayWidthPoints: 1512,
            displayHeightPoints: 982,
            scaleFactor: 2.0
        )
        #expect(retina.sourceRect == CGRect(x: 0, y: 0, width: 1512, height: 982))
        #expect(retina.pixelWidth == 3024)
        #expect(retina.pixelHeight == 1964)
        #expect(retina.scaleFactor == 2.0)

        let clamped = FullDisplayCapturePlanner.makeConfiguration(
            displayWidthPoints: 0,
            displayHeightPoints: -20,
            scaleFactor: 0.5
        )
        #expect(clamped.pixelWidth == 1)
        #expect(clamped.pixelHeight == 1)
        #expect(clamped.scaleFactor == 1.0)
    }

    @Test("VisionOCRProcessor extracts multiline Unicode text in natural reading order")
    func testVisionOCRProcessorMultilineUnicode() async throws {
        let processor = VisionOCRProcessor()
        let image = Self.makeTextImage(lines: [
            "Alpha Line One 123",
            "Café Résumé €99"
        ])

        let recognized = try await processor.recognizeText(in: image)
        let lines = recognized.split(separator: "\n", omittingEmptySubsequences: true)
        #expect(lines.count >= 2)
        #expect(recognized.contains("Alpha"))
        #expect(recognized.contains("123"))
        #expect(recognized.contains("€99") || recognized.contains("Café"))
    }

    @Test("VisionOCRProcessor throws noTextDetected on blank display image")
    func testVisionOCRProcessorBlankScreen() async {
        let processor = VisionOCRProcessor()
        let blank = Self.makeBlankImage()

        await #expect(throws: OCRProcessingError.noTextDetected) {
            _ = try await processor.recognizeText(in: blank)
        }
    }

    @Test("VisionOCRProcessor.assembleReadingOrderText preserves top-to-bottom left-to-right order")
    func testVisionReadingOrderAssembly() {
        let entries: [(text: String, boundingBox: CGRect)] = [
            ("Bottom", CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.08)),
            ("Right", CGRect(x: 0.55, y: 0.8, width: 0.2, height: 0.08)),
            ("Left", CGRect(x: 0.1, y: 0.8, width: 0.2, height: 0.08))
        ]
        let joined = VisionOCRProcessor.assembleReadingOrderText(from: entries)
        #expect(joined == "Left Right\nBottom")
    }

    @Test("OCRManager transitions through capturing -> recognizing -> succeeded and forwards display/window filters")
    @MainActor
    func testOCRManagerEndToEndSuccess() async {
        let permProvider = MockOCRPermissionProvider()
        let permManager = OCRPermissionManager(provider: permProvider)
        let capture = MockDisplayCapture()
        capture.displays = [
            OCRDisplayDescriptor(
                displayID: 42,
                name: "Display 42",
                widthPoints: 1440,
                heightPoints: 900,
                scaleFactor: 2.0,
                isPrimary: true,
                isActive: true
            )
        ]
        capture.captureResult = .success(Self.makeBlankImage(width: 64, height: 64))

        let processor = MockVisionOCRProcessor()
        processor.result = .success("Line 1\nLine 2")

        let clipboard = MockOCRClipboardWriter()
        let manager = OCRManager(
            permissionManager: permManager,
            displayCapture: capture,
            ocrProcessor: processor,
            clipboardService: clipboard,
            preferredDisplayIDProvider: { 42 },
            excludedWindowNumbersProvider: { [777] }
        )

        var observedStatuses: [OCRStatus] = []
        manager.onStatusChanged = { observedStatuses.append($0) }

        let outcome = await manager.execute()
        #expect(outcome == .succeeded(characterCount: "Line 1\nLine 2".count))
        #expect(outcome.statusMessage == "Text copied.")
        #expect(observedStatuses == [
            .capturing,
            .recognizing,
            .succeeded(characterCount: "Line 1\nLine 2".count)
        ])
        #expect(clipboard.storedText == "Line 1\nLine 2")
        #expect(clipboard.writeCallCount == 1)
        #expect(capture.lastPreferredDisplayID == 42)
        #expect(capture.lastExcludedWindowNumbers == [777])
        #expect(manager.isExecuting == false)
    }

    @Test("OCRManager completes silent extraction to clipboard without status UI observers or excluded windows")
    @MainActor
    func testOCRManagerSilentEndToEndExecution() async {
        let permProvider = MockOCRPermissionProvider()
        let permManager = OCRPermissionManager(provider: permProvider)
        let capture = MockDisplayCapture()
        capture.captureResult = .success(Self.makeTextImage(lines: ["Silent OCR Output", "Second Line"]))

        let clipboard = MockOCRClipboardWriter()
        let manager = OCRManager(
            permissionManager: permManager,
            displayCapture: capture,
            ocrProcessor: VisionOCRProcessor(),
            clipboardService: clipboard
        )

        #expect(manager.onStatusChanged == nil)
        let outcome = await manager.execute()
        #expect(outcome.isSuccess == true)
        #expect(capture.lastExcludedWindowNumbers.isEmpty)
        #expect(clipboard.writeCallCount == 1)
        #expect(clipboard.storedText?.contains("Silent OCR Output") == true)
        #expect(clipboard.storedText?.contains("Second Line") == true)
        #expect(manager.isExecuting == false)
    }

    @Test("OCRManager enforces single-flight execution while capture/OCR is in flight")
    @MainActor
    func testOCRManagerSingleFlight() async {
        let permManager = OCRPermissionManager(provider: MockOCRPermissionProvider())
        let capture = MockDisplayCapture()
        capture.captureResult = .success(Self.makeBlankImage(width: 64, height: 64))
        capture.delayNanoseconds = 80_000_000

        let processor = MockVisionOCRProcessor()
        let clipboard = MockOCRClipboardWriter()
        let manager = OCRManager(
            permissionManager: permManager,
            displayCapture: capture,
            ocrProcessor: processor,
            clipboardService: clipboard
        )

        async let firstRun = manager.execute()
        try? await Task.sleep(nanoseconds: 15_000_000)
        let secondRun = await manager.execute()
        let firstOutcome = await firstRun

        #expect(capture.captureCallCount == 1)
        #expect(processor.callCount == 1)
        #expect(firstOutcome == .succeeded(characterCount: "Recognized Sample Text".count))
        #expect(secondRun == .capturing || secondRun == .recognizing)
        #expect(manager.isExecuting == false)
    }

    @Test("OCRManager cancellation stops cleanly and preserves existing clipboard")
    @MainActor
    func testOCRManagerCancellationPreservesClipboard() async {
        let permManager = OCRPermissionManager(provider: MockOCRPermissionProvider())
        let capture = MockDisplayCapture()
        capture.captureResult = .success(Self.makeBlankImage(width: 64, height: 64))
        capture.delayNanoseconds = 150_000_000

        let processor = MockVisionOCRProcessor()
        let clipboard = MockOCRClipboardWriter()
        let manager = OCRManager(
            permissionManager: permManager,
            displayCapture: capture,
            ocrProcessor: processor,
            clipboardService: clipboard
        )

        let task = Task { @MainActor in
            await manager.execute()
        }
        try? await Task.sleep(nanoseconds: 25_000_000)
        manager.cancel()

        let outcome = await task.value
        #expect(outcome == .cancelled)
        #expect(outcome.statusMessage == "Capture cancelled.")
        #expect(clipboard.writeCallCount == 0)
        #expect(clipboard.storedText == "INITIAL_CLIPBOARD")
        #expect(manager.isExecuting == false)
    }

    @Test("OCRManager preserves clipboard across permission denied, empty screen, capture failures, OCR errors, and clipboard errors")
    @MainActor
    func testOCRManagerPreservesClipboardAcrossAllFailureModes() async {
        let permProvider = MockOCRPermissionProvider()
        let permManager = OCRPermissionManager(provider: permProvider)
        let capture = MockDisplayCapture()
        let processor = MockVisionOCRProcessor()
        let clipboard = MockOCRClipboardWriter()

        let manager = OCRManager(
            permissionManager: permManager,
            displayCapture: capture,
            ocrProcessor: processor,
            clipboardService: clipboard
        )

        // 1. Permission unavailable
        permProvider.hasPermission = false
        permProvider.requestResult = false
        let permOutcome = await manager.execute()
        #expect(permOutcome == .permissionDenied)
        #expect(permOutcome.statusMessage == "Permission unavailable.")
        #expect(capture.captureCallCount == 0)
        #expect(clipboard.storedText == "INITIAL_CLIPBOARD")

        // 2. Capture permission denied
        permProvider.hasPermission = true
        capture.captureResult = .failure(.permissionDenied)
        #expect(await manager.execute() == .permissionDenied)
        #expect(clipboard.writeCallCount == 0)

        // 3. No display available
        capture.captureResult = .failure(.noDisplayAvailable)
        let noDisplay = await manager.execute()
        #expect(noDisplay.statusMessage == "Capture failed.")
        #expect(clipboard.writeCallCount == 0)

        // 4. Generic capture failed
        capture.captureResult = .failure(.captureFailed("Stream stopped"))
        let captureErr = await manager.execute()
        #expect(captureErr == .captureFailed(reason: "Stream stopped"))
        #expect(captureErr.statusMessage == "Capture failed.")
        #expect(clipboard.writeCallCount == 0)

        // 5. No text detected on empty display
        capture.captureResult = .success(Self.makeBlankImage(width: 64, height: 64))
        processor.result = .failure(.noTextDetected)
        let emptyOutcome = await manager.execute()
        #expect(emptyOutcome == .noTextDetected)
        #expect(emptyOutcome.statusMessage == "No text detected.")
        #expect(clipboard.writeCallCount == 0)

        // 6. Whitespace-only OCR output
        processor.result = .success("   \n\t  ")
        #expect(await manager.execute() == .noTextDetected)
        #expect(clipboard.writeCallCount == 0)

        // 7. OCR failed
        processor.result = .failure(.failed("Vision error"))
        let ocrErr = await manager.execute()
        #expect(ocrErr == .ocrFailed(reason: "Vision error"))
        #expect(ocrErr.statusMessage == "Capture failed.")
        #expect(clipboard.writeCallCount == 0)

        // 8. Clipboard write rejected
        processor.result = .success("Valid text")
        clipboard.shouldSucceed = false
        let clipErr = await manager.execute()
        #expect(clipErr.statusMessage == "Capture failed.")
        #expect(clipboard.storedText == "INITIAL_CLIPBOARD")
    }

    @Test("OCRClipboardService writes plain text and respects empty input and pasteboard access denial")
    @MainActor
    func testOCRClipboardServicePlainTextWrite() {
        let pasteboard = MockOCRPasteboard()
        let service = OCRClipboardService(pasteboard: pasteboard)

        #expect(service.copyPlainText("") == false)
        #expect(pasteboard.writeStringCallCount == 0)
        #expect(pasteboard.stringContent == "EXISTING_CLIPBOARD")

        pasteboard.isAccessDenied = true
        #expect(service.copyPlainText("Blocked") == false)
        #expect(pasteboard.writeStringCallCount == 0)
        #expect(pasteboard.stringContent == "EXISTING_CLIPBOARD")

        pasteboard.isAccessDenied = false
        #expect(service.copyPlainText("Copied OCR\nMultiline") == true)
        #expect(pasteboard.writeStringCallCount == 1)
        #expect(pasteboard.stringContent == "Copied OCR\nMultiline")

        pasteboard.writeStringResult = false
        #expect(service.copyPlainText("Should Fail") == false)
        #expect(pasteboard.writeStringCallCount == 2)
    }
}
