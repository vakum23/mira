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
