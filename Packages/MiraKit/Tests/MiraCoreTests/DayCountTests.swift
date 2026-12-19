import Testing
@testable import MiraCore

/// Sweep 7: a countdown says how long to go, "Today" on the day, and "since" after; never
/// "0 days until" for ever.
struct DayCountTests {
    let today = LocalDay(year: 2026, month: 12, day: 18)!

    @Test func countsDownThenSince() {
        #expect(DayCount.words(today.adding(days: 12), since: false, today: today) == .init(big: "12", line: "days to go"))
        #expect(DayCount.words(today.adding(days: 1), since: false, today: today) == .init(big: "1", line: "day to go"))
        #expect(DayCount.words(today, since: false, today: today).big == "Today")
        let past = DayCount.words(today.adding(days: -3), since: false, today: today)
        #expect(past.big == "3")
        #expect(past.line.hasPrefix("days since "))
    }

    @Test func daysSince() {
        #expect(DayCount.words(today.adding(days: -1), since: true, today: today).line.hasPrefix("day since "))
        #expect(DayCount.words(today, since: true, today: today).line == "starting today")
        #expect(DayCount.words(nil, since: true, today: today).line == "")
    }
}
