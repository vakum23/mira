import Foundation
import MiraCore
import MiraModel

/// Everything the item editor can change on an entry, as a plain value.
///
/// The editor edits a draft, and the save command applies it. The same type is the
/// snapshot that Undo puts back, so "what can be edited" and "what Undo restores"
/// can never drift apart.
@MainActor
public struct EntryDraft {
    public var kind: EntryKind
    public var title: String
    public var body: String
    public var day: LocalDay?
    public var startMinute: Int?
    public var durationMinutes: Int?
    public var isAnytime: Bool
    public var repeatRule: RepeatRule?
    public var status: EntryStatus
    public var doneAt: Date?
    public var state: EntryState
    public var subtasks: [Subtask]
    public var topic: String?
    public var isPinned: Bool
    public var project: Project?
    public var milestone: Milestone?
    public var area: Area?
    public var people: [Person]

    public init(kind: EntryKind = .task, title: String = "", body: String = "", day: LocalDay? = nil,
                startMinute: Int? = nil, durationMinutes: Int? = nil, isAnytime: Bool = false,
                repeatRule: RepeatRule? = nil, status: EntryStatus = .open, doneAt: Date? = nil,
                state: EntryState = .filed, subtasks: [Subtask] = [], topic: String? = nil, isPinned: Bool = false,
                project: Project? = nil, milestone: Milestone? = nil, area: Area? = nil, people: [Person] = []) {
        self.kind = kind
        self.title = title
        self.body = body
        self.day = day
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.isAnytime = isAnytime
        self.repeatRule = repeatRule
        self.status = status
        self.doneAt = doneAt
        self.state = state
        self.subtasks = subtasks
        self.topic = topic
        self.isPinned = isPinned
        self.project = project
        self.milestone = milestone
        self.area = area
        self.people = people
    }

    /// A snapshot of `entry` as it is now.
    public init(_ entry: Entry) {
        self.init(kind: entry.kind, title: entry.title, body: entry.body, day: entry.day,
                  startMinute: entry.startMinute, durationMinutes: entry.durationMinutes,
                  isAnytime: entry.isAnytime, repeatRule: entry.repeatRule, status: entry.status,
                  doneAt: entry.doneAt, state: entry.state, subtasks: entry.subtasks, topic: entry.topic,
                  isPinned: entry.isPinned, project: entry.project, milestone: entry.milestone,
                  area: entry.area, people: entry.livePeople)
    }

    /// Writes every field onto `entry`.
    public func apply(to entry: Entry) {
        entry.kind = kind
        entry.title = title
        entry.body = body
        entry.day = isAnytime ? nil : day
        entry.startMinute = isAnytime ? nil : startMinute
        entry.durationMinutes = durationMinutes
        entry.isAnytime = isAnytime
        entry.repeatRule = repeatRule
        entry.status = status
        entry.doneAt = doneAt
        entry.state = state
        entry.subtasks = subtasks
        entry.topic = topic
        entry.isPinned = isPinned
        entry.project = project
        // A milestone always belongs to the entry's project.
        entry.milestone = milestone?.project === project ? milestone : nil
        entry.area = area
        // People in Trash aren't in the draft; their links stay so Restore brings them back.
        entry.people = people + (entry.people ?? []).filter { p in p.deletedAt != nil && !people.contains { $0 === p } }
        entry.updatedAt = Date()
    }

    /// The trimmed title, or nil when it's empty. Saving an empty title is refused.
    public var validTitle: String? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

/// Where the Move to sheet sends an item.
public enum MoveTarget: Equatable, Sendable {
    /// A day, keeping the item's time unless a new one is given.
    case day(LocalDay, startMinute: Int?? = .none, durationMinutes: Int?? = .none)
    case anytime
}

/// Raised by commands when the input can't be saved, so the editor can flag the field.
public enum DomainError: Error, Equatable {
    case emptyTitle
    case notRepeating
    /// The thing to change is gone (a list line deleted elsewhere, say).
    case notFound
    /// "Mark done" for something already done that day: nothing changes.
    case alreadyDone
    /// A total below zero, or not a number (setting a day's total, build 13).
    case invalidAmount
}
