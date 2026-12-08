import Foundation
import DoomCore
import OSLog
#if canImport(AppKit)
import AppKit
#endif
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#if canImport(ScreenCaptureKit)
import ScreenCaptureKit
#endif

/// Full-display capture dimensions scaled for Retina resolution.
public struct OCRFullDisplayConfiguration: Equatable, Sendable {
    public let sourceRect: CGRect
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let scaleFactor: CGFloat

    public init(sourceRect: CGRect, pixelWidth: Int, pixelHeight: Int, scaleFactor: CGFloat) {
        self.sourceRect = sourceRect
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.scaleFactor = scaleFactor
    }
}

/// Pure geometry planner for full-display Retina capture.
public enum FullDisplayCapturePlanner {
    public static func makeConfiguration(
        displayWidthPoints: Int,
        displayHeightPoints: Int,
        scaleFactor: CGFloat
    ) -> OCRFullDisplayConfiguration {
        let clampedPointsW = max(1, displayWidthPoints)
        let clampedPointsH = max(1, displayHeightPoints)
        let effectiveScale = max(1.0, scaleFactor)
        return OCRFullDisplayConfiguration(
            sourceRect: CGRect(x: 0, y: 0, width: clampedPointsW, height: clampedPointsH),
            pixelWidth: max(1, Int((CGFloat(clampedPointsW) * effectiveScale).rounded())),
            pixelHeight: max(1, Int((CGFloat(clampedPointsH) * effectiveScale).rounded())),
            scaleFactor: effectiveScale
        )
    }
}

/// Captures an entire attached display into memory for Vision OCR.
public protocol ScreenDisplayCapturing: Sendable {
    @MainActor func availableDisplays() -> [OCRDisplayDescriptor]
    @MainActor func captureFullDisplay(
        preferredDisplayID: UInt32?,
        excludedWindowNumbers: [Int]
    ) async throws(OCRCaptureError) -> CGImage
}

#if canImport(AppKit) && canImport(ScreenCaptureKit)

private let captureLogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "ocr-capture")

@MainActor
public final class ScreenDisplayCapture: ScreenDisplayCapturing {
    public init() {}

    public func availableDisplays() -> [OCRDisplayDescriptor] {
        let mouseLocation = NSEvent.mouseLocation
        let screens = NSScreen.screens
        return screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            let displayID = number.uint32Value
            let isMain = CGDisplayIsMain(displayID) != 0
            let isActive = NSMouseInRect(mouseLocation, screen.frame, false)
            return OCRDisplayDescriptor(
                displayID: displayID,
                name: screen.localizedName,
                widthPoints: max(1, Int(screen.frame.width.rounded())),
                heightPoints: max(1, Int(screen.frame.height.rounded())),
                scaleFactor: Double(max(1.0, screen.backingScaleFactor)),
                isPrimary: isMain,
                isActive: isActive
            )
        }
    }

    public func captureFullDisplay(
        preferredDisplayID: UInt32?,
        excludedWindowNumbers: [Int]
    ) async throws(OCRCaptureError) -> CGImage {
        if Task.isCancelled {
            throw .cancelled
        }

        let displays = availableDisplays()
        guard let targetDisplay = OCRDisplayResolver.resolveTargetDisplay(
            preferredDisplayID: preferredDisplayID,
            displays: displays
        ) else {
            throw .noDisplayAvailable
        }

        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            if Task.isCancelled {
                throw OCRCaptureError.cancelled
            }

            guard let scDisplay = content.displays.first(where: { $0.displayID == targetDisplay.displayID }) else {
                throw OCRCaptureError.noDisplayAvailable
            }

            let excludedSet = Set(excludedWindowNumbers)
            let excludedWindows = excludedSet.isEmpty
                ? []
                : content.windows.filter { excludedSet.contains(Int($0.windowID)) }

            let filter = SCContentFilter(display: scDisplay, excludingWindows: excludedWindows)
            let plan = FullDisplayCapturePlanner.makeConfiguration(
                displayWidthPoints: scDisplay.width,
                displayHeightPoints: scDisplay.height,
                scaleFactor: CGFloat(targetDisplay.scaleFactor)
            )

            let config = SCStreamConfiguration()
            config.sourceRect = plan.sourceRect
            config.width = plan.pixelWidth
            config.height = plan.pixelHeight
            config.scalesToFit = true
            config.showsCursor = false

            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            if Task.isCancelled {
                throw OCRCaptureError.cancelled
            }
            return image
        } catch let captureError as OCRCaptureError {
            throw captureError
        } catch is CancellationError {
            throw .cancelled
        } catch {
            if !CGPreflightScreenCaptureAccess() || isPermissionError(error) {
                captureLogger.warning("Full-screen OCR capture denied due to missing Screen Recording permission")
                throw .permissionDenied
            }
            captureLogger.error("Full-screen OCR capture failed: \(error.localizedDescription, privacy: .public)")
            throw .captureFailed(error.localizedDescription)
        }
    }

    private func isPermissionError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == SCStreamErrorDomain && nsError.code == SCStreamError.userDeclined.rawValue
    }
}

#endif
