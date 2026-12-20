import Foundation
import MiraCore
import MiraDomain
#if canImport(EventKit)
import EventKit
import CoreGraphics
#endif

/// A device calendar event, as Mira shows it. Events stay in EventKit; Mira never copies them.
public struct CalendarEvent: Identifiable, Sendable, Equatable {
    public var id: String
    public var title: String
    public var day: LocalDay
    /// nil for all-day events.
    public var startMinute: Int?
    public var durationMinutes: Int?
    public var calendarID: String
    public var calendarTitle: String
    /// The calendar's colour as #RRGGBB.
    public var colorHex: String
    /// Days after `day` an event runs on: 0 for one day, a timed event past midnight included
    /// (TimelineRules.extraDays).
    public var extraDays: Int
    /// The event in the calendar (shared by every time a repeating event happens). `id` is this
    /// occurrence, so a weekly event is a new row each week (architect 6).
    public var itemID: String
    /// A repeating event: the month grid leaves these out, as it does Mira's own.
    public var repeats: Bool

    public init(id: String, title: String, day: LocalDay, startMinute: Int?, durationMinutes: Int?,
                calendarID: String, calendarTitle: String, colorHex: String, extraDays: Int = 0,
                itemID: String? = nil, repeats: Bool = false) {
        self.itemID = itemID ?? id
        self.repeats = repeats
        self.id = id
        self.title = title
        self.day = day
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.calendarID = calendarID
        self.calendarTitle = calendarTitle
        self.colorHex = colorHex
        self.extraDays = extraDays
    }

    public var isAllDay: Bool { startMinute == nil }

    public func covers(_ d: LocalDay) -> Bool {
        d >= day && day.days(until: d) <= extraDays
    }
}

extension DeviceCalendar {
    /// What Mira files her choice under.
    public var seen: Commands.SeenCalendar { Commands.SeenCalendar(id: id, title: title, account: account.isEmpty ? nil : account) }
}

public struct DeviceCalendar: Identifiable, Sendable, Equatable {
    public var id: String
    public var title: String
    public var colorHex: String
    public var allowsWrites: Bool
    /// The account it belongs to ("iCloud", "Gmail"), for grouping the list of calendars.
    public var account: String

    public init(id: String, title: String, colorHex: String, allowsWrites: Bool, account: String = "") {
        self.id = id
        self.title = title
        self.colorHex = colorHex
        self.allowsWrites = allowsWrites
        self.account = account
    }
}

/// Where calendar events come from. The app uses EventKit; previews and tests use a fixed list.
@MainActor
public protocol CalendarSource: AnyObject {
    var hasAccess: Bool { get }
    /// She said no (or gave "add events only"). A requirement, so a wrapped source still answers.
    var wasRefused: Bool { get }
    func requestAccess() async -> Bool
    func calendars() -> [DeviceCalendar]
    func events(from start: LocalDay, through end: LocalDay) -> [CalendarEvent]
    /// The same events, read off the main thread where the source can (EventKit can).
    func eventsInBackground(from start: LocalDay, through end: LocalDay) async -> [CalendarEvent]
    /// Creates an event and returns its identifier, for the entry's calendarItemID.
    func createEvent(title: String, day: LocalDay, startMinute: Int, durationMinutes: Int, calendarID: String) throws -> String
}

public extension CalendarSource {
    func eventsInBackground(from start: LocalDay, through end: LocalDay) async -> [CalendarEvent] {
        events(from: start, through: end)
    }

    /// She said no (or gave "add events only"): asking again does nothing, so the screen says
    /// where to turn it on instead of showing a button that doesn't work.
    var wasRefused: Bool { false }
}

/// The one filter for "calendars switched on" (astrid, Dec 19: a calendar turned off in Settings
/// left its event on Today; and she picks which calendars come in, all start off). Every screen reads events through this, so Today, Plan my day, the
/// Calendar views, trackers' counts and anything added later all leave a hidden calendar out.
/// `calendars()` still lists every calendar, so Settings can switch one back on.
@MainActor
public final class VisibleCalendarSource: CalendarSource {
    public let inner: CalendarSource
    /// The ids of calendars she switched on, read fresh each time (from the store's CalendarLinks).
    /// Anything else, a calendar Mira hasn't seen included, stays out. Nil shows every calendar
    /// (a source nobody wired to the store, such as a preview).
    public var shown: (() -> Set<String>)?

