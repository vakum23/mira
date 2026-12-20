#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraServices
import MiraPreviewData

/// Feature review part 2 (Design/feature-review/02-calendar.md): one day timeline that Today,
/// Calendar, Plan my day and the counts all read.
@MainActor
struct DayTimelineTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }
    var commands: Commands { Commands(context: context, today: { Self.day }) }
    static let day = LocalDay(iso: "2026-12-17")!

    func cal(_ id: String, _ start: Int?, _ len: Int?, extra: Int = 0, item: String? = nil) -> CalendarEvent {
        CalendarEvent(id: id, title: id, day: Self.day, startMinute: start, durationMinutes: len,
                      calendarID: "home", calendarTitle: "Home", colorHex: "#333333", extraDays: extra, itemID: item)
    }

    /// Architect 1: the band cut-off, the default lengths and linked events are one rule.
    @Test func oneRuleForBandsLengthsAndLinks() throws {
        let (linked, _) = try commands.add(EntryDraft(kind: .event, title: "dentist", day: Self.day, startMinute: 10 * 60, durationMinutes: 45))
        linked.calendarItemID = "ek-dentist"
        _ = try commands.add(EntryDraft(kind: .event, title: "work from home", day: Self.day, startMinute: 9 * 60, durationMinutes: 8 * 60))
        _ = try commands.add(EntryDraft(kind: .task, title: "call the vet", day: Self.day, startMinute: 15 * 60))
        let t = queries.timeline(on: Self.day, events: [
            cal("ek-dentist@1", 10 * 60, 45, item: "ek-dentist"), cal("drinks", 18 * 60, nil), cal("offsite", 8 * 60, 9 * 60),
        ])
        #expect(t.lines.filter { $0.title == "dentist" }.count == 1, "a linked event shows once, as the entry")
        #expect(t.bands.map(\.title).sorted() == ["offsite", "work from home"], "4 hours or more is a band, Mira's or the calendar's")
        #expect(t.blocks.first { $0.title == "drinks" }?.duration == 60, "an event with no length is an hour")
        #expect(t.blocks.first { $0.title == "call the vet" }?.duration == 30, "a task with no length is half an hour")
        #expect(queries.dayCounts(on: Self.day, calendar: [cal("drinks", 18 * 60, nil)]).events == 2, "the dentist and drinks; the work band is not counted")
    }

    /// Architect 2: 11 PM to 1 AM is a timed block on its first day, not a bar across two days.
    @Test func lateNightEventsStayTimed() {
        #expect(TimelineRules.extraDays(firstDay: Self.day, lastDay: Self.day.adding(days: 1), isAllDay: false, minutes: 120) == 0)
        #expect(TimelineRules.extraDays(firstDay: Self.day, lastDay: Self.day.adding(days: 2), isAllDay: false, minutes: 48 * 60) == 2)
        #expect(TimelineRules.extraDays(firstDay: Self.day, lastDay: Self.day.adding(days: 3), isAllDay: true, minutes: 4 * 1440) == 3)
        let t = queries.timeline(on: Self.day, events: [cal("late flight", 23 * 60, 120)])
        #expect(t.blocks.map(\.title) == ["late flight"])
        #expect(t.spans.isEmpty)
    }

    /// Architect 3: a one-day all-day event is drawn (as a chip), not counted as a timed event.
    @Test func oneDayAllDayEventsAreKept() {
        let t = queries.timeline(on: Self.day, events: [cal("holiday market", nil, nil), cal("winter break", nil, nil, extra: 4)])
        #expect(t.allDay.map(\.title) == ["holiday market"])
        #expect(t.spans.map(\.title) == ["winter break"])
        #expect(t.events.isEmpty)
    }

    /// Lines come in time order with untimed ones first, and a routine with a time is a line.
    @Test func linesAreInTimeOrder() throws {
        _ = try commands.add(EntryDraft(kind: .task, title: "buy stamps", day: Self.day))
        _ = try commands.add(EntryDraft(kind: .task, title: "call the vet", day: Self.day, startMinute: 15 * 60))
        let t = queries.timeline(on: Self.day, events: [cal("standup", 9 * 60, 15)])
        let titles = t.lines.map(\.title)
        #expect(titles.first == "buy stamps")
        #expect(titles.firstIndex(of: "standup")! < titles.firstIndex(of: "call the vet")!)
    }
}
#endif
