import Foundation
import MiraCore
import MiraModel
import MiraParse

/// The event form over an event kept in Mira: only what Mira can hold (no place, alert, calendar or
/// all-day). Everything else on the item, such as its project and people, is left as it is.
extension EventDraft {
    public init(_ d: EntryDraft, today: LocalDay) {
        self.init(title: d.title, startDay: d.day ?? today, startMinute: d.startMinute ?? CaptureDefaults.eventStartMinute,
                  minutes: d.durationMinutes ?? CaptureDefaults.eventDuration, notes: d.body, repeatRule: d.repeatRule)
        // A Mira event on a day with no time is all day.
        if d.day != nil && d.startMinute == nil { setAllDay(true) }
    }
}

extension EntryDraft {
    public mutating func take(_ e: EventDraft) {
        title = e.title
        body = e.notes
        day = e.startDay
        isAnytime = false
        startMinute = e.isAllDay ? nil : e.startMinute
        durationMinutes = e.isAllDay ? nil : e.minutes
        repeatRule = e.repeatRule
    }
}

extension EventDraft {
    /// A line Mira read as an event, for "Edit details" on the review sheet.
    public init(_ line: ReviewLine, today: LocalDay) {
        let p = line.line.parsed
        let reworded = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(title: reworded == p.source && !p.title.isEmpty ? p.title : reworded,
                  startDay: line.day ?? line.capturedOn ?? today, startMinute: p.startMinute ?? CaptureDefaults.eventStartMinute,
                  minutes: p.durationMinutes ?? CaptureDefaults.eventDuration, notes: p.detail ?? "", repeatRule: p.repeatRule)
    }
}
