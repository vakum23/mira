#if canImport(EventKit)
import EventKit
import Foundation
import MiraCore

/// Mira's repeat rule as EventKit's, and back.
enum EventKitRepeat {
    /// EventKit counts Sunday as 1; Mira counts Monday as 0.
    private static func ek(_ w: Weekday) -> EKRecurrenceDayOfWeek { EKRecurrenceDayOfWeek(EKWeekday(rawValue: (w.rawValue + 1) % 7 + 1)!) }

    static func rule(_ r: RepeatRule, start: LocalDay, calendar: Calendar) -> EKRecurrenceRule? {
        let days = (r.days.isEmpty ? [start.weekday] : r.days).map(ek)
        func make(_ f: EKRecurrenceFrequency, _ every: Int = 1, on days: [EKRecurrenceDayOfWeek]? = nil) -> EKRecurrenceRule {
            EKRecurrenceRule(recurrenceWith: f, interval: max(1, every), daysOfTheWeek: days, daysOfTheMonth: nil, monthsOfTheYear: nil,
                             weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil,
                             end: r.until.map { EKRecurrenceEnd(end: $0.date(calendar: calendar, minute: 23 * 60 + 59)) })
        }
        switch r.freq {
        case .none: return nil
        case .daily: return make(.daily)
        case .weekdays: return make(.weekly, on: Weekday.allCases.filter(\.isWeekday).map(ek))
        case .weekly: return make(.weekly, on: days)
        case .monthly: return make(.monthly)
        case .custom:
            switch r.unit {
            case .day: return make(.daily, r.every)
            case .week: return make(.weekly, r.every, on: days)
            // "Every 12 months" is once a year, which other calendars show as yearly.
            case .month: return r.every % 12 == 0 ? make(.yearly, r.every / 12) : make(.monthly, r.every)
            }
        }
    }

    /// Nil when Mira's choices can't say it ("the second Tuesday", "10 times").
    static func mira(_ r: EKRecurrenceRule, start: LocalDay, calendar: Calendar) -> RepeatRule? {
        guard (r.setPositions ?? []).isEmpty, (r.weeksOfTheYear ?? []).isEmpty, (r.daysOfTheYear ?? []).isEmpty,
              (r.recurrenceEnd?.occurrenceCount ?? 0) == 0 else { return nil }
        let until = r.recurrenceEnd?.endDate.map { LocalDay($0, calendar: calendar) }
        let onDays = r.daysOfTheWeek ?? []
        let monthDays = (r.daysOfTheMonth ?? []).map(\.intValue)
        let months = (r.monthsOfTheYear ?? []).map(\.intValue)
        guard onDays.allSatisfy({ $0.weekNumber == 0 }), monthDays.isEmpty || monthDays == [start.day] else { return nil }
        let n = r.interval
        switch r.frequency {
        case .daily:
            guard onDays.isEmpty, monthDays.isEmpty, months.isEmpty else { return nil }
            return n == 1 ? RepeatRule(freq: .daily, until: until) : RepeatRule(freq: .custom, every: n, unit: .day, until: until)
        case .weekly:
            guard monthDays.isEmpty, months.isEmpty else { return nil }
            let days = onDays.isEmpty ? [start.weekday] : onDays.map { Weekday(rawValue: ($0.dayOfTheWeek.rawValue + 5) % 7)! }.sorted()
            if n > 1 { return RepeatRule(freq: .custom, every: n, unit: .week, days: days, until: until) }
            return days == Weekday.allCases.filter(\.isWeekday) ? RepeatRule(freq: .weekdays, until: until)
                : RepeatRule(freq: .weekly, days: days, until: until)
        case .monthly:
            guard onDays.isEmpty, months.isEmpty else { return nil }
            return n == 1 ? RepeatRule(freq: .monthly, until: until) : RepeatRule(freq: .custom, every: n, unit: .month, until: until)
        case .yearly:
            guard onDays.isEmpty, months.isEmpty || months == [start.month] else { return nil }
            return RepeatRule(freq: .custom, every: 12 * n, unit: .month, until: until)
        @unknown default: return nil
        }
    }
}

