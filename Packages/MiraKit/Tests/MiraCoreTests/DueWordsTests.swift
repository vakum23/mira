import Testing
@testable import MiraCore

struct DueWordsTests {
    let today = LocalDay(iso: "2026-12-21")!
    let end = LocalDay(iso: "2026-12-31")!

    @Test func pastDeadlinesAreOverdueNotAhead() {
        let days = ["2026-12-05", "2026-12-07", "2026-12-21", "2026-12-28", "2027-01-09"].compactMap { LocalDay(iso: $0) }
        let c = DueWords.counts(days, today: today, monthEnd: end)
        #expect(c == DueWords.Counts(overdue: 2, thisMonth: 2, later: 1))
        #expect(DueWords.header(c) == "2 overdue · 2 this month · 1 later")
        #expect(DueWords.header(DueWords.Counts(later: 3)) == "3 later")
    }
}

struct MonthDotsTests {
    @Test func dotsMeanBusy() {
        #expect(MonthDots.count(events: 0, due: 0, openTasks: 3) == 0)
        #expect(MonthDots.count(events: 1, due: 0, openTasks: 2) == 1)
        #expect(MonthDots.count(events: 0, due: 0, openTasks: 6) == 1)
        #expect(MonthDots.count(events: 4, due: 2, openTasks: 9) == 3)
    }
}
