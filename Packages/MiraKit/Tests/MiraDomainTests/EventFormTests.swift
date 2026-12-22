#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
@testable import MiraServices
import MiraParse
import MiraPreviewData
@testable import MiraFeatures
#if canImport(EventKit)
import EventKit
#endif

/// The event form's saving: device calendars through Commands, Mira's own events, and the review row.
@MainActor
@Suite(.serialized)
struct EventFormTests {
    private static var containers: [ModelContainer] = []
    let day = LocalDay(iso: "2026-12-18")!
    let home = DeviceCalendar(id: "home", title: "Home", colorHex: "#000000", allowsWrites: true)
    let work = DeviceCalendar(id: "work", title: "Work", colorHex: "#000000", allowsWrites: true)
    let birthdays = DeviceCalendar(id: "bd", title: "Birthdays", colorHex: "#000000", allowsWrites: false)

    func commands() -> Commands {
        let container = PreviewWorld.makeContainer()
        Self.containers.append(container)
        return PreviewWorld.commands(container.mainContext)
    }
    func source(granted: Bool = true) -> VisibleCalendarSource {
        VisibleCalendarSource(FixedCalendarSource(calendars: [home, work, birthdays], granted: granted))
    }

    @Test func onlySwitchedOnWritableCalendarsAreOffered() {
        let s = source()
        #expect(s.writableCalendars.map(\.id) == ["home", "work"])
        s.shown = { ["work", "bd"] }
        #expect(s.writableCalendars.map(\.id) == ["work"])
        s.shown = { ["bd"] }
        #expect(s.writableCalendars.isEmpty)
        #expect(source(granted: false).writableCalendars.isEmpty)
    }

    @Test func addingGoesToTheCalendarAndUndoes() throws {
        let c = commands(), s = source()
        #expect(s.events(from: day, through: day).isEmpty)   // read once, so a stale copy would show
        let draft = EventDraft(title: " Dinner ", startDay: day, startMinute: 23 * 60, minutes: 120, calendarID: "work",
                               location: "Rosa's", notes: "bring wine", alert: 30)
        let made = try c.addEvent(draft, to: s)
        #expect(made.message == "Added to Work")
        let e = try #require(s.events(from: day, through: day).first)
        #expect(e.title == "Dinner" && e.durationMinutes == 120 && e.extraDays == 0)
        let read = try #require(s.details(of: e)).draft
        #expect(read.location == "Rosa's" && read.notes == "bring wine" && read.alert == 30 && read.endDay == day.adding(days: 1))
        try made.undo?.revert()
        #expect(s.events(from: day, through: day).isEmpty)
        #expect(throws: DomainError.emptyTitle) { try c.addEvent(EventDraft(startDay: day, calendarID: "work"), to: s) }
        #expect(throws: CalendarWriteError.readOnly) { try c.addEvent(EventDraft(title: "x", startDay: day, calendarID: "bd"), to: s) }
    }

    @Test func allDayEventsSpanTheirDays() throws {
        let c = commands(), s = source()
        _ = try c.addEvent(EventDraft(title: "Trip", allDay: day, through: day.adding(days: 2), calendarID: "home"), to: s)
        let e = try #require(s.events(from: day.adding(days: 2), through: day.adding(days: 2)).first)
        #expect(e.isAllDay && e.extraDays == 2)
    }

    @Test func editingAndDeletingUndo() throws {
        let c = commands(), s = source()
        _ = try c.addEvent(EventDraft(title: "Dentist", startDay: day, calendarID: "home"), to: s)
        let e = try #require(s.events(from: day, through: day).first)
        let old = try #require(s.details(of: e)).draft
        var new = old
        new.setStart(day: day.adding(days: 1))
        new.calendarID = "work"
        let saved = try c.updateEvent(e, from: old, to: new, scope: .thisEvent, in: s)
        #expect(s.events(from: day, through: day).isEmpty)
        #expect(s.events(from: day.adding(days: 1), through: day.adding(days: 1)).first?.calendarID == "work")
        try saved.undo?.revert()
        #expect(s.events(from: day, through: day).first?.calendarID == "home")
        let gone = try c.deleteEvent(e, scope: .thisEvent, in: s)
        #expect(s.events(from: day, through: day).isEmpty)
        try gone.undo?.revert()
        #expect(s.events(from: day, through: day).count == 1)
    }

    @Test func aSeriesSaysWhatCantBeUndone() throws {
        let c = commands(), s = source()
        _ = try c.addEvent(EventDraft(title: "Class", startDay: day, calendarID: "home", repeatRule: .weekly([.friday])), to: s)
        let e = try #require(s.events(from: day, through: day).first)
        let details = try #require(s.details(of: e))
        #expect(details.repeats && !details.canBringBack && !details.ownRepeat)
        var new = details.draft
        new.title = "Pottery"
        #expect(try c.updateEvent(e, from: details.draft, to: new, scope: .thisEvent, in: s).undo != nil)
        #expect(try c.updateEvent(e, from: new, to: details.draft, scope: .allFuture, in: s).undo == nil)
        #expect(try c.deleteEvent(e, scope: .allFuture, in: s).undo == nil)
    }

