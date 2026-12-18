import Foundation

/// When someone is usually awake, as minutes after midnight. End before start means the day runs
/// past midnight (a night owl awake 10 PM to 4 AM). Mira plans free time and nudges inside it and
/// draws the rest of the day as asleep. Nothing assumes a job or working hours.
public struct AwakeHours: Codable, Equatable, Sendable {
    public var start: Int
    public var end: Int

    public init(start: Int, end: Int) {
        self.start = Self.wrap(start)
        self.end = Self.wrap(end)
    }

    public static let standard = AwakeHours(start: 7 * 60, end: 23 * 60)

    static func wrap(_ m: Int) -> Int { ((m % 1440) + 1440) % 1440 }

    /// True when the awake stretch crosses midnight.
    public var overnight: Bool { end < start }

    /// Minutes awake in a day.
    public var length: Int { start == end ? 1440 : (end - start + 1440) % 1440 }

    public func contains(_ minute: Int) -> Bool {
        let m = Self.wrap(minute)
        if start == end { return true }
        return overnight ? (m >= start || m < end) : (m >= start && m < end)
    }

    /// The awake stretches that fall inside one calendar day, as half-open minute ranges in 0...1440.
    public var awakeSpans: [Range<Int>] {
        if start == end { return [0..<1440] }
        return overnight ? [0..<end, start..<1440].filter { !$0.isEmpty } : [start..<end]
    }

    /// The asleep stretches inside one calendar day, the complement of `awakeSpans`.
    public var asleepSpans: [Range<Int>] {
        if start == end { return [] }
        return overnight ? [end..<start] : [0..<start, end..<1440].filter { !$0.isEmpty }
    }

    /// Free stretches of at least `minimum` minutes inside the awake hours, given busy ranges
    /// (start, end) in minutes on the same day, from `after` onward.
    public func freeGaps(busy: [(Int, Int)], minimum: Int = 60, after: Int = 0) -> [(Int, Int)] {
        let taken = busy.map { (max(0, $0.0), min(1440, $0.1)) }.filter { $0.1 > $0.0 }.sorted { $0.0 < $1.0 }
        var out: [(Int, Int)] = []
        for span in awakeSpans {
            var cur = max(span.lowerBound, after)
            for (a, b) in taken where b > cur && a < span.upperBound {
                if min(a, span.upperBound) - cur >= minimum { out.append((cur, min(a, span.upperBound))) }
                cur = max(cur, b)
            }
            if span.upperBound - cur >= minimum { out.append((cur, span.upperBound)) }
        }
        return out
    }

    /// Quiet hours for nudges: everything outside the awake hours.
    public var quiet: (start: Int, end: Int) { (end, start) }
}
