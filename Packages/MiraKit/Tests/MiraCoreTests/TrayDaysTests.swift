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

    @Test func theWeekIsNamedRightAndChipsAreShort() {
        let next = (7..<14).map { mon.adding(days: $0) }
        #expect(TrayDays.title(next, today: mon.adding(days: 2)) == "Next week")
        #expect(TrayDays.title([mon.adding(days: 3)], today: mon) == "This week")
        #expect(TrayDays.title([mon.adding(days: 14)], today: mon) == "Week of Jan 4")
        #expect(TrayDays.chip(mon.adding(days: 7), today: mon) == "Mon 28")
        #expect(TrayDays.chip(mon.adding(days: 11), today: mon) == "Fri 1")
        #expect(TrayDays.chip(mon.adding(days: 1), today: mon) == "Tomorrow")
    }
}