    @Test func aCalendarThatCantChangeSaysWhy() throws {
        let row = CalendarEvent(id: "b", title: "Mum", day: day, startMinute: nil, durationMinutes: nil, calendarID: "bd",
                                calendarTitle: "Birthdays", colorHex: "#000000")
        let s = FixedCalendarSource(events: [row], calendars: [birthdays])
        #expect(s.details(of: row)?.readOnly == EventDetails.calendarReadOnly)
        #expect(throws: CalendarWriteError.readOnly) { try s.updateEvent(row, from: EventDraft(startDay: day, calendarID: "bd"), to: EventDraft(startDay: day, calendarID: "bd"), scope: .thisEvent) }
    }

    @Test func anEventKeptInMiraKeepsItsProject() throws {
        let c = commands()
        let (project, _) = try c.addProject(title: "Wedding")
        var d = EntryDraft(kind: .event, title: "Venue tour", body: "ask about parking", day: day, startMinute: 600, durationMinutes: 60)
        d.project = project
        let (entry, _) = try c.add(d)
        var form = EventDraft(EntryDraft(entry), today: day)
        #expect(form.title == "Venue tour" && form.notes == "ask about parking" && form.minutes == 60)
        form.setStart(minute: 23 * 60 + 30)
        var back = EntryDraft(entry)
        back.take(form)
        let undo = try c.save(entry, draft: back)
        #expect(entry.startMinute == 23 * 60 + 30 && entry.durationMinutes == 60 && entry.project === project)
        try undo.revert()
        #expect(entry.startMinute == 600)
    }

