import Foundation
import MiraCore
import MiraDomain
import MiraModel

/// Which of a repeating event's days a change is for.
public enum EventScope: Sendable { case thisEvent, allFuture }

/// Everything the form needs to know about an event in a device calendar.
public struct EventDetails: Sendable {
    public var draft: EventDraft
    /// Why it can't be changed here, in one plain line; nil when it can.
    public var readOnly: String?
    public var repeats: Bool
    /// It repeats in a way Mira's repeat choices can't say ("the second Tuesday"). Left as it is.
    public var ownRepeat: Bool
    /// It has several alerts, or one Mira can't say. Left as they are.
    public var ownAlerts: Bool
    /// Deleting it can be undone: not when it repeats, or people were invited.
    public var canBringBack: Bool

    public init(draft: EventDraft, readOnly: String? = nil, repeats: Bool = false, ownRepeat: Bool = false,
                ownAlerts: Bool = false, canBringBack: Bool = true) {
        self.draft = draft
        self.readOnly = readOnly
        self.repeats = repeats
        self.ownRepeat = ownRepeat
        self.ownAlerts = ownAlerts
        self.canBringBack = canBringBack
    }

    public static let calendarReadOnly = "This calendar can only be read, so its events can't be changed."
    public static let someoneElses = "Someone else made this event, so only they can change it."
}

/// Why a calendar change didn't happen.
public enum CalendarWriteError: Error, Equatable {
    /// The event is gone, or was changed somewhere else first.
    case notFound
    case readOnly
}

/// Puts a calendar change back; nil where the calendar can't.
public typealias CalendarRevert = @MainActor () throws -> Void

extension CalendarSource {
    /// The calendars a new event can go in: switched on in Settings, and open to changes.
    @MainActor public var writableCalendars: [DeviceCalendar] {
        let shown = (self as? VisibleCalendarSource)?.shown?()
        return calendars().filter { $0.allowsWrites && (shown?.contains($0.id) ?? true) }
    }
}

/// A change to a device calendar. `undo` is nil when it can't be undone, and the form has said so.
public struct EventChange {
    public let message: String
    public let undo: Undo?
}

/// Events in device calendars, changed the way everything else is: through Commands, with an Undo
/// where the calendar allows one. The event stays in the calendar; Mira never copies it.
extension Commands {
    public func addEvent(_ draft: EventDraft, to calendars: CalendarSource) throws -> EventChange {
        let d = try titled(draft)
        let name = calendars.calendars().first { $0.id == d.calendarID }?.title
        let revert = try calendars.createEvent(d)
        return change(name.map { "Added to \($0)" } ?? "Added", revert)
    }

    public func updateEvent(_ event: CalendarEvent, from old: EventDraft, to draft: EventDraft, scope: EventScope,
                            in calendars: CalendarSource) throws -> EventChange {
        let revert = try calendars.updateEvent(event, from: old, to: titled(draft), scope: scope)
        return change("Saved", revert)
    }

    public func deleteEvent(_ event: CalendarEvent, scope: EventScope, in calendars: CalendarSource) throws -> EventChange {
        change("Deleted \(event.title)", try calendars.deleteEvent(event, scope: scope))
    }

    private func titled(_ draft: EventDraft) throws -> EventDraft {
        guard let title = draft.validTitle else { throw DomainError.emptyTitle }
        var d = draft
        d.title = title
        return d
    }

    private func change(_ message: String, _ revert: CalendarRevert?) -> EventChange {
        EventChange(message: message, undo: revert.map { Undo(message, revert: $0) })
    }
}
