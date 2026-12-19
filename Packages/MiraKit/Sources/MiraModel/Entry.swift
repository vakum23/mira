import Foundation
import SwiftData
import MiraCore

/// The heart of the app: one type for tasks, events and notes.
///
/// Today, Calendar, Anytime and Inbox are all queries over entries. The user changes
/// kinds freely, so a task that gets a time can become an event without copying data.
///
/// CloudKit rules: every stored property has a default or is optional, every
/// relationship is optional, and there are no unique constraints.
@Model
public final class Entry {
    public var id: UUID = UUID()
    public var kindRaw: String = EntryKind.task.rawValue
    public var title: String = ""
    public var body: String = ""

    /// The day it's planned for, as "YYYY-MM-DD". nil with `isAnytime` false means undated.
    public var dayISO: String?
    /// Minutes after midnight. nil means "no time".
    public var startMinute: Int?
    public var durationMinutes: Int?
    /// Ready whenever, with no day.
    public var isAnytime: Bool = false

    public var statusRaw: String = EntryStatus.open.rawValue
    public var doneAt: Date?
    public var repeatData: Data?
    public var stateRaw: String = EntryState.filed.rawValue
    public var subtasksData: Data?

    /// For notes.
    public var topic: String?
    public var isPinned: Bool = false

    /// The EventKit event this entry is linked to, when the user put it on a device calendar.
    public var calendarItemID: String?
    /// Mira's guess, shown as a suggested chip while the entry waits in Inbox.
    public var suggestion: String?

    public var sortOrder: Double = 0
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var deletedAt: Date?
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?

    /// Hidden while an Empty Trash toast can still be undone. Never stored.
    @Transient public var isPurging: Bool = false

    public var project: Project?
    public var milestone: Milestone?
    public var area: Area?
    public var people: [Person]? = []

    @Relationship(deleteRule: .cascade, inverse: \Occurrence.entry)
    public var occurrences: [Occurrence]? = []

    @Relationship(inverse: \CaptureLine.entry)
    public var sourceLine: CaptureLine?

    public init(kind: EntryKind = .task, title: String, day: LocalDay? = nil, startMinute: Int? = nil,
                durationMinutes: Int? = nil, isAnytime: Bool = false, state: EntryState = .filed) {
        self.kindRaw = kind.rawValue
        self.title = title
        self.dayISO = day?.iso
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.isAnytime = isAnytime
        self.stateRaw = state.rawValue
    }
}

extension Entry {
    public var kind: EntryKind {
        get { EntryKind(rawValue: kindRaw) ?? .task }
        set { kindRaw = newValue.rawValue }
    }

    public var status: EntryStatus {
        get { EntryStatus(rawValue: statusRaw) ?? .open }
        set { statusRaw = newValue.rawValue }
    }

    public var state: EntryState {
        get { EntryState(rawValue: stateRaw) ?? .filed }
        set { stateRaw = newValue.rawValue }
    }

    public var day: LocalDay? {
        get { dayISO.flatMap(LocalDay.init(iso:)) }
        set { dayISO = newValue?.iso }
    }

    public var repeatRule: RepeatRule? {
        get { BlobCoding.decode(RepeatRule.self, from: repeatData) }
        set { repeatData = newValue?.repeats == true ? BlobCoding.encode(newValue) : nil }
    }

    public var subtasks: [Subtask] {
        get { BlobCoding.decode([Subtask].self, from: subtasksData) ?? [] }
        set { subtasksData = newValue.isEmpty ? nil : BlobCoding.encode(newValue) }
    }

    public var isDone: Bool { status == .done }
    public var isDeleted: Bool { deletedAt != nil }
    public var isRepeating: Bool { repeatRule?.repeats == true }
    public var isTimed: Bool { startMinute != nil }

    /// The occurrence override stored for one day of a repeating entry, if any.
    public func occurrence(on day: LocalDay) -> Occurrence? {
        (occurrences ?? []).first { $0.dayISO == day.iso }
    }
}

/// One day of a repeating entry that differs from the series: done, moved, skipped
/// or edited "this day only". Only stored when something differs.
@Model
public final class Occurrence {
    public var id: UUID = UUID()
    /// The series day this record is about.
    public var dayISO: String = ""
    public var statusRaw: String = EntryStatus.open.rawValue
    public var doneAt: Date?
    /// Removed from this day only.
    public var isSkipped: Bool = false
    /// "This day only" overrides. nil means "same as the series".
    public var titleOverride: String?
    public var startMinuteOverride: Int?
    public var durationOverride: Int?
    /// Moved to another day, this time only.
    public var movedToDayISO: String?
    public var updatedAt: Date = Date()

    public var entry: Entry?

    public init(day: LocalDay, entry: Entry) {
        self.dayISO = day.iso
        self.entry = entry
    }
}

extension Occurrence {
    public var day: LocalDay? { LocalDay(iso: dayISO) }

    public var status: EntryStatus {
        get { EntryStatus(rawValue: statusRaw) ?? .open }
        set { statusRaw = newValue.rawValue }
    }

    public var movedToDay: LocalDay? {
        get { movedToDayISO.flatMap(LocalDay.init(iso:)) }
        set { movedToDayISO = newValue?.iso }
    }

    /// True when nothing on this record differs from the series, so it can be removed.
    public var isEmpty: Bool {
        status == .open && !isSkipped && titleOverride == nil && startMinuteOverride == nil
            && durationOverride == nil && movedToDayISO == nil
    }
}
