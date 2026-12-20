import Testing
@testable import MiraCore

private func d(_ s: String) -> LocalDay { LocalDay(iso: s)! }

@Suite("LocalDay")
struct LocalDayTests {
    @Test func roundTripsThroughDayNumbers() {
        for iso in ["1970-01-01", "2000-02-29", "2026-12-17", "2027-03-01", "1999-12-31"] {
            let day = d(iso)
            #expect(LocalDay(dayNumber: day.dayNumber) == day)
            #expect(day.iso == iso)
        }
    }

    @Test func knowsWeekdays() {
        #expect(d("2026-12-14").weekday == .monday)
        #expect(d("2026-12-17").weekday == .thursday)
        #expect(d("2026-12-20").weekday == .sunday)
        #expect(d("1970-01-01").weekday == .thursday)
    }

    @Test func addsDaysAcrossMonthsAndYears() {
        #expect(d("2026-12-31").adding(days: 1) == d("2027-01-01"))
        #expect(d("2028-02-28").adding(days: 1) == d("2028-02-29"))
        #expect(d("2027-03-01").adding(days: -1) == d("2027-02-28"))
    }

    @Test func rejectsDaysThatDontExist() {
        #expect(LocalDay(iso: "2027-02-29") == nil)
        #expect(LocalDay(iso: "2026-13-01") == nil)
        #expect(LocalDay(iso: "26-12-01") == nil)
    }

    @Test func startsWeeksOnTheChosenDay() {
        #expect(d("2026-12-17").startOfWeek(.monday) == d("2026-12-14"))
        #expect(d("2026-12-17").startOfWeek(.sunday) == d("2026-12-13"))
        #expect(d("2026-12-13").startOfWeek(.sunday) == d("2026-12-13"))
    }

    @Test func clampsMonthsForShortMonths() {
        #expect(d("2027-01-31").addingClamped(months: 1) == d("2027-02-28"))
        #expect(d("2027-01-31").adding(months: 1) == nil)
    }
}

@Suite("Recurrence engine")
struct RecurrenceTests {
    let start = d("2026-12-17") // a Thursday

    @Test func onceOnlyLandsOnItsDay() {
        #expect(RecurrenceEngine.occurs(nil, start: start, on: start))
        #expect(!RecurrenceEngine.occurs(.once, start: start, on: start.adding(days: 7)))
    }

    @Test func neverLandsBeforeTheStart() {
        #expect(!RecurrenceEngine.occurs(.daily, start: start, on: start.adding(days: -1)))
    }

    @Test func daily() {
        #expect(RecurrenceEngine.occurs(.daily, start: start, on: d("2027-01-04")))
    }

    @Test func weekdaysSkipWeekends() {
        #expect(RecurrenceEngine.occurs(.weekdays, start: start, on: d("2026-12-18")))
        #expect(!RecurrenceEngine.occurs(.weekdays, start: start, on: d("2026-12-19")))
        #expect(!RecurrenceEngine.occurs(.weekdays, start: start, on: d("2026-12-20")))
        #expect(RecurrenceEngine.occurs(.weekdays, start: start, on: d("2026-12-21")))
    }

    @Test func weeklyDefaultsToTheStartDay() {
        #expect(RecurrenceEngine.occurs(.weekly(), start: start, on: d("2026-12-24")))
        #expect(!RecurrenceEngine.occurs(.weekly(), start: start, on: d("2026-12-23")))
    }

    @Test func weeklyOnChosenDays() {
        let rule = RepeatRule.weekly([.monday, .thursday])
        let hits = RecurrenceEngine.occurrences(rule, start: start, in: d("2026-12-14")...d("2026-12-31"))
        #expect(hits.map(\.iso) == ["2026-12-17", "2026-12-21", "2026-12-24", "2026-12-28", "2026-12-31"])
    }

    @Test func monthlyOnTheSameDate() {
        #expect(RecurrenceEngine.occurs(.monthly, start: start, on: d("2027-01-17")))
        #expect(!RecurrenceEngine.occurs(.monthly, start: start, on: d("2027-01-18")))
    }

