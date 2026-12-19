#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraServices
import MiraPreviewData

/// Feature review part 1 (Design/feature-review/01-today.md): rules that used to live in Today's
/// views, now in queries, one test each.
@MainActor
struct TodayReviewTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }
    var commands: Commands { Commands(context: context, today: { Self.day }) }
    static let day = LocalDay(iso: "2026-12-17")!

    func cal(_ id: String, _ start: Int?, _ len: Int?) -> CalendarEvent {
        CalendarEvent(id: id, title: id, day: Self.day, startMinute: start, durationMinutes: len,
                      calendarID: "work", calendarTitle: "Work", colorHex: "#333333")
    }

    /// Architect 1: at 5:30 with an event from 5 to 6, Close out waits; after 6 it comes.
    @Test func closeOutWaitsForTheLastEvent() throws {
        _ = try commands.add(EntryDraft(kind: .event, title: "drinks", day: Self.day, startMinute: 17 * 60, durationMinutes: 60))
        #expect(!queries.closeOutDue(on: Self.day, minute: 17 * 60 + 30, closeFrom: 17 * 60, calendar: []))
        #expect(queries.closeOutDue(on: Self.day, minute: 18 * 60, closeFrom: 17 * 60, calendar: []))
        // Never before her own time, even with nothing on.
        #expect(!queries.closeOutDue(on: Self.day, minute: 16 * 60, closeFrom: 17 * 60, calendar: []))
        // A calendar event later in the evening holds it too.
        #expect(!queries.closeOutDue(on: Self.day, minute: 19 * 60, closeFrom: 17 * 60, calendar: [cal("trivia", 21 * 60, 60)]))
    }

    /// Architect 4 / designer 2 / UI 7: one count; a linked calendar event once, the work band and
    /// all-day events not at all, and only what the calendar switches let through.
    @Test func oneCountForTodaysHeaders() throws {
        let (linked, _) = try commands.add(EntryDraft(kind: .event, title: "dentist", day: Self.day, startMinute: 10 * 60, durationMinutes: 45))
        linked.calendarItemID = "dentist"
        _ = try commands.add(EntryDraft(kind: .event, title: "work from home", day: Self.day, startMinute: 9 * 60, durationMinutes: 8 * 60))
        _ = try commands.add(EntryDraft(kind: .task, title: "buy stamps", day: Self.day))
        _ = try commands.add(EntryDraft(kind: .task, title: "call the vet", day: Self.day, startMinute: 15 * 60))
        let calendar = [cal("dentist", 10 * 60, 45), cal("standup", 9 * 60 + 30, 15), cal("holiday", nil, nil)]
        let c = queries.dayCounts(on: Self.day, calendar: calendar)
        #expect(c.events == 2, "the dentist once and the standup; no work band, no all-day")
        #expect(c.tasks == 2)
        #expect(queries.dayCounts(on: Self.day, calendar: []).events == 1, "a switched-off calendar adds nothing")
    }

    /// Architect 6: every "N of M done" reads one query, with a scope.
    @Test func taskCountsHaveOneSource() throws {
        let (a, _) = try commands.add(EntryDraft(kind: .task, title: "buy stamps", day: Self.day))
        _ = try commands.add(EntryDraft(kind: .task, title: "call the vet", day: Self.day, startMinute: 15 * 60))
        _ = commands.toggleDone(a)
        #expect(queries.taskCount(on: Self.day, scope: .untimed) == (1, 1))
        #expect(queries.taskCount(on: Self.day, scope: .all) == (1, 2))
    }

    /// Architect 2: two records for one day (two devices before a sync) read as one, and stay one.
    @Test func twoDayRecordsForOneDayMerge() throws {
        let a = DayRecord(day: Self.day), b = DayRecord(day: Self.day)
        a.startedAt = Date(timeIntervalSince1970: 1_000); a.intention = "slow morning"; a.doneStepIDs = ["s1"]
        b.closedAt = Date(timeIntervalSince1970: 9_000); b.closeNote = "good day"; b.doneStepIDs = ["s2"]; b.dismissedStart = true
        context.insert(a); context.insert(b)
        let r = try #require(queries.dayRecord(on: Self.day))
        #expect(r.startedAt == Date(timeIntervalSince1970: 1_000) && r.intention == "slow morning")
        #expect(r.closedAt == Date(timeIntervalSince1970: 9_000) && r.closeNote == "good day")
        #expect(Set(r.doneStepIDs) == ["s1", "s2"] && r.dismissedStart)
        // The same one every time, and the other is gone.
        #expect(queries.dayRecord(on: Self.day)?.id == r.id)
        let live = try context.fetch(FetchDescriptor<DayRecord>()).filter { $0.deletedAt == nil }
        #expect(live.count == 1)
        // A write after the merge goes to that one record.
        _ = commands.startDay(Self.day, intention: "new line")
        #expect(try context.fetch(FetchDescriptor<DayRecord>()).filter { $0.deletedAt == nil }.count == 1)
    }

    /// Architect 5: one sleep reading for Start the day and the Sleep tile.
    @Test func sleepReadsTheSameEverywhere() {
        let r = SleepReading(minutes: 6 * 60 + 30, goalHours: 8)
        #expect(r.score == 81 && r.word == "rested" && r.line == "score 81 · rested")
        #expect(SleepReading(minutes: 4 * 60).word == "short")
        #expect(SleepReading(minutes: 5 * 60 + 30).word == nil && SleepReading(minutes: 5 * 60 + 30).line == "score 69")
        #expect(HealthMetric.sleepMinutes.shown(480) == 8 && HealthMetric.sleepMinutes.shownUnit == "hours")
        #expect(HealthMetric.sleepMinutes.suggestedGoalShown == 8 && HealthMetric.steps.shown(900) == 900)
    }

    /// UI 9: one answer a day. The same answer again changes nothing; another replaces it.
    @Test func aDailyCheckTakesOneAnswerADay() throws {
        let t = Tracker(kind: .custom, name: "energy", style: .faces)
        context.insert(t)
        #expect(commands.answer(t, on: Self.day, value: 1) != nil)
        #expect(commands.answer(t, on: Self.day, value: 1) == nil)
        let change = try #require(commands.answer(t, on: Self.day, value: 0))
        let live: () -> Int = { (t.logs ?? []).filter { $0.deletedAt == nil }.count }
        #expect(live() == 1)
        #expect(t.latest(on: Self.day)?.value == 0)
        try change.revert()
        #expect(live() == 1)
        #expect(t.latest(on: Self.day)?.value == 1)
    }

    /// Designer 4 and 5: Close out says what tomorrow starts with; Day closed says what moved.
    @Test func closeOutNamesTomorrowAndWhatMoved() throws {
        let (dress, _) = try commands.add(EntryDraft(kind: .task, title: "dress", day: Self.day))
        _ = try commands.add(EntryDraft(kind: .event, title: "standup", day: Self.day.adding(days: 1), startMinute: 9 * 60 + 30, durationMinutes: 15))
        #expect(queries.tomorrowLine(after: Self.day, calendar: []).hasPrefix("Tomorrow starts with standup at 9:30"))
        _ = commands.closeDay(Self.day, note: "")
        #expect(queries.movedOn(from: Self.day).map(\.entry.id) == [dress.id])
    }

    /// Architect 14: a Watch and a sleep app recording the same night count it once.
    @Test func overlappingSleepCountsOnce() {
        let t0 = Date(timeIntervalSince1970: 0)
        let h: (Double) -> Date = { t0.addingTimeInterval($0 * 3600) }
        #expect(Spans.coveredSeconds([(h(0), h(7)), (h(1), h(7.5)), (h(9), h(10))]) == 8.5 * 3600)
        #expect(Spans.coveredSeconds([(h(0), h(7))], within: h(2)...h(20)) == 5 * 3600)
        #expect(Spans.coveredSeconds([]) == 0)
    }

    /// Architect 12: a running total reads the same on Today and the widget, from its start.
    @Test func aRunningTotalCountsFromItsStart() throws {
        var c = TrackerConfig(mode: .number)
        c.number = .goal; c.start = 1_200
        let (t, _) = try commands.addTracker(name: "saving for Japan", config: c, unit: "$", goal: 3_000)
        _ = commands.log(t, on: Self.day.adding(days: -1), value: 0)
        _ = commands.log(t, on: Self.day, value: 50)
        #expect(queries.shownValue(of: t, on: Self.day) == 1_250)
    }

    /// Architect 8: an amount habit's quick tap logs the same everywhere.
    @Test func oneQuickStepForAmountHabits() {
        #expect(HabitRhythm.amountPerDay(8).quickStep == 4)
        #expect(HabitRhythm.amountPerDay(1).quickStep == 1)
        #expect(HabitRhythm.daily.quickStep == nil)
    }
}
#endif
