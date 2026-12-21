import MiraCore
import MiraDomain

extension Queries {
    /// Plan my day with the day's calendar events counted as booked: the one plan Today's card,
    /// Ask's card and Siri's answer all read. `events` are the visible calendars' events that day.
    public func planMyDay(on day: LocalDay, now: Int, awake: AwakeHours, events: [CalendarEvent], weekStart: Weekday) -> DayPlanner.Plan? {
        let booked = events.compactMap { e -> Range<Int>? in
            guard let s = e.startMinute, e.extraDays == 0 else { return nil }
            return s..<min(1440, s + max(15, TimelineRules.duration(e.durationMinutes, isEvent: true)))
        }
        return planMyDay(on: day, now: now, awake: awake, calendar: booked, weekStart: weekStart)
    }
}
