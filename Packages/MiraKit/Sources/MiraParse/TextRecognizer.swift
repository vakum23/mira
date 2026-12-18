#if canImport(Vision)
import Foundation
import CoreGraphics
import Vision
import MiraCore

/// One line of text Vision read from ink or a photo, with where it sits.
public struct RecognizedLine: Sendable, Equatable {
    public var text: String
    /// In the image's coordinates, top-left origin.
    public var bounds: LineBounds
    public var confidence: Double

    public init(text: String, bounds: LineBounds, confidence: Double) {
        self.text = text
        self.bounds = bounds
        self.confidence = confidence
    }
}

/// Reads handwriting and printed text with Vision, on the device.
public enum TextRecognizer {

    /// Lines in reading order, top to bottom.
    @available(iOS 18, macOS 15, *)
    public static func lines(in image: CGImage) async throws -> [RecognizedLine] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let observations = try await request.perform(on: image)
        let w = Double(image.width), h = Double(image.height)
        return observations
            .compactMap { obs -> RecognizedLine? in
                guard let top = obs.topCandidates(1).first else { return nil }
                let r = obs.boundingBox.cgRect
                // Vision's normalised rects have a bottom-left origin.
                let bounds = LineBounds(x: r.minX * w, y: (1 - r.maxY) * h, width: r.width * w, height: r.height * h)
                return RecognizedLine(text: top.string, bounds: bounds, confidence: Double(top.confidence))
            }
            .sorted { $0.bounds.y < $1.bounds.y }
    }
}
#endif
