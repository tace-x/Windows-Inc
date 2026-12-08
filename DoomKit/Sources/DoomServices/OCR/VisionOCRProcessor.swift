import Foundation
import DoomCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#if canImport(Vision)
import Vision
#endif
#if canImport(ImageIO)
import ImageIO
#endif

/// Runs asynchronous Vision OCR on a captured display image.
public protocol VisionOCRProcessing: Sendable {
    func recognizeText(in image: CGImage) async throws(OCRProcessingError) -> String
}

/// Native Apple Vision text recognition engine configured for accurate multilingual OCR.
public actor VisionOCRProcessor: VisionOCRProcessing {
    public init() {}

    public func recognizeText(in image: CGImage) async throws(OCRProcessingError) -> String {
        guard image.width > 0, image.height > 0 else {
            throw .invalidImage
        }
        if Task.isCancelled {
            throw .cancelled
        }

        #if canImport(Vision) && canImport(ImageIO)
        do {
            let entries: [(text: String, boundingBox: CGRect)] = try autoreleasepool {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.automaticallyDetectsLanguage = true
                request.usesLanguageCorrection = true

                let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
                try handler.perform([request])

                let observations = request.results ?? []
                return observations.compactMap { observation in
                    guard let candidate = observation.topCandidates(1).first else { return nil }
                    let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return nil }
                    return (trimmed, observation.boundingBox)
                }
            }

            if Task.isCancelled {
                throw OCRProcessingError.cancelled
            }

            let assembled = Self.assembleReadingOrderText(from: entries)
            guard !assembled.isEmpty else {
                throw OCRProcessingError.noTextDetected
            }
            return assembled
        } catch let ocrError as OCRProcessingError {
            throw ocrError
        } catch is CancellationError {
            throw .cancelled
        } catch {
            throw .failed(error.localizedDescription)
        }
        #else
        throw .failed("Vision framework unavailable on this platform.")
        #endif
    }

    /// Orders normalized Vision bounding-box text fragments into natural top-to-bottom, left-to-right reading order.
    public nonisolated static func assembleReadingOrderText(
        from entries: [(text: String, boundingBox: CGRect)]
    ) -> String {
        let nonEmpty = entries.compactMap { entry -> (text: String, box: CGRect)? in
            let cleaned = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return nil }
            return (cleaned, entry.boundingBox)
        }
        guard !nonEmpty.isEmpty else { return "" }

        // Sort top-to-bottom in Vision normalized coordinates (origin at bottom-left, larger midY is higher).
        let sortedByY = nonEmpty.sorted { lhs, rhs in
            if abs(lhs.box.midY - rhs.box.midY) > 0.0001 {
                return lhs.box.midY > rhs.box.midY
            }
            return lhs.box.minX < rhs.box.minX
        }

        var rows: [[(text: String, box: CGRect)]] = []
        for item in sortedByY {
            if var lastRow = rows.last, let anchor = lastRow.first {
                let rowTolerance = max(0.008, min(anchor.box.height, item.box.height) * 0.45)
                if abs(item.box.midY - anchor.box.midY) <= rowTolerance {
                    lastRow.append(item)
                    rows[rows.count - 1] = lastRow
                    continue
                }
            }
            rows.append([item])
        }

        let lines: [String] = rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }
                .map(\.text)
                .joined(separator: " ")
        }

        return lines.joined(separator: "\n")
    }
}