    @Test func monthlySkipsMonthsThatAreTooShort() {
        let s = d("2027-01-31")
        let hits = RecurrenceEngine.occurrences(.monthly, start: s, in: s...d("2027-05-31"))
        #expect(hits.map(\.iso) == ["2027-01-31", "2027-03-31", "2027-05-31"])
    }

    @Test func everyThreeDays() {
        let rule = RepeatRule(freq: .custom, every: 3, unit: .day)
        let hits = RecurrenceEngine.occurrences(rule, start: start, in: start...d("2026-12-27"))
        #expect(hits.map(\.iso) == ["2026-12-17", "2026-12-20", "2026-12-23", "2026-12-26"])
    }

    @Test func everyOtherWeekOnChosenDays() {
        // Weeks count Monday to Sunday from the start's week (Dec 14). Dec 28 week is the next hit.
        let rule = RepeatRule(freq: .custom, every: 2, unit: .week, days: [.tuesday, .thursday])
        let hits = RecurrenceEngine.occurrences(rule, start: start, in: start...d("2027-01-10"))
        #expect(hits.map(\.iso) == ["2026-12-17", "2026-12-29", "2026-12-31"])
    }

    @Test func everyTwoMonths() {
        let rule = RepeatRule(freq: .custom, every: 2, unit: .month)
        #expect(!RecurrenceEngine.occurs(rule, start: start, on: d("2027-01-17")))
        #expect(RecurrenceEngine.occurs(rule, start: start, on: d("2027-02-17")))
    }

    @Test func stopsAfterUntil() {
        let rule = RepeatRule(freq: .daily, until: d("2026-12-19"))
        #expect(RecurrenceEngine.occurs(rule, start: start, on: d("2026-12-19")))
        #expect(!RecurrenceEngine.occurs(rule, start: start, on: d("2026-12-20")))
        #expect(RecurrenceEngine.occurrences(rule, start: start, in: start...d("2027-01-31")).count == 3)
    }

    @Test func findsTheNextDay() {
        #expect(RecurrenceEngine.next(.weekdays, start: start, after: d("2026-12-18")) == d("2026-12-21"))
        #expect(RecurrenceEngine.next(.once, start: start, after: start) == nil)
        #expect(RecurrenceEngine.next(.once, start: start, after: d("2026-12-01")) == start)
    }

    @Test func survivesACodableRoundTrip() throws {
        let rule = RepeatRule(freq: .custom, every: 2, unit: .week, days: [.thursday, .monday], until: d("2027-06-30"))
        let data = try JSONEncoder().encode(rule)
        #expect(try JSONDecoder().decode(RepeatRule.self, from: data) == rule)
        #expect(rule.days == [.monday, .thursday])
    }
}

import Foundation

/// Calendar review, architect 10: "every 2 weeks" counts her weeks, whatever day they start on.
@Suite("Recurrence week start")
struct RecurrenceWeekStartTests {
    // Every 2 weeks on Sunday and Monday, from Sunday Dec 13 2026.
    let rule = RepeatRule(freq: .custom, every: 2, unit: .week, days: [.sunday, .monday])
    let start = d("2026-12-13")

    @Test func sundayWeeksKeepSundayAndMondayTogether() {
        let shown = RecurrenceEngine.occurrences(rule, start: start, in: d("2026-12-13")...d("2026-12-31"), weekStart: .sunday)
        #expect(shown == [d("2026-12-13"), d("2026-12-14"), d("2026-12-27"), d("2026-12-28")])
    }

    @Test func mondayWeeksAreUnchanged() {
        // In Monday weeks that Sunday ends one week and the Monday starts the next.
        #expect(RecurrenceEngine.occurs(rule, start: start, on: d("2026-12-14")) == false)
        #expect(RecurrenceEngine.occurs(rule, start: start, on: d("2026-12-21"), weekStart: .monday))
        #expect(RecurrenceEngine.next(rule, start: start, after: d("2026-12-14"), weekStart: .sunday) == d("2026-12-27"))
    }
}