    @Test func theReviewRowTakesTheDetailsAndFilesThem() throws {
        let c = commands()
        var row = ReviewLine(LineToFile(parsed: Queries(c.context).readCaptured("dinner with sam friday at 6pm", on: day)), capturedOn: day)
        row.choose(.event)
        var e = EventDraft(row, today: day)
        #expect(e.startMinute == 18 * 60)
        e.title = "Dinner at Rosa's"
        e.setEnd(minute: 20 * 60)
        e.setStart(day: day.adding(days: 7))
        e.repeatRule = .monthly
        e.notes = "book a table"
        row.take(e)
        #expect(row.text == "Dinner at Rosa's" && row.day == day.adding(days: 7))
        #expect(EventDraft(row, today: day) == e, "opening it again shows the same")
        row.reword("Dinner") { _ in Issue.record("her details were read over"); return nil }
        let (_, undo) = c.fileCaptured([try #require(row.resolved())], capturedOn: day, checked: true)
        let made = try #require(try c.context.fetch(FetchDescriptor<Entry>()).first { $0.title == "Dinner" })
        #expect(made.kind == .event && made.day == day.adding(days: 7) && made.startMinute == 18 * 60 && made.durationMinutes == 120)
        #expect(made.repeatRule == .monthly && made.body == "book a table")
        try undo.revert()
    }

    @Test("Each way in starts the form right: Calendar's +, holding an empty slot, a review row, an event")
    func eachOpeningPath() throws {
        let c = commands(), s = source()
        // Calendar's + on another day: 9 AM, an hour long.
        let plus = EventDraft.new(on: day.adding(days: 2), today: day, now: 14 * 60 + 10)
        #expect(plus.startDay == day.adding(days: 2) && plus.startMinute == 9 * 60 && plus.minutes == 60)
        // Calendar's + today: the next whole hour.
        #expect(EventDraft.new(on: day, today: day, now: 14 * 60 + 10).startMinute == 15 * 60)
        // Holding the 2:30 slot: prefilled at 2:30, on that day.
        let held = EventDraft.new(on: day.adding(days: 1), at: 14 * 60 + 30, today: day, now: 600)
        #expect(held.startDay == day.adding(days: 1) && held.startMinute == 14 * 60 + 30 && held.endMinute == 15 * 60 + 30)
        // Edit details on a review row: the parsed time (covered in full by theReviewRowTakesTheDetailsAndFilesThem).
        var row = ReviewLine(LineToFile(parsed: Queries(c.context).readCaptured("call with ana tuesday at 4pm", on: day)), capturedOn: day)
        row.choose(.event)
        #expect(EventDraft(row, today: day).startMinute == 16 * 60)
        // Tapping an event in a device calendar: the form shows what's there.
        _ = try c.addEvent(EventDraft(title: "Yoga", startDay: day, startMinute: 7 * 60, minutes: 45, calendarID: "home", location: "Studio"), to: s)
        let e = try #require(s.events(from: day, through: day).first)
        let shown = try #require(s.details(of: e)).draft
        #expect(shown.title == "Yoga" && shown.startMinute == 7 * 60 && shown.minutes == 45 && shown.location == "Studio" && shown.calendarID == "home")
        // Tapping an event kept in Mira.
        let (entry, _) = try c.add(EntryDraft(kind: .event, title: "Lunch", day: day, startMinute: 12 * 60, durationMinutes: 90))
        let mira = EventDraft(EntryDraft(entry, on: day), today: day)
        #expect(mira.title == "Lunch" && mira.startMinute == 12 * 60 && mira.minutes == 90)
    }

    @Test("A repeating event kept in Mira: this day only, or every time, each with Undo")
    func miraRepeatChoices() throws {
        let c = commands()
        let (entry, _) = try c.add(EntryDraft(kind: .event, title: "Swim", day: day, startMinute: 7 * 60, durationMinutes: 60,
                                              repeatRule: .weekly([.friday])))
        #expect(entry.isRepeating)
        let next = day.adding(days: 7)
        // This day only: that Friday moves to 8, the series stays at 7.
        var form = EventDraft(EntryDraft(entry, on: next), today: day)
        form.setStart(minute: 8 * 60)
        var d = EntryDraft(entry, on: next)
        d.take(form)
        let one = try c.save(entry, draft: d, scope: .thisDayOnly, day: next)
        #expect(entry.startMinute == 7 * 60)
        #expect(c.occurrence(of: entry, on: next).startMinuteOverride == 8 * 60)
        try one.revert()
        #expect(c.occurrence(of: entry, on: next).startMinuteOverride == nil)
        // Every time: the series moves to 8.
        let all = try c.save(entry, draft: d, scope: .everyTime, day: next)
        #expect(entry.startMinute == 8 * 60)
        try all.revert()
        #expect(entry.startMinute == 7 * 60)
        // Deleting this day only, then the whole series, each undone.
        let skip = c.deleteOccurrence(entry, on: next)
        #expect(c.occurrence(of: entry, on: next).isSkipped)
        try skip.revert()
        #expect(!c.occurrence(of: entry, on: next).isSkipped)
        let gone = c.delete(entry)
        #expect(entry.deletedAt != nil)
        try gone.revert()
        #expect(entry.deletedAt == nil)
    }

    @Test("A repeating device-calendar event: this event undoes; a series change or delete says it can't, before it's done")
    func calendarRepeatChoices() throws {
        let c = commands(), s = source()
        _ = try c.addEvent(EventDraft(title: "Standup", startDay: day, startMinute: 9 * 60, calendarID: "work", repeatRule: .weekdays), to: s)
        let e = try #require(s.events(from: day, through: day).first)
        let old = try #require(s.details(of: e)).draft
        var moved = old
        moved.setStart(minute: 10 * 60)
        let one = try c.updateEvent(e, from: old, to: moved, scope: .thisEvent, in: s)
        #expect(s.events(from: day, through: day).first?.startMinute == 10 * 60)
        try #require(one.undo).revert()
        #expect(s.events(from: day, through: day).first?.startMinute == 9 * 60)
        // EventKit can't bring back a changed or deleted series: no Undo, and the form's confirm
        // says "This can't be undone." before it's done.
        #expect(try c.updateEvent(e, from: old, to: moved, scope: .allFuture, in: s).undo == nil)
        let deleted = try c.deleteEvent(e, scope: .thisEvent, in: s)
        #expect(deleted.undo == nil)
    }

    #if canImport(EventKit)
    @Test func repeatsGoToEventKitAndBack() throws {
        let cal = Calendar.current
        let rules: [RepeatRule] = [
            .daily, .weekdays, .monthly, .weekly([.friday]), .weekly([.monday, .sunday]),
            RepeatRule(freq: .custom, every: 3, unit: .day), RepeatRule(freq: .custom, every: 2, unit: .week, days: [.tuesday, .friday]),
            RepeatRule(freq: .custom, every: 12, unit: .month), RepeatRule(freq: .daily, until: day.adding(days: 9)),
        ]
        for r in rules {
            let ek = try #require(EventKitRepeat.rule(r, start: day, calendar: cal))
            #expect(EventKitRepeat.mira(ek, start: day, calendar: cal) == r)
        }
        #expect(EventKitRepeat.rule(.once, start: day, calendar: cal) == nil)
        #expect(EventKitRepeat.rule(.weekly([.sunday]), start: day, calendar: cal)?.daysOfTheWeek?.first?.dayOfTheWeek == .sunday)
        let yearly = EKRecurrenceRule(recurrenceWith: .yearly, interval: 1, end: nil)
        #expect(EventKitRepeat.mira(yearly, start: day, calendar: cal)?.every == 12)
        // What Mira can't say is left alone.
        let second = EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, daysOfTheWeek: [EKRecurrenceDayOfWeek(.tuesday, weekNumber: 2)],
                                      daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: nil)
        #expect(EventKitRepeat.mira(second, start: day, calendar: cal) == nil)
        #expect(EventKitRepeat.mira(EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: EKRecurrenceEnd(occurrenceCount: 10)), start: day, calendar: cal) == nil)
    }
    #endif
}
#endif
