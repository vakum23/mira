import Testing
@testable import MiraCore

struct TrayDaysTests {
    let mon = LocalDay(iso: "2026-12-21")!

    @Test func theWeekFromTodayOn() {
        let week = (0..<7).map { mon.adding(days: $0) }
        #expect(TrayDays.quick(week: week, today: mon.adding(days: 3)) == Array(week.suffix(4)))
        #expect(TrayDays.quick(week: week, today: mon.adding(days: -2)) == week)
    }

    @Test func aPastWeekOffersTheNextSevenDays() {
        let week = (0..<7).map { mon.adding(days: $0 - 14) }
        #expect(TrayDays.quick(week: week, today: mon) == (0..<7).map { mon.adding(days: $0) })
        #expect(TrayDays.quick(week: [], today: mon).count == 7)
    }
}
