import MiraCore
import MiraDomain

extension TimelineLine: DayRow {
    public var rowKind: DayRowKind {
        switch kind { case .event: .event; case .task: .task; case .loop: .loop; case .routine: .routine }
    }
}

extension Queries {
    /// The day summed up: the one count behind Today's Schedule and Calendar's Agenda, so the
    /// same day never says "37 tasks" on one and "34 tasks" on the other (astrid's day, Dec 21).
    public func daySummary(on day: LocalDay, calendar: [CalendarEvent]) -> DaySummary<TimelineLine> {
        DaySummary(timeline(on: day, events: calendar).lines)
    }
}
