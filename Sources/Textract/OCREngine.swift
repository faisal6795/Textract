import Vision
import CoreGraphics
import Foundation

// MARK: - OCR Engine
enum OCREngine {

    /// Runs Vision text recognition on `image` and returns cleaned, joined text in natural reading order.
    static func recognize(image: CGImage) async -> String {
        await withCheckedContinuation { continuation in
            Task.detached(priority: .userInitiated) {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                request.automaticallyDetectsLanguage = true

                let handler = VNImageRequestHandler(cgImage: image, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: "")
                    return
                }

                guard let observations = request.results, !observations.isEmpty else {
                    continuation.resume(returning: "")
                    return
                }

                // Sort top-to-bottom, left-to-right:
                // Vision boundingBox has (0,0) at bottom-left, so higher midY is higher on screen.
                let sorted = observations.sorted { a, b in
                    let diffY = a.boundingBox.midY - b.boundingBox.midY
                    if abs(diffY) > 0.03 {
                        return a.boundingBox.midY > b.boundingBox.midY
                    }
                    return a.boundingBox.minX < b.boundingBox.minX
                }

                let lines = sorted.compactMap { $0.topCandidates(1).first?.string }
                let joined = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                continuation.resume(returning: joined)
            }
        }
    }
}
