import Foundation
import SwiftData
import MiraCore
import MiraModel

/// One entry as it appears on one day. For repeating entries this merges the series
/// with any "this day only" override stored for that day.
public struct DayItem: Identifiable {
    public let entry: Entry
    public let day: LocalDay
    public let occurrence: Occurrence?

    public var id: String { "\(entry.id.uuidString)@\(day.iso)" }
    public var isOccurrence: Bool { entry.isRepeating }

    public var title: String { occurrence?.titleOverride ?? entry.title }
    public var startMinute: Int? { occurrence?.startMinuteOverride ?? entry.startMinute }
    public var durationMinutes: Int? { occurrence?.durationOverride ?? entry.durationMinutes }
    public var status: EntryStatus { entry.isRepeating ? (occurrence?.status ?? .open) : entry.status }
    public var isDone: Bool { status == .done }
    public var kind: EntryKind { entry.kind }
}

/// Every screen reads the store through these. Counts, progress, streaks and
/// "next step" are always computed here, never cached on a screen.
@MainActor
public struct Queries {
    public let context: ModelContext
    /// The first day of her week, for "every 2 weeks" (architect 10). Defaults to the app's
    /// setting, which MiraSession (and the widgets and Watch) keep in `savedWeekStart`.
    public let weekStart: Weekday

    /// Her week start as the app last read it from her settings. Set by whoever owns the settings.
    public static var savedWeekStart: Weekday = .monday

    public init(_ context: ModelContext, weekStart: Weekday? = nil) {
        self.context = context
        self.weekStart = weekStart ?? Queries.savedWeekStart
    }

    // MARK: Days

