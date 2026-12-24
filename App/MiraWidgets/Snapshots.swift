import Foundation
import MiraCore

// What each widget draws, as plain values. The providers fill these from the shared store
// (WidgetReader); placeholders and snapshot tests fill them from `Sample`. Nothing here is
// stored: every number is read fresh from the store each time a timeline is made.

struct TodaySnap: Sendable {
    struct Row: Identifiable, Sendable {
        var id: String
        var title: String
        var start: Int?
        var end: Int?
        var isEvent: Bool
        var done: Bool
        /// Mira's pencil mark from the page it came from, such as "deck is in Library".
        var note: String?
        /// A repeating task: the same check, with a ↻ badge by its title.
        var repeats = false
    }
    var day: LocalDay
    /// "57° · Clear and bright", as Today's sky chip read it; nil shows no weather.
    var sky: String? = nil
    /// Timed things, by start.
    var schedule: [Row]
    /// Open tasks first, then done ones.
    var tasks: [Row]
    var habits: [HabitsSnap.Row]
    var trackers: [TrackerSnap]

    var openTasks: [Row] { tasks.filter { !$0.done } }

    /// The first timed thing that hasn't ended by `minute`.
    func upNext(at minute: Int) -> Row? {
        schedule.first { !$0.done && ($0.end ?? (($0.start ?? 0) + 1)) > minute }
    }

    /// The row after `row` in the schedule.
    func after(_ row: Row) -> Row? {
        guard let i = schedule.firstIndex(where: { $0.id == row.id }), i + 1 < schedule.count else { return nil }
        return schedule[i + 1]
    }

    /// Rows from the last one that finished before `minute`, onward.
    func scheduleFromLastFinished(at minute: Int) -> (past: Row?, rest: [Row]) {
        let past = schedule.last { ($0.end ?? ($0.start ?? 0)) <= minute }
        let rest = schedule.filter { ($0.end ?? (($0.start ?? 0) + 1)) > minute }
        return (past, rest)
    }

    /// "Leave by 6:05" from a pencil note, when one says so.
    func leaveBy(at minute: Int) -> (note: String, title: String)? {
        for r in schedule where (r.start ?? 0) >= minute {
            if let n = r.note, n.lowercased().hasPrefix("leave by") { return (n.prefix(1).uppercased() + n.dropFirst(), r.title) }
        }
        return nil
    }
}

struct HabitsSnap: Sendable {
    struct Row: Identifiable, Sendable {
        var id: String
        var title: String
        var done: Bool
        /// Pencil note: "12 days", "1 of 3 this week" or "4 of 8 glasses". Nil shows nothing.
        var note: String?
        /// False for a habit Mira reads (Apple Health): its row is drawn, never a button.
        var takesTap = true
    }
    var rows: [Row]
    var done: Int { rows.filter(\.done).count }
}

struct TrackerSnap: Identifiable, Sendable {
    enum Look: Sendable {
        /// The mood faces. `mood` is today's face id, nil when not logged yet.
        case mood(mood: String?, loggedAt: Date?)
        /// Days until (or since) a day.
        case countdown(big: String, line: String, title: String)
        /// A count she logs: water, pages a day, a custom count.
        case number
        /// Read from Apple Health or the calendar: never a button.
        case health(source: String)
        /// A book or a show from a collection.
        case thing(ThingSnap)
        /// A yes or no for the day.
        case check
        /// A few words or a place.
        case words(String)
    }
    var id: String
    var name: String
    var look: Look
    var value: Double
    var goal: Double?
    var unit: String?
    /// The amount the + button adds, and its words ("+1 glass").
    var step: Double
    var stepLabel: String
    /// Whether it has a + (or "Done today") button: never for Health, calendar, a countdown, a scale or words.
    var showsButton: Bool
    /// This week, from its first day. nil = a day still to come. For mood: the score.
    var week: [Double?]
    /// For mood: each day's face id this week.
    var weekMoods: [String?]
    var tint: TrackerTint
}

enum TrackerTint: Sendable { case mood, water, steps, sleep, mindful, accent }

struct ThingSnap: Sendable {
    var kindLabel: String
    var title: String
    var reached: Double
    var total: Double?
    var unit: String
    /// "p. 142 of 320 · about 4h left".
    var line: String
    /// "24 pages yesterday".
    var lastLine: String?
    var cover: Data?
    /// True for a film or a game: one tap is the whole log.
    var isYes: Bool
    var loggedToday: Bool
    var asksToFinish: Bool
    var finished: Bool

    /// The short form where the whole line has no room, so nothing is cut off: "p. 142 of 320".
    var tileLine: String { line.components(separatedBy: " · ").first ?? line }
}

struct WeekSnap: Sendable {
    struct Day: Identifiable, Sendable {
        var day: LocalDay
        var first: String?
        var sub: String?
        var id: String { day.iso }
    }
    var today: LocalDay
    var days: [Day]
}

struct MonthSnap: Sendable {
    struct Cell: Identifiable, Sendable {
        var day: LocalDay
        var mood: String?
        var planned: Bool
        var id: String { day.iso }
    }
    struct Coming: Identifiable, Sendable {
        var title: String
        var sub: String?
        var id: String { title + (sub ?? "") }
    }
    var today: LocalDay
    var weekStart: Weekday
    var cells: [Cell]
    var coming: [Coming]
    var pencil: String?
    var hasMoodTracker: Bool
}

struct ProjectSnap: Sendable {
    var id: String?
    var area: String?
    var title: String
    var done: Int
    var total: Int
    var next: String?
    /// The one measure, in words and as a fraction, as the app shows it (build 14, 5.18).
    var words: String? = nil
    var fraction: Double = 0
}

struct NotebookSnap: Sendable {
    var day: LocalDay
    var lines: [String]
}

struct InboxSnap: Sendable {
    var count: Int
    var fromPage: Int
    var other: Int
}

struct NoticedSnap: Sendable {
    var kind: String
    var text: String
}
