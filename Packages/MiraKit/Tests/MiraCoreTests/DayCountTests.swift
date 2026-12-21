import Testing
@testable import MiraCore

/// Sweep 7: a countdown says how long to go, "Today" on the day, and "Passed" after; never
/// "0 days until" for ever.
struct DayCountTests {
    let today = LocalDay(year: 2026, month: 12, day: 18)!

    @Test func countsDownThenSince() {
        #expect(DayCount.words(today.adding(days: 12), since: false, today: today) == .init(big: "12", line: "days to go"))
        #expect(DayCount.words(today.adding(days: 1), since: false, today: today) == .init(big: "1", line: "day to go"))
        #expect(DayCount.words(today, since: false, today: today).big == "Today")
        let past = DayCount.words(today.adding(days: -3), since: false, today: today)
        // UX review W5: a countdown gone by says so, not "3 · days since".
        #expect(past.big == "Passed")
        #expect(past.line.hasSuffix(" · 3 days ago"))
        #expect(DayCount.words(today.adding(days: -1), since: false, today: today).line.hasSuffix("yesterday"))
        #expect(DayCount.hasPassed(today.adding(days: -1), today: today))
        #expect(!DayCount.hasPassed(today, today: today) && !DayCount.hasPassed(nil, today: today))
    }

    @Test func daysSince() {
        #expect(DayCount.words(today.adding(days: -1), since: true, today: today).line.hasPrefix("day since "))
        #expect(DayCount.words(today, since: true, today: today).line == "starting today")
        #expect(DayCount.words(nil, since: true, today: today).line == "")
    }
}
