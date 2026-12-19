#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraServices

/// astrid, Dec 19: she picks which calendars come into Mira, and all start off; a calendar
/// switched off leaves every reader at once (it used to stay on Today). Serialized: the V6
/// upgrade's one-time "keep unseen calendars on" flag is shared.
@MainActor
@Suite(.serialized)
struct HiddenCalendarTests {
    static let today = LocalDay(iso: "2026-12-17")!

    init() {
        MiraDefaults.shared = UserDefaults(suiteName: "mira.tests.calendars")!
        CalendarUpgrade.done()
    }

    static let events = [
        CalendarEvent(id: "w", title: "standup", day: today, startMinute: 600, durationMinutes: 15,
                      calendarID: "work", calendarTitle: "Work", colorHex: "#333333"),
        CalendarEvent(id: "h", title: "yoga", day: today, startMinute: 1080, durationMinutes: 60,
                      calendarID: "home", calendarTitle: "Home", colorHex: "#666666"),
    ]
    static let calendars = [
        DeviceCalendar(id: "work", title: "Work", colorHex: "#333333", allowsWrites: true, account: "Gmail"),
        DeviceCalendar(id: "home", title: "Home", colorHex: "#666666", allowsWrites: true, account: "iCloud"),
    ]

    /// The app's wiring: shown ids from the store, every calendar seen filed through the command.
    private func wired(granted: Bool = true, calendars: [DeviceCalendar] = Self.calendars)
        throws -> (ModelContainer, Commands, Queries, Connections, FixedCalendarSource) {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let commands = Commands(context: container.mainContext, today: { Self.today })
        let queries = Queries(container.mainContext)
        let source = FixedCalendarSource(events: Self.events, calendars: calendars, granted: granted)
        let connections = Connections(calendar: source, health: FixedHealthSource([:]))
        connections.useCalendarChoices(shown: { queries.shownCalendarIDs() },
                                       seen: { commands.adoptCalendars($0.map(\.seen)) })
        return (container, commands, queries, connections, source)
    }

    private func titles(_ c: Connections) -> [String] {
        c.calendar.events(from: Self.today, through: Self.today).map(\.title).sorted()
    }

    @Test func aCalendarSwitchedOffLeavesEveryReaderAtOnce() throws {
        let (_container, commands, _, connections, _) = try wired(); _ = _container
        _ = commands.setShown(true, calendarID: "work", title: "Work")
        _ = commands.setShown(true, calendarID: "home", title: "Home")
        #expect(titles(connections) == ["standup", "yoga"])

        let undo = commands.setHidden(true, calendarID: "work", title: "Work")
        // No relaunch: the very next read leaves Work out, for Today and for counts alike.
        #expect(titles(connections) == ["yoga"])
        #expect(connections.calendar.count(phrase: "standup", period: .week, today: Self.today) == 0)
        // Settings still lists it, so it can be switched back on.
        #expect(connections.calendar.calendars().count == 2)

        try undo.revert()
        #expect(titles(connections) == ["standup", "yoga"])
    }

    /// A first welcome brings no calendar until she switches it on; one she already chose keeps
    /// her choice; a replayed welcome leaves her choices alone.
    @Test func aFirstWelcomeStartsEveryNewCalendarOff() async throws {
        let (_container, commands, queries, connections, _) = try wired(granted: false); _ = _container
        #expect(connections.calendar.calendars().isEmpty)
        #expect(titles(connections).isEmpty)

        _ = commands.setShown(true, calendarID: "home", title: "Home")   // chosen before
        await connections.connectCalendar()
        _ = commands.startCalendarsOff(connections.calendar.calendars().map { ($0.id, $0.title) })
        #expect(queries.shownCalendarIDs() == ["home"])
        #expect(titles(connections) == ["yoga"])

        _ = commands.setShown(true, calendarID: "work", title: "Work")
        #expect(titles(connections) == ["standup", "yoga"])
        _ = commands.startCalendarsOff(connections.calendar.calendars().map { ($0.id, $0.title) })
        #expect(queries.shownCalendarIDs() == ["home", "work"])
    }

