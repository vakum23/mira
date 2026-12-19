import Foundation
import MiraCore
import MiraModel
import MiraDomain

/// One event on the day's Schedule: a Mira event with a time, or a calendar event that no Mira
/// entry is linked to. Long blocks ("work from home, 9 to 5", 4 hours or more) are the work band,
/// not events, and all-day ones sit in the all-day row.
public struct ScheduleEvent: Equatable, Sendable {
    public let id: String
    public let title: String
    public let start: Int
    public let duration: Int
    public var end: Int { start + duration }
}

extension Queries {
    /// The Schedule's events for `day`: what Start the day, the Schedule header, Close out and
    /// Plan my day all count. `calendar` is what Connections reads, after the calendar switches.
    public func scheduleEvents(on day: LocalDay, calendar: [CalendarEvent]) -> [ScheduleEvent] {
        let items = items(on: day)
        var out: [ScheduleEvent] = items.compactMap { i in
            guard i.kind == .event, let start = i.startMinute, (i.durationMinutes ?? 0) < 240 else { return nil }
            return ScheduleEvent(id: i.id, title: i.title, start: start, duration: i.durationMinutes ?? 30)
        }
        let linked = Set(items.compactMap { $0.entry.calendarItemID })
        for e in calendar where e.day == day && !e.isAllDay && !linked.contains(e.id) {
            guard let start = e.startMinute, (e.durationMinutes ?? 0) < 240 else { continue }
            out.append(ScheduleEvent(id: "cal-\(e.id)", title: e.title, start: start, duration: e.durationMinutes ?? 60))
        }
        return out.sorted { $0.start < $1.start }
    }

    /// The one count for Today's headers (prototype `counts.today()`): the Schedule's events,
    /// and the day's to-do list.
    public func dayCounts(on day: LocalDay, calendar: [CalendarEvent]) -> (events: Int, tasks: Int) {
        (scheduleEvents(on: day, calendar: calendar).count, taskCount(on: day).total)
    }

    /// What Close out moved on to the next day, for the Day closed card ("3 moved to Fri: …").
    public func movedOn(from day: LocalDay) -> [DayItem] {
        items(on: day.adding(days: 1)).filter { $0.kind == .task && carriedFrom($0.entry) == day }
    }

    /// Close out's "Tomorrow starts with …": the first thing with a time on the next day.
    public func tomorrowLine(after day: LocalDay, calendar: [CalendarEvent]) -> String {
        let next = day.adding(days: 1)
        let timed = items(on: next).compactMap { i in i.startMinute.map { (i.title, $0) } }
            + calendar.filter { $0.day == next && !$0.isAllDay }.compactMap { e in e.startMinute.map { (e.title, $0) } }
        guard let first = timed.min(by: { $0.1 < $1.1 }) else { return "Nothing planned for tomorrow yet" }
        return "Tomorrow starts with \(first.0) at \(Labels.time(minute: first.1))"
    }

    /// Close out comes up once it's past `closeFrom` and no event is still running or to come
    /// (sweep item 9: never in the middle of an event).
    public func closeOutDue(on day: LocalDay, minute: Int, closeFrom: Int, calendar: [CalendarEvent]) -> Bool {
        let lastEnd = scheduleEvents(on: day, calendar: calendar).map(\.end).max() ?? 0
        return minute >= closeFrom && minute >= lastEnd
    }
}