    public init(_ inner: CalendarSource) { self.inner = inner }

    /// What the device calendars hold for each range asked, kept until something changes
    /// (architect 4): a render, a tick or a minute passing reads this, not EventKit. Cleared by
    /// `invalidate()`, which Connections calls whenever it bumps its revision.
    private var cache: [String: [CalendarEvent]] = [:]

    public func invalidate() { cache.removeAll() }

    private func key(_ start: LocalDay, _ end: LocalDay) -> String { "\(start.iso)|\(end.iso)" }

    private func keep(_ events: [CalendarEvent], for key: String) {
        if cache.count > 48 { cache.removeAll() }
        cache[key] = events
    }

    private func visible(_ all: [CalendarEvent]) -> [CalendarEvent] {
        guard let on = shown?() else { return all }
        return all.filter { on.contains($0.calendarID) }
    }

    public var hasAccess: Bool { inner.hasAccess }
    public var wasRefused: Bool { inner.wasRefused }
    public func requestAccess() async -> Bool { await inner.requestAccess() }
    public func calendars() -> [DeviceCalendar] { inner.calendars() }
    public func events(from start: LocalDay, through end: LocalDay) -> [CalendarEvent] {
        let k = key(start, end)
        if let hit = cache[k] { return visible(hit) }
        let all = inner.events(from: start, through: end)
        keep(all, for: k)
        return visible(all)
    }

    public func eventsInBackground(from start: LocalDay, through end: LocalDay) async -> [CalendarEvent] {
        await load(from: start, through: end)
        return events(from: start, through: end)
    }

    /// Reads a range off the main thread into the cache, for long ranges (a year, Ahead).
    public func load(from start: LocalDay, through end: LocalDay) async {
        let k = key(start, end)
        guard cache[k] == nil else { return }
        let all = await inner.eventsInBackground(from: start, through: end)
        keep(all, for: k)
    }

    /// The range's events if they have been read, else nil (the screen loads them first).
    public func loaded(from start: LocalDay, through end: LocalDay) -> [CalendarEvent]? {
        cache[key(start, end)].map(visible)
    }
    public func createEvent(title: String, day: LocalDay, startMinute: Int, durationMinutes: Int, calendarID: String) throws -> String {
        try inner.createEvent(title: title, day: day, startMinute: startMinute, durationMinutes: durationMinutes, calendarID: calendarID)
    }
}

/// A calendar source with fixed events, for previews and for people who say no to Calendar.
@MainActor
public final class FixedCalendarSource: CalendarSource {
    public var stored: [CalendarEvent]
    public var list: [DeviceCalendar]
    /// False until asked, to walk through a first welcome; true by default.
    public var granted: Bool
    public init(events: [CalendarEvent] = [], calendars: [DeviceCalendar] = [], granted: Bool = true) {
        self.stored = events
        self.list = calendars
        self.granted = granted
    }
    public var hasAccess: Bool { granted && !list.isEmpty }
    public func requestAccess() async -> Bool {
        granted = true
        return hasAccess
    }
    public func calendars() -> [DeviceCalendar] { hasAccess ? list : [] }
    public func events(from start: LocalDay, through end: LocalDay) -> [CalendarEvent] {
        guard hasAccess else { return [] }
        return stored.filter { e in e.day <= end && e.day.adding(days: e.extraDays) >= start }
    }
    public func createEvent(title: String, day: LocalDay, startMinute: Int, durationMinutes: Int, calendarID: String) throws -> String {
        let id = UUID().uuidString
        let cal = list.first { $0.id == calendarID }
        stored.append(CalendarEvent(id: id, title: title, day: day, startMinute: startMinute, durationMinutes: durationMinutes,
                                    calendarID: calendarID, calendarTitle: cal?.title ?? "", colorHex: cal?.colorHex ?? "#8A8A8A"))
        return id
    }
}

#if canImport(EventKit)
/// Reads and writes the device's calendars through EventKit.
@MainActor
public final class EventKitCalendarSource: CalendarSource {
    private let store = EKEventStore()
    /// Follows a time zone change (architect 7): read fresh each time, never fixed at launch.
    private var calendar: Calendar { Calendar.autoupdatingCurrent }

