import Foundation

/// How a night's sleep reads, the same on Start the day and the Sleep tile: a score against the
/// goal, "rested" from 80, "short" under 60, and nothing in between.
public struct SleepReading: Equatable, Sendable {
    public let score: Int
    public let word: String?

    public init(minutes: Double, goalHours: Double = 8) {
        let goal = max(1, goalHours) * 60
        score = min(100, Int((minutes / goal * 100).rounded()))
        word = score >= 80 ? "rested" : score < 60 ? "short" : nil
    }

    /// "score 81 · rested", or "score 70" in between.
    public var line: String { word.map { "score \(score) · \($0)" } ?? "score \(score)" }
}

/// Time covered by overlapping spans, each counted once: a Watch and a sleep app recording the
/// same night add up to the night, not twice it.
public enum Spans {
    public static func coveredSeconds(_ spans: [(start: Date, end: Date)], within window: ClosedRange<Date>? = nil) -> TimeInterval {
        let clipped = spans.compactMap { s -> (Date, Date)? in
            var a = s.start, b = s.end
            if let w = window { a = max(a, w.lowerBound); b = min(b, w.upperBound) }
            return b > a ? (a, b) : nil
        }.sorted { $0.0 < $1.0 }
        var total: TimeInterval = 0
        var current: (Date, Date)?
        for s in clipped {
            if let c = current, s.0 <= c.1 { current = (c.0, max(c.1, s.1)) }
            else {
                if let c = current { total += c.1.timeIntervalSince(c.0) }
                current = s
            }
        }
        if let c = current { total += c.1.timeIntervalSince(c.0) }
        return total
    }
}
