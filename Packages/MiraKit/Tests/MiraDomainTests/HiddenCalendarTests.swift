#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraServices

/// astrid, Dec 19: she switched a calendar off in Settings › Connections; its event left the
/// Calendar view but stayed on Today. Every reader goes through one filter now.
@MainActor
struct HiddenCalendarTests {
    static let today = LocalDay(iso: "2026-12-17")!

    @Test func aCalendarSwitchedOffLeavesEveryReaderAtOnce() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let commands = Commands(context: container.mainContext, today: { Self.today })
        let queries = Queries(container.mainContext)
        let source = FixedCalendarSource(
            events: [CalendarEvent(id: "w", title: "standup", day: Self.today, startMinute: 600, durationMinutes: 15,
                                   calendarID: "work", calendarTitle: "Work", colorHex: "#333333"),
                     CalendarEvent(id: "h", title: "yoga", day: Self.today, startMinute: 1080, durationMinutes: 60,
                                   calendarID: "home", calendarTitle: "Home", colorHex: "#666666")],
            calendars: [DeviceCalendar(id: "work", title: "Work", colorHex: "#333333", allowsWrites: true),
                        DeviceCalendar(id: "home", title: "Home", colorHex: "#666666", allowsWrites: true)])
        let connections = Connections(calendar: source, health: FixedHealthSource([:]))
        connections.hideCalendars { queries.hiddenCalendarIDs() }
        #expect(connections.calendar.events(from: Self.today, through: Self.today).count == 2)

        let undo = commands.setHidden(true, calendarID: "work", title: "Work")
        // No relaunch: the very next read leaves Work out, for Today and for counts alike.
        #expect(connections.calendar.events(from: Self.today, through: Self.today).map(\.title) == ["yoga"])
        #expect(connections.calendar.count(phrase: "standup", period: .week, today: Self.today) == 0)
        // Settings still lists it, so it can be switched back on.
        #expect(connections.calendar.calendars().count == 2)

        try undo.revert()
        #expect(connections.calendar.events(from: Self.today, through: Self.today).count == 2)
    }

    /// astrid, Dec 19: a first welcome brings no calendar until she switches it on; one she
    /// already chose keeps her choice; the choice is the one Settings reads.
    @Test func aFirstWelcomeStartsEveryNewCalendarOff() async throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let commands = Commands(context: container.mainContext, today: { Self.today })
        let queries = Queries(container.mainContext)
        let source = FixedCalendarSource(
            events: [CalendarEvent(id: "w", title: "standup", day: Self.today, startMinute: 600, durationMinutes: 15,
                                   calendarID: "work", calendarTitle: "Work", colorHex: "#333333")],
            calendars: [DeviceCalendar(id: "work", title: "Work", colorHex: "#333333", allowsWrites: true, account: "Gmail"),
                        DeviceCalendar(id: "home", title: "Home", colorHex: "#666666", allowsWrites: true, account: "iCloud")],
            granted: false)
        let connections = Connections(calendar: source, health: FixedHealthSource([:]))
        connections.hideCalendars { queries.hiddenCalendarIDs() }
        // Not asked yet: nothing to read or list.
        #expect(connections.calendar.calendars().isEmpty)
        #expect(connections.calendar.events(from: Self.today, through: Self.today).isEmpty)

        _ = commands.setHidden(false, calendarID: "home", title: "Home")   // chosen before
        #expect(await connections.calendar.requestAccess())
        let undo = commands.startCalendarsOff(connections.calendar.calendars().map { ($0.id, $0.title) })
        #expect(queries.hiddenCalendarIDs() == ["work"])
        #expect(connections.calendar.events(from: Self.today, through: Self.today).isEmpty)

        _ = commands.setHidden(false, calendarID: "work", title: "Work")
        #expect(queries.hiddenCalendarIDs().isEmpty)
        #expect(connections.calendar.events(from: Self.today, through: Self.today).map(\.title) == ["standup"])
        // Starting off again (a replayed welcome) leaves her choices alone.
        _ = commands.startCalendarsOff(connections.calendar.calendars().map { ($0.id, $0.title) })
        #expect(queries.hiddenCalendarIDs().isEmpty)
        try undo.revert()
    }
}
#endif