/// An event's fields as they were, to put them back on it or make it again.
@MainActor
private struct EventSnapshot {
    let calendar: EKCalendar?
    let title: String?
    let location: String?
    let place: EKStructuredLocation?
    let notes: String?
    let url: URL?
    let start: Date
    let end: Date
    let allDay: Bool
    let zone: TimeZone?
    let availability: EKEventAvailability
    let alarms: [EKAlarm]?
    let rules: [EKRecurrenceRule]?

    init(_ e: EKEvent) {
        calendar = e.calendar
        title = e.title
        location = e.location
        place = e.structuredLocation
        notes = e.notes
        url = e.url
        start = e.startDate
        end = e.endDate
        allDay = e.isAllDay
        zone = e.timeZone
        availability = e.availability
        alarms = e.alarms
        rules = e.recurrenceRules
    }

    /// `rules` only where they were changed: touching them on one day of a series is refused.
    func apply(to e: EKEvent, rules putRules: Bool) {
        e.calendar = calendar
        e.title = title
        e.location = location
        if let place { e.structuredLocation = place }
        e.notes = notes
        e.url = url
        e.isAllDay = allDay
        e.timeZone = zone
        e.startDate = start
        e.endDate = end
        if availability != .notSupported { e.availability = availability }
        e.alarms = alarms
        if putRules { e.recurrenceRules = rules }
    }
}

/// Reading one event for the form, and changing it.
extension EventKitCalendarSource {
    private var clock: Calendar { Calendar.autoupdatingCurrent }

    /// The very occurrence a row shows: the event's id, and when this one starts.
    private func find(_ event: CalendarEvent) -> EKEvent? {
        guard hasAccess else { return nil }
        let from = event.day.date(calendar: clock), to = event.day.adding(days: 1).date(calendar: clock)
        return store.events(matching: store.predicateForEvents(withStart: from, end: to, calendars: nil)).first {
            ($0.eventIdentifier ?? $0.calendarItemIdentifier) == event.itemID
                && event.id == "\(event.itemID)@\(Int($0.startDate.timeIntervalSince1970))"
        }
    }

    public func details(of event: CalendarEvent) -> EventDetails? {
        guard let e = find(event) else { return nil }
        let first = LocalDay(e.startDate, calendar: clock)
        let rules = e.recurrenceRules ?? []
        let rule = rules.count == 1 ? EventKitRepeat.mira(rules[0], start: first, calendar: clock) : nil
        let alarms = e.alarms ?? []
        let plain = alarms.count == 1 && alarms[0].absoluteDate == nil && alarms[0].structuredLocation == nil
        let alert = plain ? Int((-alarms[0].relativeOffset / 60).rounded()) : nil
        let place = e.location ?? "", notes = e.notes ?? "", id = e.calendar.calendarIdentifier
        let draft: EventDraft
        if e.isAllDay {
            draft = EventDraft(title: e.title ?? "", allDay: first, through: LocalDay(e.endDate.addingTimeInterval(-1), calendar: clock),
                               calendarID: id, location: place, notes: notes, repeatRule: rule, alert: alert)
        } else {
            let c = clock.dateComponents([.hour, .minute], from: e.startDate)
            draft = EventDraft(title: e.title ?? "", startDay: first, startMinute: (c.hour ?? 0) * 60 + (c.minute ?? 0),
                               minutes: Int(e.endDate.timeIntervalSince(e.startDate) / 60), calendarID: id,
                               location: place, notes: notes, repeatRule: rule, alert: alert)
        }
        let repeats = e.hasRecurrenceRules || e.isDetached
        return EventDetails(draft: draft,
                            readOnly: !e.calendar.allowsContentModifications ? EventDetails.calendarReadOnly
                                : e.organizer.map { !$0.isCurrentUser } == true ? EventDetails.someoneElses : nil,
                            repeats: repeats, ownRepeat: repeats && rule == nil, ownAlerts: !alarms.isEmpty && !plain,
                            canBringBack: !repeats && !e.hasAttendees)
    }

