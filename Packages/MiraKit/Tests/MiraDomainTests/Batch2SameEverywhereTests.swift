import Foundation
import Testing
import MiraCore
import MiraDomain

/// Build 13, batch 2: the same thing works the same everywhere.
struct Batch2SameEverywhereTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static func source(_ path: String) throws -> String { try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8) }

    /// 2.1: the task box is a rounded square everywhere, through the shared Check; widgets and Watch too.
    @Test func taskMarksAreSquare() throws {
        let c = try Self.source("Sources/MiraDesign/Components.swift")
        let start = try #require(c.range(of: "public struct Check: View"))
        let check = String(c[start.lowerBound...].prefix(2500))
        #expect(check.contains("RoundedRectangle(cornerRadius: Check.corner(size)"))
        #expect(!check.contains("Circle()"))
        let app = Self.root.deletingLastPathComponent().deletingLastPathComponent()
        let watch = try String(contentsOf: app.appendingPathComponent("App/MiraWatch/MiraWatchApp.swift"), encoding: .utf8)
        let w = try #require(watch.range(of: "struct WCheck: View"))
        #expect(!String(watch[w.lowerBound...].prefix(600)).contains("Circle()"))
        let widget = try String(contentsOf: app.appendingPathComponent("App/MiraWidgets/TodayWidget.swift"), encoding: .utf8)
        #expect(!widget.contains("CheckMark(done: row.done)"), "today's tasks use the square mark")
    }

    /// 2.4: the held + adds to the day on screen, and the Event/Task switch shows on Calendar.
    @Test func heldPlusUsesTheShownDay() throws {
        let s = try Self.source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(s.contains("case .task: addSheet = .anything(kind: .task, day: shownDay)"))
        #expect(s.contains("case .note: addSheet = .anything(kind: .note, day: shownDay)"))
        #expect(s.contains("case .event: add(.event(shownDay ?? session.today))"))
        #expect(s.contains("taskSwitch: place == .today || place == .calendar"))
    }

    /// 2.5: one answer for a new event's time: the next free half hour; another day from her day's start.
    @Test func oneDefaultEventTime() throws {
        let today = LocalDay(year: 2027, month: 3, day: 3)!
        #expect(EventDraft.defaultStart(on: today, today: today, now: 10 * 60 + 5, dayStart: 7 * 60, busy: []) == 10 * 60 + 30)
        #expect(EventDraft.defaultStart(on: today, today: today, now: 10 * 60 + 5, dayStart: 7 * 60, busy: [630..<720]) == 12 * 60)
        let later = today.adding(days: 2)
        #expect(EventDraft.defaultStart(on: later, today: today, now: 22 * 60, dayStart: 7 * 60, busy: []) == 7 * 60)
        #expect(EventDraft.defaultStart(on: later, today: today, now: 22 * 60, dayStart: 7 * 60, busy: [420..<480]) == 8 * 60)
        let add = try Self.source("Sources/MiraFeatures/Root/AddSheet.swift")
        #expect(!add.contains("12 * 60"), "no fixed noon for a typed event")
        #expect(add.contains("defaultEventStart("))
    }

    /// Release gate: nothing that looks like a box is there only to look at.
    @Test func dayClosedIsATickNotABox() throws {
        let s = try Self.source("Sources/MiraFeatures/Today/TodayCards.swift")
        #expect(!s.contains("Check(isDone: true, size: 22) {}.allowsHitTesting(false)"))
    }
}

/// 2.6: an event kept in Mira can be all day; Place shows only for calendar events (no field to keep it in yet).
@MainActor
struct MiraEventAllDayTests {
    @Test func allDayRoundTrips() {
        let today = LocalDay(year: 2027, month: 3, day: 3)!
        var e = EntryDraft(kind: .event)
        e.day = today
        e.startMinute = nil
        let ev = EventDraft(e, today: today)
        #expect(ev.isAllDay)
        var back = EntryDraft(kind: .event)
        back.take(ev)
        #expect(back.startMinute == nil && back.durationMinutes == nil && back.day == today)
        var timed = ev
        timed.setAllDay(false)
        back.take(timed)
        #expect(back.startMinute != nil)
    }

    @Test func placeOnlyForCalendarEvents() throws {
        let s = try Batch2SameEverywhereTests.source("Sources/MiraFeatures/Calendar/EventForm.swift")
        #expect(s.contains("if inCalendar { calendarField; placeField }"))
        #expect(!s.contains("if inCalendar {\n                SwitchRow(title: \"All day\""))
    }
}