    /// UI expert 1 / architect 3: "Connect calendars" in Settings or on the Calendar (and access
    /// given in iOS Settings, then a refresh) brings every calendar in off, as the welcome does.
    @Test func connectingFromSettingsStartsEveryCalendarOff() async throws {
        let (_container, _, queries, connections, _) = try wired(granted: false); _ = _container
        await connections.connectCalendar()
        #expect(connections.calendar.calendars().count == 2)
        #expect(queries.shownCalendarIDs().isEmpty)
        #expect(titles(connections).isEmpty)
        #expect(queries.shownCalendarCount(among: connections.calendar.calendars().map(\.id)) == 0)
    }

    /// A calendar Mira hasn't seen (one added in iOS later) is off, even before a link exists.
    @Test func aCalendarAddedLaterStartsOff() throws {
        let (_container, commands, queries, connections, source) = try wired(); _ = _container
        _ = commands.setShown(true, calendarID: "work", title: "Work")
        _ = commands.setShown(true, calendarID: "home", title: "Home")
        source.list.append(DeviceCalendar(id: "club", title: "Book club", colorHex: "#999999", allowsWrites: false, account: "iCloud"))
        source.stored.append(CalendarEvent(id: "c", title: "chapter 3", day: Self.today, startMinute: 1200, durationMinutes: 60,
                                           calendarID: "club", calendarTitle: "Book club", colorHex: "#999999"))
        #expect(!titles(connections).contains("chapter 3"), "unseen is off before Mira files it")
        connections.refresh()
        #expect(queries.hiddenCalendarIDs() == ["club"])
        #expect(!titles(connections).contains("chapter 3"))
    }

    /// UI expert 2: after Delete everything, access is still granted but nothing comes back on.
    @Test func deleteEverythingLeavesEveryCalendarOff() throws {
        let (_container, commands, queries, connections, _) = try wired(); _ = _container
        _ = commands.setShown(true, calendarID: "work", title: "Work")
        #expect(titles(connections) == ["standup"])
        commands.deleteEverything()
        #expect(titles(connections).isEmpty)
        connections.refresh()
        #expect(queries.shownCalendarIDs().isEmpty && queries.hiddenCalendarIDs() == ["work", "home"])
    }

    /// Identifiers differ per device; links sync. A calendar with the same title and account that
    /// she switched on on another device comes in on.
    @Test func aChoiceOnAnotherDeviceIsKeptByTitleAndAccount() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let commands = Commands(context: container.mainContext, today: { Self.today })
        let queries = Queries(container.mainContext)
        _ = commands.setShown(true, calendarID: "phone-work", title: "Work", account: "Gmail")
        _ = commands.setShown(false, calendarID: "phone-home", title: "Home", account: "iCloud")
        commands.adoptCalendars(Self.calendars.map(\.seen))
        #expect(queries.shownCalendarIDs() == ["phone-work", "work"])
        // Same title, other account: not the same calendar.
        commands.adoptCalendars([Commands.SeenCalendar(id: "x", title: "Work", account: "Exchange")])
        #expect(!queries.shownCalendarIDs().contains("x"))
    }

    /// The V6 upgrade keeps exactly what showed: a hidden link stays off, a shown link stays on,
    /// and the calendars this device showed without a link stay on, once. After that, new is off.
    @Test func aVersionFiveStoreKeepsItsVisibleCalendars() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "mira-v5-cal-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let schema = Schema(versionedSchema: MiraSchemaV5.self)
            let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                       configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            let ctx = ModelContext(c)
            let off = MiraSchemaV5.CalendarLink(); off.ekIdentifier = "work"; off.title = "Work"; off.isHidden = true
            let on = MiraSchemaV5.CalendarLink(); on.ekIdentifier = "gym"; on.title = "Gym"; on.isHidden = false
            ctx.insert(off); ctx.insert(on)
            try ctx.save()
        }
        let schema = Schema(versionedSchema: MiraSchemaCurrent.self)
        let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                   configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let ctx = ModelContext(c)
        let commands = Commands(context: ctx, today: { Self.today })
        let queries = Queries(ctx)
        #expect(queries.shownCalendarIDs() == ["gym"])
        #expect(CalendarUpgrade.pending)
        // "home" had no link, so it showed before the upgrade: it stays on.
        commands.adoptCalendars([.init(id: "work", title: "Work"), .init(id: "gym", title: "Gym"), .init(id: "home", title: "Home")])
        #expect(queries.shownCalendarIDs() == ["gym", "home"])
        #expect(!CalendarUpgrade.pending)
        commands.adoptCalendars([.init(id: "new", title: "New")])
        #expect(!queries.shownCalendarIDs().contains("new"))
    }
}
#endif