    private func write(dates d: EventDraft, to e: EKEvent) {
        e.isAllDay = d.isAllDay
        e.startDate = d.startDay.date(calendar: clock, minute: d.isAllDay ? 0 : d.startMinute)
        // An all-day event's end is inside its last day.
        e.endDate = d.endDay.date(calendar: clock, minute: d.isAllDay ? 23 * 60 + 59 : d.endMinute)
    }

    private func write(alert: Int?, to e: EKEvent) {
        e.alarms = alert.map { [EKAlarm(relativeOffset: TimeInterval(-$0 * 60))] }
    }

    private func writable(_ id: String?) throws -> EKCalendar {
        guard let id, let c = store.calendar(withIdentifier: id), c.allowsContentModifications else { throw CalendarWriteError.readOnly }
        return c
    }

    /// Saves, and on a refusal takes the half-made change back so nothing shows that isn't saved.
    private func keep(_ e: EKEvent, _ span: EKSpan) throws {
        do { try store.save(e, span: span) } catch { e.rollback(); throw error }
    }

    public func createEvent(_ d: EventDraft) throws -> CalendarRevert? {
        let e = EKEvent(eventStore: store)
        e.calendar = try writable(d.calendarID)
        e.title = d.title
        e.location = d.location.isEmpty ? nil : d.location
        e.notes = d.notes.isEmpty ? nil : d.notes
        write(dates: d, to: e)
        write(alert: d.alert, to: e)
        if let r = d.repeatRule { e.recurrenceRules = EventKitRepeat.rule(r, start: d.startDay, calendar: clock).map { [$0] } }
        let span: EKSpan = d.repeatRule == nil ? .thisEvent : .futureEvents
        try store.save(e, span: span)
        return { [store] in
            guard e.refresh() else { throw CalendarWriteError.notFound }
            try store.remove(e, span: span)
        }
    }

    public func updateEvent(_ event: CalendarEvent, from old: EventDraft, to d: EventDraft, scope: EventScope) throws -> CalendarRevert? {
        guard let e = find(event) else { throw CalendarWriteError.notFound }
        guard e.calendar.allowsContentModifications else { throw CalendarWriteError.readOnly }
        let repeated = e.hasRecurrenceRules || e.isDetached
        let before = EventSnapshot(e)
        let newRule = d.repeatRule != old.repeatRule
        // Only what she changed is written, so what Mira can't show (a map pin, a second alert) stays.
        if d.calendarID != old.calendarID { e.calendar = try writable(d.calendarID) }
        if d.title != old.title { e.title = d.title }
        if d.location != old.location { e.location = d.location.isEmpty ? nil : d.location }
        if d.notes != old.notes { e.notes = d.notes.isEmpty ? nil : d.notes }
        if d.isAllDay != old.isAllDay || d.startDay != old.startDay || d.endDay != old.endDay
            || (!d.isAllDay && (d.startMinute != old.startMinute || d.endMinute != old.endMinute)) { write(dates: d, to: e) }
        if d.alert != old.alert { write(alert: d.alert, to: e) }
        if newRule { e.recurrenceRules = d.repeatRule.flatMap { EventKitRepeat.rule($0, start: d.startDay, calendar: clock) }.map { [$0] } }
        let span: EKSpan = newRule || scope == .allFuture ? .futureEvents : .thisEvent
        try keep(e, span)
        // Changing the rest of a series splits it in two; that can't be put back.
        if repeated && span == .futureEvents { return nil }
        return { [store] in
            guard e.refresh() else { throw CalendarWriteError.notFound }
            before.apply(to: e, rules: newRule)
            try store.save(e, span: span)
        }
    }

    public func deleteEvent(_ event: CalendarEvent, scope: EventScope) throws -> CalendarRevert? {
        guard let e = find(event) else { throw CalendarWriteError.notFound }
        guard e.calendar.allowsContentModifications else { throw CalendarWriteError.readOnly }
        let before = e.hasRecurrenceRules || e.isDetached || e.hasAttendees ? nil : EventSnapshot(e)
        try store.remove(e, span: scope == .allFuture ? .futureEvents : .thisEvent)
        guard let before else { return nil }
        return { [store] in
            let again = EKEvent(eventStore: store)
            before.apply(to: again, rules: false)
            try store.save(again, span: .thisEvent)
        }
    }
}
#endif
