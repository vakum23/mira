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
    /// One event with everything the form shows; nil when it's gone.
    func details(of event: CalendarEvent) -> EventDetails?
    /// Changes to the calendars. Each returns how to put it back, or nil where that can't be done.
    /// Call them through Commands (CalendarWrites.swift).
    func createEvent(_ draft: EventDraft) throws -> CalendarRevert?
    func updateEvent(_ event: CalendarEvent, from old: EventDraft, to draft: EventDraft, scope: EventScope) throws -> CalendarRevert?
    func deleteEvent(_ event: CalendarEvent, scope: EventScope) throws -> CalendarRevert?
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
    public func details(of event: CalendarEvent) -> EventDetails? { inner.details(of: event) }

    /// A change, or its Undo, drops what was read before, so the next screen reads it fresh.
    private func written(_ revert: CalendarRevert?) -> CalendarRevert? {
        invalidate()
        guard let revert else { return nil }
        return { try revert(); self.invalidate() }
    }
    public func createEvent(_ draft: EventDraft) throws -> CalendarRevert? { written(try inner.createEvent(draft)) }
    public func updateEvent(_ event: CalendarEvent, from old: EventDraft, to draft: EventDraft, scope: EventScope) throws -> CalendarRevert? {
        written(try inner.updateEvent(event, from: old, to: draft, scope: scope))
    }
    public func deleteEvent(_ event: CalendarEvent, scope: EventScope) throws -> CalendarRevert? {
        written(try inner.deleteEvent(event, scope: scope))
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
    /// What an event was saved with, by `itemID`: the row alone doesn't hold a place or notes.
    private var saved: [String: EventDraft] = [:]

    public func details(of event: CalendarEvent) -> EventDetails? {
        guard let e = stored.first(where: { $0.id == event.id }) else { return nil }
        var d = e.startMinute.map { EventDraft(title: e.title, startDay: e.day, startMinute: $0, minutes: e.durationMinutes ?? 60, calendarID: e.calendarID) }
            ?? EventDraft(title: e.title, allDay: e.day, through: e.day.adding(days: e.extraDays), calendarID: e.calendarID)
        if let s = saved[e.itemID] { (d.location, d.notes, d.repeatRule, d.alert) = (s.location, s.notes, s.repeatRule, s.alert) }
        let writes = list.first { $0.id == e.calendarID }?.allowsWrites == true
        return EventDetails(draft: d, readOnly: writes ? nil : EventDetails.calendarReadOnly, repeats: e.repeats,
                            ownRepeat: e.repeats && d.repeatRule == nil, canBringBack: !e.repeats)
    }

    private func row(_ d: EventDraft, id: String, itemID: String) throws -> CalendarEvent {
        guard let cal = list.first(where: { $0.id == d.calendarID }), cal.allowsWrites else { throw CalendarWriteError.readOnly }
        return CalendarEvent(id: id, title: d.title, day: d.startDay, startMinute: d.isAllDay ? nil : d.startMinute,
                             durationMinutes: d.isAllDay ? nil : d.minutes, calendarID: cal.id, calendarTitle: cal.title, colorHex: cal.colorHex,
                             extraDays: TimelineRules.extraDays(firstDay: d.startDay, lastDay: d.endDay, isAllDay: d.isAllDay, minutes: d.minutes),
                             itemID: itemID, repeats: d.repeatRule != nil)
    }

    /// Runs a change and hands back the rows as they were.
    private func changing(_ change: () throws -> Void) rethrows -> CalendarRevert {
        let (rows, drafts) = (stored, saved)
        try change()
        return { self.stored = rows; self.saved = drafts }
    }

    public func createEvent(_ draft: EventDraft) throws -> CalendarRevert? {
        let id = UUID().uuidString
        return try changing {
            stored.append(try row(draft, id: id, itemID: id))
            saved[id] = draft
        }
    }

    public func updateEvent(_ event: CalendarEvent, from old: EventDraft, to draft: EventDraft, scope: EventScope) throws -> CalendarRevert? {
        guard let i = stored.firstIndex(where: { $0.id == event.id }) else { throw CalendarWriteError.notFound }
        let whole = scope == .allFuture || draft.repeatRule != old.repeatRule
        let revert = try changing {
            var new = try row(draft, id: event.id, itemID: event.itemID)
            new.repeats = draft.repeatRule != nil || (event.repeats && draft.repeatRule == old.repeatRule)
            stored[i] = new
            saved[event.itemID] = draft
        }
        return event.repeats && whole ? nil : revert
    }

    public func deleteEvent(_ event: CalendarEvent, scope: EventScope) throws -> CalendarRevert? {
        guard stored.contains(where: { $0.id == event.id }) else { throw CalendarWriteError.notFound }
        let revert = changing {
            stored.removeAll { $0.id == event.id || (scope == .allFuture && $0.itemID == event.itemID && $0.day >= event.day) }
        }
        return event.repeats ? nil : revert
    }
}

#if canImport(EventKit)
/// Reads and writes the device's calendars through EventKit.
@MainActor
public final class EventKitCalendarSource: CalendarSource {
    let store = EKEventStore()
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