    /// Everything planned on `day`: timed items first by start time, then untimed in order.
    /// Includes repeating entries that land on the day, and drops items let go.
    public func items(on day: LocalDay) -> [DayItem] {
        let iso: String? = day.iso
        let filed = EntryState.filed.rawValue
        let predicate = #Predicate<Entry> { entry in
            entry.dayISO == iso && entry.deletedAt == nil && entry.repeatData == nil && entry.stateRaw == filed
        }
        let single: [Entry] = (try? context.fetch(FetchDescriptor<Entry>(predicate: predicate))) ?? []
        return dayItems(day, single: single, repeating: repeatingEntries())
    }

    /// `items(on:)` for every day of a range, read with one fetch of the dated entries and one of
    /// the repeating ones (architect 4: the month grid fetched both again for each of 42 cells).
    public func items(in range: ClosedRange<LocalDay>) -> [LocalDay: [DayItem]] {
        let lo = range.lowerBound.iso, hi = range.upperBound.iso
        let filed = EntryState.filed.rawValue
        let predicate = #Predicate<Entry> { entry in
            entry.deletedAt == nil && entry.repeatData == nil && entry.stateRaw == filed
                && (entry.dayISO ?? "") >= lo && (entry.dayISO ?? "") <= hi
        }
        let dated: [Entry] = (try? context.fetch(FetchDescriptor<Entry>(predicate: predicate))) ?? []
        let byDay = Dictionary(grouping: dated) { $0.dayISO ?? "" }
        let repeating = repeatingEntries()
        var out: [LocalDay: [DayItem]] = [:]
        var d = range.lowerBound
        while d <= range.upperBound {
            out[d] = dayItems(d, single: byDay[d.iso] ?? [], repeating: repeating)
            d = d.adding(days: 1)
        }
        return out
    }

    /// One day's items from entries already fetched: the one rule both `items` read.
    private func dayItems(_ day: LocalDay, single: [Entry], repeating: [Entry]) -> [DayItem] {
        let iso = day.iso
        var out: [DayItem] = single
            .filter { $0.status != .letGo && $0.kind != .note }
            .map { DayItem(entry: $0, day: day, occurrence: nil) }

        for entry in repeating {
            guard let start = entry.day else { continue }
            if RecurrenceEngine.occurs(entry.repeatRule, start: start, on: day, weekStart: weekStart) {
                let occ = entry.occurrence(on: day)
                if occ?.isSkipped == true || occ?.movedToDay != nil || occ?.status == .letGo { continue }
                out.append(DayItem(entry: entry, day: day, occurrence: occ))
            }
            // Occurrences moved onto this day from another one.
            for occ in entry.occurrences ?? [] where occ.movedToDayISO == iso && !occ.isSkipped && occ.status != .letGo {
                if let from = occ.day { out.append(DayItem(entry: entry, day: from, occurrence: occ)) }
            }
        }
        return out.sorted(by: Queries.dayOrder)
    }

    /// Timed items first, by start; then untimed by the order they were made.
    static func dayOrder(_ a: DayItem, _ b: DayItem) -> Bool {
        switch (a.startMinute, b.startMinute) {
        case let (x?, y?): return x != y ? x < y : a.entry.createdAt < b.entry.createdAt
        case (.some, nil): return true
        case (nil, .some): return false
        case (nil, nil):
            return a.entry.sortOrder != b.entry.sortOrder
                ? a.entry.sortOrder < b.entry.sortOrder
                : a.entry.createdAt < b.entry.createdAt
        }
    }

    /// Which of the day's tasks a count covers: all of them (Close out, Start the day, the
    /// Watch), or only those with no time (the Today card; timed ones are on the Schedule).
    public enum TaskScope: Sendable { case all, untimed }

    /// Done and total tasks for `day`. Every "N of M done" reads this.
    public func taskCount(on day: LocalDay, scope: TaskScope = .all) -> (done: Int, total: Int) {
        let tasks = items(on: day).filter { $0.kind == .task && (scope == .all || $0.startMinute == nil) }
        return (tasks.filter(\.isDone).count, tasks.count)
    }

    /// True when `entry` is done on `day`: that day's occurrence for a repeating entry, the entry
    /// itself for a one-off. "Mark done" reads this, never the series' own status.
    public func isDone(_ entry: Entry, on day: LocalDay) -> Bool {
        entry.isRepeating ? entry.occurrence(on: day)?.status == .done : entry.status == .done
    }

    public func repeatingEntries() -> [Entry] {
        (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.repeatData != nil && $0.stateRaw == "filed"
        }))) ?? []
    }

    // MARK: Lists

    public func inbox() -> [Entry] {
        let descriptor = FetchDescriptor<Entry>(
            predicate: #Predicate { $0.deletedAt == nil && $0.stateRaw == "inbox" },
            sortBy: [SortDescriptor(\.createdAt)])
        return (try? context.fetch(descriptor)) ?? []
    }

    public func anytime() -> [Entry] {
        let descriptor = FetchDescriptor<Entry>(
            predicate: #Predicate {
                $0.deletedAt == nil && $0.isAnytime == true && $0.stateRaw == "filed" && $0.statusRaw == "open"
            },
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Notes, pinned first, newest first.
    public func notes() -> [Entry] {
        let descriptor = FetchDescriptor<Entry>(
            predicate: #Predicate { $0.deletedAt == nil && $0.kindRaw == "note" && $0.stateRaw == "filed" },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        let all = (try? context.fetch(descriptor)) ?? []
        return all.filter(\.isPinned) + all.filter { !$0.isPinned }
    }

    /// Deleted entries, most recent first.
    public func trash() -> [Entry] {
        let descriptor = FetchDescriptor<Entry>(
            predicate: #Predicate { $0.deletedAt != nil },
            sortBy: [SortDescriptor(\.deletedAt, order: .reverse)])
        return ((try? context.fetch(descriptor)) ?? []).filter { !$0.isPurging }
    }

    public func entries(about person: Person) -> [Entry] {
        (person.entries ?? []).filter { $0.deletedAt == nil }.sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: Projects

    /// Projects in focus first, then by area order, then by title.
    /// Life areas in their order, archived ones left out.
    public func areas() -> [Area] {
        ((try? context.fetch(FetchDescriptor<Area>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
            .filter { $0.archivedAt == nil }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    /// A project's first open task in milestone order: the one "Next" ticks off. Every "next
    /// step" (In focus, the project page, Everything else, nudges, the Watch, Ask) reads this.
    ///
    /// Within the first milestone that still has open tasks (tasks with no milestone are weighed
    /// among themselves, last): the open task with the earliest day, an overdue one earliest of
    /// all, a repeating one by its next open day; undated ones after, in the order she set. Before
    /// Dec 21 it took the first in hand order and never looked at dates, so an imported June task
    /// beat a December one (astrid).
    public func nextTask(of project: Project, today: LocalDay = .today()) -> Entry? {
        let open = orderedTasks(of: project)
            // Not from a reached milestone: its open tasks are folded away there (QA, Dec 19).
            .filter { $0.status == .open && !($0.liveMilestone.map { isReached($0) } ?? false) }
        guard let first = open.first else { return nil }
        // orderedTasks keeps milestone order, loose tasks last: the first task's group is the one.
        let group = open.filter { $0.liveMilestone?.id == first.liveMilestone?.id }
        func when(_ e: Entry) -> LocalDay? { e.isRepeating ? nextOpenDay(of: e, from: today) : e.day }
        let dated = group.compactMap { e in when(e).map { (e, $0) } }
        // min(by:) keeps the first of equals, so a tie goes to her order.
        if let soonest = dated.min(by: { $0.1 < $1.1 }) { return soonest.0 }
        return group.first
    }

    /// A repeating item's next day still to do from `today`: today's when it's open, else the next.
    public func nextOpenDay(of e: Entry, from today: LocalDay) -> LocalDay? {
        guard e.isRepeating, let start = e.day else { return nil }
        for n in 0..<370 {
            let d = today.adding(days: n)
            if d >= start, RecurrenceEngine.occurs(e.repeatRule, start: start, on: d, weekStart: weekStart), !isDone(e, on: d),
               e.occurrence(on: d)?.isSkipped != true, e.occurrence(on: d)?.status != .letGo {
                return d
            }
        }
        return nil
    }

    public func projects(status: ProjectStatus? = nil) -> [Project] {
        let all = (try? context.fetch(FetchDescriptor<Project>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return all
            .filter { status == nil || $0.status == status }
            .sorted {
                // Focus first, then the order she set (or made them in), as the prototype lists them.
                if $0.isFocus != $1.isFocus { return $0.isFocus }
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
                return $0.title.localizedStandardCompare($1.title) == .orderedAscending
            }
    }

    public func tasks(of project: Project) -> [Entry] {
        (project.entries ?? []).filter { $0.deletedAt == nil && $0.kind == .task }
    }

    public func progress(of project: Project, today: LocalDay = .today()) -> ProjectProgress {
        var p = ProjectProgress.compute(tasks(of: project).map { e in
            ProgressTask(title: e.title, isDone: e.isDone, milestoneOrder: e.liveMilestone?.order,
                         order: Int(e.sortOrder), isLetGo: e.status == .letGo,
                         milestoneReached: e.liveMilestone.map { isReached($0) } ?? false)
        }, milestones: milestoneProgress(of: project))
        // One next step everywhere: the same task nextTask names (review 05, architect 4).
        p.nextStep = nextTask(of: project, today: today)?.title
        return p
    }

    /// Project deadlines and dated milestones from `range`, soonest first.
    public func deadlines(in range: ClosedRange<LocalDay>) -> [Deadline] {
        var out: [Deadline] = []
        for p in projects() where p.status != .done {
            if let d = p.deadline, range.contains(d) {
                out.append(Deadline(day: d, title: p.title, kind: p.deadlineKind ?? .soft, project: p, milestone: nil))
            }
            for m in p.orderedMilestones where !isReached(m) {
                if let d = m.day, range.contains(d) {
                    out.append(Deadline(day: d, title: m.title, kind: .soft, project: p, milestone: m))
                }
            }
        }
        return out.sorted { $0.day < $1.day }
    }

    // MARK: Habits

    public func habits(includeArchived: Bool = false) -> [Habit] {
        let all = (try? context.fetch(FetchDescriptor<Habit>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        return includeArchived ? all : all.filter { $0.archivedAt == nil }
    }

    /// The live habits due on `day`: daily ones, ones set for this weekday, and "N times a
    /// week" ones (any day counts toward those). Today's card, Close out and Vision all count
    /// from this, so they say the same number.
    public func habitsDue(on day: LocalDay) -> [Habit] {
        habits().filter { h in
            guard !h.isPaused else { return false }
            if case .timesPerWeek = h.rhythm { return true }
            return h.rhythm.isScheduled(on: day)
        }
    }

    /// The habits due on `day` and those of them met (architect 5): met means the day's goal was
    /// reached ("8 glasses" needs 8, not 1), or for "N times a week" that it was done that day.
    /// A habit started after `day` was not due then. Today's card, Close out and the Calendar's
    /// habit cards all count from this.
    public func habitsMet(on day: LocalDay) -> (met: [Habit], due: [Habit]) {
        let due = habitsDue(on: day).filter { h in h.startedOn.map { $0 <= day } ?? true }
        return (due.filter { isMet($0, on: day) }, due)
    }

    /// True when `habit` reached its goal on `day` (any amount counts for "N times a week").
    public func isMet(_ habit: Habit, on day: LocalDay) -> Bool {
        let v = habit.valuesByDay[day] ?? 0
        if case .timesPerWeek = habit.rhythm { return v > 0 }
        return v >= habit.rhythm.dailyGoal
    }

    /// Days a habit was met, month by month, newest first: this month counts up to today.
    /// `days` counts only the days it was due (all days for a daily or weekly-count habit).
    /// A weekly habit ("3 times a week") counts weeks, not days: `met` and `days` are then weeks
    /// met and weeks counted, the same `HabitPeriod.weeks` Calendar's Month uses (UI recheck R2).
    public func monthsMet(of habit: Habit, today: LocalDay, count: Int = 4, weekStart: Weekday = .monday) -> [HabitMonth] {
        let values = habit.valuesByDay
        let goal = habit.rhythm.dailyGoal
        let start = habit.startedOn ?? values.keys.min() ?? today
        return (0..<count).compactMap { i -> HabitMonth? in
            guard let first = today.firstOfMonth.adding(months: -i) else { return nil }
            let len = i == 0 ? today.day : LocalDay.daysIn(month: first.month, year: first.year)
            guard i == 0 || first.adding(days: len - 1) >= start else { return nil }
            if case .timesPerWeek(let n) = habit.rhythm {
                let weeks = HabitPeriod.weeks(in: first, today: today, weekStart: weekStart)
                    .filter { $0.adding(days: 6) >= start || i == 0 }
                let metWeeks = weeks.filter { w in (0..<7).filter { (values[w.adding(days: $0)] ?? 0) >= goal }.count >= n }
                return HabitMonth(first: first, met: metWeeks.count, days: weeks.count, metDays: [], isCurrent: i == 0,
                                  weeks: weeks, metWeeks: Set(metWeeks), isWeekly: true)
            }
            let days = (0..<len).map { first.adding(days: $0) }.filter { $0 >= start && habit.rhythm.isScheduled(on: $0) }
            let met = days.filter { (values[$0] ?? 0) >= goal }
            return HabitMonth(first: first, met: met.count, days: days.count, metDays: Set(met.map(\.day)), isCurrent: i == 0)
        }
    }

    public func stats(for habit: Habit, today: LocalDay, weekStart: Weekday = .monday) -> HabitStats {
        HabitStats.compute(rhythm: habit.rhythm, logs: habit.valuesByDay, today: today,
                           weekStart: weekStart, startedOn: habit.startedOn)
    }
}

public struct Deadline: Identifiable {
    public let day: LocalDay
    public let title: String
    public let kind: DeadlineKind
    public let project: Project
    public let milestone: Milestone?

    public var id: String { "\(project.id)-\(milestone?.id.uuidString ?? "p")" }
}

public struct HabitMonth: Identifiable {
    public let first: LocalDay
    public let met: Int
    public let days: Int
    public let metDays: Set<Int>
    public let isCurrent: Bool
    /// For a weekly habit: the month's weeks (their first days), and the ones met.
    public var weeks: [LocalDay] = []
    public var metWeeks: Set<LocalDay> = []
    public var isWeekly = false
    /// "day" or "week": what `met` and `days` count.
    public var unit: String { isWeekly ? "week" : "day" }
    public var id: Int { first.monthsSinceEpoch }
}
