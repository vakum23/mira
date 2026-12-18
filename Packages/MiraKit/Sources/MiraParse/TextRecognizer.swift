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

    /// Words a planner hears a lot that Vision's dictionary may rank low in handwriting.
    public static let plannerWords: [String] = [
        "vet", "dentist", "doctor", "pharmacy", "groceries", "laundry", "pickup", "dropoff", "call", "text",
        "email", "book", "pay", "rent", "bills", "gym", "yoga", "pilates", "standup", "meeting", "review",
        "deadline", "birthday", "anniversary", "venue", "wedding", "flight", "hotel", "packing", "errands",
        "today", "tonight", "tomorrow", "mon", "tue", "wed", "thu", "fri", "sat", "sun",
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "am", "pm", "noon", "every", "morning", "evening", "re:", "w/",
    ]

    /// How to read: the settings the handwriting bench compares.
    public struct ReadOptions: Sendable {
        public var languageCorrection = true
        /// Pin to US English rather than letting Vision guess the language.
        public var pinned = true
        public var useCustomWords = true
        /// Look at this many of Vision's guesses per piece and keep the one with the most
        /// planner and personal words (Vision's own order breaks ties).
        public var candidates = 1
        /// Join pieces that share a line.
        public var join = true
        public init(languageCorrection: Bool = true, pinned: Bool = true, useCustomWords: Bool = true, candidates: Int = 1, join: Bool = true) {
            self.join = join
            self.languageCorrection = languageCorrection
            self.pinned = pinned
            self.useCustomWords = useCustomWords
            self.candidates = candidates
        }
    }

    /// Lines in reading order, top to bottom.
    ///
    /// Vision often splits one handwritten line into several pieces ("call the vet" and "today");
    /// pieces that share a line are joined left to right. `customWords` (people, projects, habits)
    /// steer the language correction towards the user's own words.
    @available(iOS 18, macOS 15, *)
    public static func lines(in image: CGImage, customWords: [String] = [], options: ReadOptions = ReadOptions()) async throws -> [RecognizedLine] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = options.languageCorrection
        let words = Array(Set(plannerWords + customWords.flatMap { $0.split(separator: " ").map(String.init) + [$0] }))
        if options.pinned {
            request.automaticallyDetectsLanguage = false
            request.recognitionLanguages = [Locale.Language(identifier: "en-US")]
        }
        if options.useCustomWords { request.customWords = words }
        let known = Set(words.map { $0.lowercased() })
        let observations = try await request.perform(on: image)
        let w = Double(image.width), h = Double(image.height)
        let pieces = observations
            .compactMap { obs -> RecognizedLine? in
                let guesses = obs.topCandidates(max(1, options.candidates))
                guard let top = best(guesses.map { ($0.string, Double($0.confidence)) }, known: known) else { return nil }
                let r = obs.boundingBox.cgRect
                // Vision's normalised rects have a bottom-left origin.
                let bounds = LineBounds(x: r.minX * w, y: (1 - r.maxY) * h, width: r.width * w, height: r.height * h)
                return RecognizedLine(text: top.0, bounds: bounds, confidence: top.1)
            }
        return options.join ? joinPieces(pieces) : pieces.sorted { $0.bounds.y < $1.bounds.y }
    }

    /// Of Vision's guesses, in its own order, the first with the most known words.
    static func best(_ guesses: [(String, Double)], known: Set<String>) -> (String, Double)? {
        func score(_ s: String) -> Int {
            s.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != ":" && $0 != "/" })
                .filter { known.contains(String($0)) }.count
        }
        var pick: (String, Double)?
        var top = -1
        for g in guesses where score(g.0) > top { pick = g; top = score(g.0) }
        return pick
    }

    /// Joins pieces whose middles sit within each other's height into one line, left to right.
    public static func joinPieces(_ pieces: [RecognizedLine]) -> [RecognizedLine] {
        var rows: [[RecognizedLine]] = []
        for piece in pieces.sorted(by: { $0.bounds.y < $1.bounds.y }) {
            let mid = piece.bounds.y + piece.bounds.height / 2
            if let i = rows.firstIndex(where: { row in
                row.contains { other in
                    let otherMid = other.bounds.y + other.bounds.height / 2
                    return abs(mid - otherMid) < max(piece.bounds.height, other.bounds.height) * 0.5
                }
            }) {
                rows[i].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { row in
            let ordered = row.sorted { $0.bounds.x < $1.bounds.x }
            let minX = ordered.map(\.bounds.x).min() ?? 0
            let minY = ordered.map(\.bounds.y).min() ?? 0
            let maxX = ordered.map { $0.bounds.x + $0.bounds.width }.max() ?? 0
            let maxY = ordered.map { $0.bounds.y + $0.bounds.height }.max() ?? 0
            return RecognizedLine(text: ordered.map(\.text).joined(separator: " "),
                                  bounds: LineBounds(x: minX, y: minY, width: maxX - minX, height: maxY - minY),
                                  confidence: ordered.map(\.confidence).min() ?? 0)
        }
        .sorted { $0.bounds.y < $1.bounds.y }
    }
}
#endif
