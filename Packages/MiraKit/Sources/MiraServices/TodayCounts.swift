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
    /// Read from the day's timeline, so Calendar counts the same.
    public func scheduleEvents(on day: LocalDay, calendar: [CalendarEvent]) -> [ScheduleEvent] {
        timeline(on: day, events: calendar).events.map {
            ScheduleEvent(id: $0.id, title: $0.title, start: $0.start ?? 0, duration: $0.duration)
        }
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
        guard let first = timeline(on: next, events: calendar).lines.first(where: { $0.start != nil && !$0.isBand }),
              let start = first.start else { return "Nothing planned for tomorrow yet" }
        return "Tomorrow starts with \(first.title) at \(Labels.time(minute: start))"
    }

    /// Close out comes up once it's past `closeFrom` (Planner's `closeAt`, as its notification) and no event is still running or to come
    /// (sweep item 9: never in the middle of an event).
    public func closeOutDue(on day: LocalDay, minute: Int, closeFrom: Int, calendar: [CalendarEvent]) -> Bool {
        let lastEnd = scheduleEvents(on: day, calendar: calendar).map(\.end).max() ?? 0
        return minute >= closeFrom && minute >= lastEnd
    }
}
