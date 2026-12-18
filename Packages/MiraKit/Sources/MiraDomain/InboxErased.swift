import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// Things still open whose handwritten line was erased from its page: the Inbox asks
    /// whether the erasing meant the thing too (prototype `ib.resolve`).
    public func erasedButOpen() -> [(line: CaptureLine, entry: Entry)] {
        let lines = (try? context.fetch(FetchDescriptor<CaptureLine>(predicate: #Predicate { $0.boundsData != nil }))) ?? []
        return lines.compactMap { line in
            guard line.bounds?.erasedAt != nil, let e = line.entry, e.deletedAt == nil,
                  e.state == .filed, e.status == .open else { return nil }
            return (line, e)
        }
        .sorted { ($0.line.bounds?.erasedAt ?? .distantPast) > ($1.line.bounds?.erasedAt ?? .distantPast) }
    }
}

extension Commands {
    /// An erased line's thing goes too ("Deleted the line’s task too"), or stays, no longer
    /// tied to the erased ink ("Kept the task"). Either way the Inbox stops asking.
    public func resolveErased(_ line: CaptureLine, keep: Bool) -> Undo {
        guard let entry = line.entry else { return Undo("Nothing to change") {} }
        let word = entry.kind.label.lowercased()
        if keep {
            line.entry = nil
            try? context.save()
            return Undo("Kept the \(word)") { [self] in
                line.entry = entry
                try? context.save()
            }
        }
        entry.deletedAt = Date()
        try? context.save()
        return Undo("Deleted the line’s \(word) too") { [self] in
            entry.deletedAt = nil
            try? context.save()
        }
    }
}

/// When an Inbox line goes, from the change drawer's chips.
public enum InboxWhen: String, CaseIterable, Sendable {
    case today, tomorrow, weekend, nextWeek, anytime

    public var label: String {
        switch self {
        case .today: "Today"
        case .tomorrow: "Tomorrow"
        case .weekend: "Weekend"
        case .nextWeek: "Next week"
        case .anytime: "Anytime"
        }
    }

    /// The day it means, or nil for Anytime. The weekend is the coming Saturday (today if it is one);
    /// next week is the first day of the next week.
    public func day(today: LocalDay, weekStart: Weekday) -> LocalDay? {
        switch self {
        case .today: return today
        case .tomorrow: return today.adding(days: 1)
        case .weekend:
            var d = today
            while d.weekday != .saturday { d = d.adding(days: 1) }
            return d
        case .nextWeek: return today.startOfWeek(weekStart).adding(days: 7)
        case .anytime: return nil
        }
    }
}

extension Commands {
    /// Files an Inbox line the way she set it in the change drawer: as a task, event or note,
    /// when, and in which project. One Undo puts it back in the Inbox as it was.
    public func fileAs(_ entry: Entry, kind: EntryKind, when: InboxWhen?, project: Project?, weekStart: Weekday) throws -> Undo {
        var d = EntryDraft(entry)
        d.kind = kind
        if let when {
            d.day = when.day(today: today(), weekStart: weekStart)
            d.isAnytime = when == .anytime && kind != .note
            if d.day == nil { d.startMinute = nil; d.durationMinutes = nil }
        }
        if kind == .event && d.day == nil { d.day = today() }
        if kind == .note { d.isAnytime = false }
        d.project = project ?? d.project
        let edit = try save(entry, draft: d)
        let filed = file(entry)
        return Undo.combined(filed.message, [edit, filed])
    }
}

extension Commands {
    /// A copy of an item, not done, filed beside it: "Duplicated".
    public func duplicate(_ entry: Entry) throws -> (Entry, Undo) {
        var d = EntryDraft(entry)
        d.title = "\(entry.title) (copy)"
        d.status = .open
        d.doneAt = nil
        d.state = .filed
        let (copy, added) = try add(d)
        return (copy, Undo("Duplicated", revert: added.revert))
    }
}

extension Commands {
    /// Turns a task, event or note into a habit (every day) or a project, as Add could have made
    /// it (call-out 28). The item goes to Trash; one Undo brings it back and removes what it became.
    public func turnIntoHabit(_ entry: Entry, title: String) throws -> Undo {
        let (_, made) = try addHabit(title: title, rhythm: .daily)
        let gone = delete(entry)
        return Undo.combined("Now a habit: \(title)", [made, gone])
    }

    public func turnIntoProject(_ entry: Entry, title: String) throws -> Undo {
        let (_, made) = try addProject(title: title, why: entry.body)
        let gone = delete(entry)
        return Undo.combined("Now a project: \(title)", [made, gone])
    }
}
