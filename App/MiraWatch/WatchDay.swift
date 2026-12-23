import Foundation
import MiraCore
import MiraModel
import MiraDomain

/// What the Watch and its complications show, read once from the store for a day and a minute.
/// The Watch app builds one per refresh and every card reads it (no fetches in `body`); the
/// complications build one per timeline entry, each for its own moment.
struct WatchDay {
    struct Timed {
        let id: UUID
        let title: String
        let start: Int
        let length: Int
    }
    struct Step {
        let task: Entry
        let project: String
    }
    struct HabitRing: Identifiable {
        let habit: Habit
        let stats: HabitStats
        var id: UUID { habit.id }
    }

    let day: LocalDay
    let minute: Int
    var now: Timed?
    var next: Timed?
    var open: [DayItem] = []
    var doneCount = 0
    var steps: [Step] = []
    var habits: [HabitRing] = []
    var mood: Tracker?
    var todayMood: String?

    var habitsDone: Int { habits.filter(\.stats.isDoneToday).count }
    /// Minutes left of what's on now.
    var nowLeft: Int? { now.map { $0.start + $0.length - minute } }

    @MainActor
    static func read(_ q: Queries, day: LocalDay, minute: Int, weekStart: Weekday) -> WatchDay {
        var d = WatchDay(day: day, minute: minute)
        let items = q.items(on: day)
        // Now and next: Mira's own timed items. (One day-timeline query shared with Today and
        // the widgets is being built in Calendar; this reads it once it lands.)
        let timed = items.filter { $0.startMinute != nil && !$0.isDone && $0.status == .open }
            .map { Timed(id: $0.entry.id, title: $0.title, start: $0.startMinute!, length: $0.durationMinutes ?? 60) }
            .sorted { $0.start < $1.start }
        d.now = timed.first { $0.start <= minute && $0.start + $0.length > minute }
        d.next = timed.first { $0.start > minute }
        let tasks = items.filter { $0.kind == .task && $0.status != .letGo }
        // Today's own, then what's still open from earlier days (build 13).
        d.open = tasks.filter { !$0.isDone } + (day == .today() ? q.earlierOpen(before: day) : [])
        d.doneCount = tasks.filter(\.isDone).count
        // A focus project's next step that is already on To do isn't listed twice.
        let onList = Set(d.open.map(\.entry.id))
        d.steps = q.focusProjects().compactMap { p in
            q.nextTask(of: p).flatMap { onList.contains($0.id) ? nil : Step(task: $0, project: p.title) }
        }
        d.habits = q.habitsDue(on: day).map { HabitRing(habit: $0, stats: q.stats(for: $0, today: day, weekStart: weekStart)) }
        d.mood = q.trackers().first { $0.kind == .mood }
        // The latest pick counts, as on Today's mood tile.
        d.todayMood = d.mood?.latest(on: day)?.label
        return d
    }
}

/// The Watch's words, one formatter for the app and the watch face.
enum WatchWords {
    /// "40 min", "1h 15m" (prototype `fmtDur`).
    static func span(_ minutes: Int) -> String {
        minutes < 60 ? "\(max(minutes, 0)) min" : Labels.duration(minutes: minutes)
    }

    static func minute(of date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}