    public init() {}

    public var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
    public var wasRefused: Bool {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .denied, .restricted, .writeOnly: true
        default: false
        }
    }

    public func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }

    public func calendars() -> [DeviceCalendar] {
        guard hasAccess else { return [] }
        return store.calendars(for: .event).map {
            DeviceCalendar(id: $0.calendarIdentifier, title: $0.title, colorHex: Self.hex($0.cgColor),
                           allowsWrites: $0.allowsContentModifications, account: $0.source?.title ?? "")
        }
    }

    public func events(from start: LocalDay, through end: LocalDay) -> [CalendarEvent] {
        guard hasAccess else { return [] }
        return Self.read(store, from: start, through: end)
    }

    /// EKEventStore reads are safe off the main thread; a year of events is read there (architect 4).
    public func eventsInBackground(from start: LocalDay, through end: LocalDay) async -> [CalendarEvent] {
        guard hasAccess else { return [] }
        let box = StoreBox(store: store)
        return await Task.detached(priority: .userInitiated) { Self.read(box.store, from: start, through: end) }.value
    }

    private struct StoreBox: @unchecked Sendable { let store: EKEventStore }

    nonisolated private static func read(_ store: EKEventStore, from start: LocalDay, through end: LocalDay) -> [CalendarEvent] {
        let calendar = Calendar.autoupdatingCurrent
        let from = start.date(calendar: calendar, minute: 0)
        let to = end.adding(days: 1).date(calendar: calendar, minute: 0)
        let predicate = store.predicateForEvents(withStart: from, end: to, calendars: nil)
        return store.events(matching: predicate).map { e in
            let day = LocalDay(e.startDate, calendar: calendar)
            let endDay = LocalDay(e.endDate.addingTimeInterval(-1), calendar: calendar)
            let comps = calendar.dateComponents([.hour, .minute], from: e.startDate)
            let start = e.isAllDay ? nil : (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let minutes = Int(e.endDate.timeIntervalSince(e.startDate) / 60)
            let duration = e.isAllDay ? nil : minutes
            // One id per occurrence, the same on every fetch: the event, then when it starts.
            let item = e.eventIdentifier ?? e.calendarItemIdentifier
            return CalendarEvent(id: "\(item)@\(Int(e.startDate.timeIntervalSince1970))", title: e.title ?? "",
                                 day: day, startMinute: start, durationMinutes: duration,
                                 calendarID: e.calendar.calendarIdentifier, calendarTitle: e.calendar.title,
                                 colorHex: hex(e.calendar.cgColor),
                                 extraDays: TimelineRules.extraDays(firstDay: day, lastDay: endDay, isAllDay: e.isAllDay, minutes: minutes),
                                 itemID: item, repeats: e.hasRecurrenceRules)
        }
    }

    public func createEvent(title: String, day: LocalDay, startMinute: Int, durationMinutes: Int, calendarID: String) throws -> String {
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = day.date(calendar: calendar, minute: startMinute)
        event.endDate = event.startDate.addingTimeInterval(TimeInterval(durationMinutes * 60))
        event.calendar = store.calendar(withIdentifier: calendarID) ?? store.defaultCalendarForNewEvents
        try store.save(event, span: .thisEvent)
        return event.eventIdentifier
    }

    nonisolated static func hex(_ color: CGColor?) -> String {
        guard let c = color?.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil),
              let comps = c.components, comps.count >= 3 else { return "#8A8A8A" }
        return String(format: "#%02X%02X%02X", Int(comps[0] * 255), Int(comps[1] * 255), Int(comps[2] * 255))
    }
}
#endif

extension CalendarSource {
    /// How many events this week, month or year have the phrase in their title ("date night").
    public func count(phrase: String, period: CountPeriod, today: LocalDay, weekStart: Weekday = .monday) -> Int {
        let range = period.range(around: today, weekStart: weekStart)
        let events = events(from: range.lowerBound, through: range.upperBound).map { CalendarCount.Event(title: $0.title, day: $0.day) }
        return CalendarCount.count(events, phrase: phrase, period: period, today: today, weekStart: weekStart)
    }
}
