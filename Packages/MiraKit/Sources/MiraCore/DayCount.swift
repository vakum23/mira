import Foundation

/// The words on a "days until" or "days since" tile. A countdown that has passed doesn't say
/// "0 days to go" for ever: on the day it says "Today", after it "Passed" and how long ago.
public enum DayCount {
    public struct Words: Equatable, Sendable {
        public let big: String
        public let line: String
    }

    /// A countdown whose day has gone by: its tile offers a new date.
    public static func hasPassed(_ day: LocalDay?, today: LocalDay) -> Bool {
        day.map { today.days(until: $0) < 0 } ?? false
    }

    public static func words(_ day: LocalDay?, since: Bool, today: LocalDay) -> Words {
        guard let day else { return Words(big: "—", line: "") }
        if since {
            let n = max(0, day.days(until: today))
            return Words(big: "\(n)", line: n == 0 ? "starting today" : "\(n == 1 ? "day" : "days") since \(Labels.monthDay(day))")
        }
        let n = today.days(until: day)
        if n > 0 { return Words(big: "\(n)", line: n == 1 ? "day to go" : "days to go") }
        if n == 0 { return Words(big: "Today", line: Labels.monthDay(day)) }
        // Gone by: it says so, never a number that counts up under "counting down".
        return Words(big: "Passed", line: "\(Labels.monthDay(day)) · \(-n == 1 ? "yesterday" : "\(-n) days ago")")
    }
}
