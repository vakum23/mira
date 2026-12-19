import Foundation

/// What an entry is. The user changes kinds freely: a task with a time can become an event.
public enum EntryKind: String, Codable, Sendable, CaseIterable {
    case task, event, note

    public var label: String {
        switch self {
        case .task: return "Task"
        case .event: return "Event"
        case .note: return "Note"
        }
    }
}

public enum EntryStatus: String, Codable, Sendable, CaseIterable {
    case open, done, letGo
}

/// Whether an entry waits in Inbox or has been filed.
public enum EntryState: String, Codable, Sendable, CaseIterable {
    case inbox, filed
}

public enum DeadlineKind: String, Codable, Sendable, CaseIterable {
    case soft, hard
}

public enum ProjectStatus: String, Codable, Sendable, CaseIterable {
    case active, paused, someday, done
}

public enum HabitSource: String, Codable, Sendable, CaseIterable {
    case manual, health
}

public enum TrackerKind: String, Codable, Sendable, CaseIterable {
    case mood, water, steps, sleep, mindful, reading, watching, countdown, custom
}

public enum TrackerStyle: String, Codable, Sendable, CaseIterable {
    /// Mood faces.
    case faces
    /// A 1 to 5 scale.
    case scale
    case yesNo
    case count
    case number
}

public enum TrackerPlacement: String, Codable, Sendable, CaseIterable {
    case today, week, month
}

public enum CollectionStyle: String, Codable, Sendable, CaseIterable {
    case shelf, poster, box, card, stamp, record
}

/// When a change to a repeating item applies.
public enum RepeatScope: String, Sendable, CaseIterable {
    case thisDayOnly
    case everyTime
}

/// A step in a routine, stored inside the routine.
public struct RoutineStep: Hashable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    /// A habit this step also logs, such as "vitamins".
    public var habitID: UUID?

    public init(id: UUID = UUID(), title: String, habitID: UUID? = nil) {
        self.id = id
        self.title = title
        self.habitID = habitID
    }
}

/// A checklist line inside a task, stored inside the task.
public struct Subtask: Hashable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var isDone: Bool

    public init(id: UUID = UUID(), title: String, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }
}

/// Where a written line sits on its notebook page, in page points.
public struct LineBounds: Hashable, Codable, Sendable {
    public var x: Double, y: Double, width: Double, height: Double
    /// When the ink of this line was erased from the page; nil while it's still written. Kept
    /// with the line's place on the page (an optional field in the same stored blob, so older
    /// lines read as still written and no store migration is needed).
    public var erasedAt: Date?
    /// The strokes that covered the line just before it was erased (`InkCoverage.fingerprint`),
    /// so only those same strokes, brought back by Undo, bring the line back; new writing in
    /// the same place doesn't. Optional in the same blob, so older lines decode as nil.
    public var erasedInk: String?

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
}

/// A birthday or anniversary with an optional year.
public struct MonthDay: Hashable, Codable, Sendable {
    public var month: Int
    public var day: Int
    public var year: Int?

    public init(month: Int, day: Int, year: Int? = nil) {
        self.month = month; self.day = day; self.year = year
    }

    /// The next time this date comes round, on or after `today`. Feb 29 falls on Feb 28 in other years.
    public func next(onOrAfter today: LocalDay) -> LocalDay {
        func on(_ y: Int) -> LocalDay {
            LocalDay(year: y, month: month, day: day)
                ?? LocalDay(year: y, month: month, day: LocalDay.daysIn(month: month, year: y))!
        }
        let thisYear = on(today.year)
        return thisYear >= today ? thisYear : on(today.year + 1)
    }
}
