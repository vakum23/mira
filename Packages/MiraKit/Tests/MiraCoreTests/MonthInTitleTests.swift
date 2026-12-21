import Testing
@testable import MiraCore

@Suite("A month named in a task's title")
struct MonthInTitleTests {
    let today = LocalDay(year: 2026, month: 12, day: 21)!

    @Test func readsTheMonth() {
        #expect(MonthInTitle.month(in: "send money for the wall (june)") == 6)
        #expect(MonthInTitle.month(in: "Dec rent") == 12)
        #expect(MonthInTitle.month(in: "pay (march)") == 3)
        #expect(MonthInTitle.month(in: "pay (may)") == 5)
        #expect(MonthInTitle.month(in: "you may call") == nil)
        #expect(MonthInTitle.month(in: "decide on paint") == nil)
        #expect(MonthInTitle.month(in: "march or june") == nil)
        #expect(MonthInTitle.month(in: "buy a lamp") == nil)
    }

    @Test func offersTheNextSuchMonthsLastDay() {
        #expect(MonthInTitle.suggestion(for: "pay (december)", today: today) == LocalDay(year: 2026, month: 12, day: 31))
        #expect(MonthInTitle.suggestion(for: "pay (march)", today: today) == LocalDay(year: 2027, month: 3, day: 31))
        #expect(MonthInTitle.suggestion(for: "pay (feb)", today: LocalDay(year: 2027, month: 1, day: 5)!) == LocalDay(year: 2027, month: 2, day: 28))
        #expect(MonthInTitle.suggestion(for: "buy a lamp", today: today) == nil)
    }
}
