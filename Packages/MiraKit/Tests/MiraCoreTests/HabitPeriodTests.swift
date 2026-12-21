import Testing
@testable import MiraCore

struct HabitPeriodTests {
    @Test func aDailyHabitCountsTheWholeWeek() {
        #expect(HabitPeriod.week(.daily, metDays: 0, dueDays: 7, times: 0) == "none yet this week")
        #expect(HabitPeriod.week(.daily, metDays: 2, dueDays: 7, times: 2) == "2 of 7 days")
        #expect(HabitPeriod.week(.timesPerWeek(3), metDays: 0, dueDays: 7, times: 1) == "1 of 3 this week")
        #expect(HabitPeriod.rhythm(.daily, unit: nil) == "Every day")
        #expect(HabitPeriod.rhythm(.timesPerWeek(1), unit: nil) == "Once a week")
    }

    @Test func aWeeklyHabitCountsWeeksInAMonth() {
        let dec = LocalDay(iso: "2026-12-01")!   // a Tuesday
        let today = LocalDay(iso: "2026-12-21")!  // a Monday
        let w = HabitPeriod.weeks(in: dec, today: today, weekStart: .monday)
        #expect(w.map(\.iso) == ["2026-12-07", "2026-12-14", "2026-12-21"])
        #expect(HabitPeriod.monthOfWeeks(met: 0, weeks: 3) == "0 of 3 weeks")
        let next = LocalDay(iso: "2027-01-01")!
        #expect(HabitPeriod.weeks(in: next, today: today, weekStart: .monday).isEmpty)
    }
}
