import Foundation

/// A project task as the progress math needs to see it.
public struct ProgressTask: Equatable, Sendable {
    public var title: String
    public var isDone: Bool
    /// Order of its milestone, or nil for tasks outside any milestone (they come last).
    public var milestoneOrder: Int?
    /// Order inside its milestone.
    public var order: Int
    public var isLetGo: Bool
    /// In a milestone marked reached: its open tasks are hidden, so never the next step.
    public var milestoneReached: Bool

    public init(title: String, isDone: Bool, milestoneOrder: Int? = nil, order: Int = 0, isLetGo: Bool = false,
                milestoneReached: Bool = false) {
        self.title = title
        self.isDone = isDone
        self.milestoneOrder = milestoneOrder
        self.order = order
        self.isLetGo = isLetGo
        self.milestoneReached = milestoneReached
    }
}

/// Done, total, percentage and the next step of a project. Always derived, never stored.
public struct ProjectProgress: Equatable, Sendable {
    public var done: Int
    public var total: Int
    /// The first open task in milestone order.
    public var nextStep: String?
    /// Milestones reached, and how many there are (UX review W11).
    public var reached = 0
    public var milestones = 0

    /// With milestones, how many are reached: they're the big steps, and weighed like single
    /// tasks a ring read 7% with 3 of 5 reached (recheck N19). Tasks are then a plain count beside
    /// it. Without milestones, the tasks.
    public var fraction: Double {
        if milestones > 0 { return Double(reached) / Double(milestones) }
        return total == 0 ? 0 : Double(done) / Double(total)
    }
    public var percent: Int { Int((fraction * 100).rounded()) }
    /// Nothing to count yet: no tasks and no milestones. It shows no ring and no "0 of 0" (QA Q13).
    public var isEmpty: Bool { total + milestones == 0 }

    /// The one measure, in words, that the count beside a project's bar shows everywhere (build 14,
    /// 5.18): "2 of 4 milestones" when it has milestones, else "5 of 12 tasks". It always names the
    /// same thing `fraction` measures, so no screen can put a task count over a milestone bar.
    /// Nothing to count: nil, and no bar.
    public var words: String? {
        if milestones > 0 { return "\(reached) of \(milestones) \(milestones == 1 ? "milestone" : "milestones")" }
        if total > 0 { return "\(done) of \(total) \(total == 1 ? "task" : "tasks")" }
        return nil
    }
    /// The project's own page names both: "1 of 3 milestones · 4 of 9 tasks". Its bar and percent
    /// follow the first.
    public var bothWords: String? {
        guard let first = words else { return nil }
        guard milestones > 0, total > 0 else { return first }
        return first + " · \(done) of \(total) \(total == 1 ? "task" : "tasks")"
    }
    /// The measure's own numbers: milestones reached of milestones, else tasks done of tasks.
    /// For pacing and anything else that counts, so it agrees with the words and the bar.
    public var measured: (done: Int, total: Int) { milestones > 0 ? (reached, milestones) : (done, total) }
    /// Every project with something to count gets a bar, an empty track at zero.
    public var showsBar: Bool { !isEmpty }

    public init(done: Int, total: Int, nextStep: String? = nil, reached: Int = 0, milestones: Int = 0) {
        self.done = done; self.total = total; self.nextStep = nextStep; self.reached = reached; self.milestones = milestones
    }

    /// `milestones`: how many are reached of how many, counted with the tasks.
    public static func compute(_ tasks: [ProgressTask], milestones: (reached: Int, total: Int) = (0, 0)) -> ProjectProgress {
        let counted = tasks.filter { !$0.isLetGo }
        let next = counted
            .filter { !$0.isDone && !$0.milestoneReached }
            .sorted { ($0.milestoneOrder ?? .max, $0.order) < ($1.milestoneOrder ?? .max, $1.order) }
            .first
        return ProjectProgress(done: counted.filter(\.isDone).count, total: counted.count, nextStep: next?.title,
                               reached: milestones.reached, milestones: milestones.total)
    }
}

/// How a deadline reads on Month › Due and on the project page: "in 3 days", "today", "2 days late".
public enum DeadlinePace {
    public static func label(due: LocalDay, today: LocalDay) -> String {
        let n = today.days(until: due)
        // Ahead of it, the shared words; past it, how late (a deadline is late, not "ago").
        return n >= 0 ? RelativeDay.words(days: n) : n == -1 ? "1 day late" : "\(-n) days late"
    }
}

extension DeadlinePace {
    /// The count after a must-be-done-by deadline on Vision: "104 days", "1 day", or once it has passed,
    /// "3 days late", the same words Ask and the nudges use.
    public static func count(due: LocalDay, today: LocalDay) -> String {
        let n = today.days(until: due)
        if n < 0 { return n == -1 ? "1 day late" : "\(-n) days late" }
        return n == 1 ? "1 day" : "\(n) days"
    }
}

/// The one rule for a deadline's words, as Calendar's Due and Year › Ahead have it. Build 13, 3.7:
/// "hard" and "soft" were jargon; a hard one says "Must be done by", a soft one "Aim for". A soft
/// one shows only its date with no mark (build 14, 5.22: the dashed ring meant nothing to anyone),
/// and VoiceOver says "Aim for".
public enum DeadlineWords {
    /// The two kinds' words, as the deadline chips show them.
    public static let hardWords = "Must be done by"
    public static let softWords = "Aim for"

    /// The date, with its year whenever that isn't this year: "Mar 31", "Aug 31, 2027" (build 14, 5.20).
    public static func date(_ due: LocalDay, today: LocalDay) -> String {
        let md = "\(Labels.shortMonthName(due.month)) \(due.day)"
        return due.year == today.year ? md : "\(md), \(due.year)"
    }

    /// The words to show: "Must be done by Mar 31 · 9 days", or "Jun 30" for a soft one.
    public static func line(due: LocalDay, hard: Bool, today: LocalDay) -> String {
        let date = date(due, today: today)
        return hard ? "\(hardWords) \(date) · \(DeadlinePace.count(due: due, today: today))" : date
    }

    /// The kind as shown under a row: "must be done by then", or nil for a soft one.
    public static func kind(hard: Bool) -> String? { hard ? "must be done by then" : nil }

    /// The kind as VoiceOver says it, both kinds named.
    public static func spokenKind(hard: Bool) -> String { hard ? "must be done by then" : "aim for then" }

    /// What VoiceOver reads for the whole deadline: "Aim for Jun 30", "Must be done by Mar 31, 9 days".
    public static func spoken(due: LocalDay, hard: Bool, today: LocalDay) -> String {
        hard ? line(due: due, hard: true, today: today).replacingOccurrences(of: " · ", with: ", ")
             : "\(softWords) \(date(due, today: today))"
    }
}

/// When "Finish project" speaks up: a project with something to count that is 80% there or more.
public enum ProjectFinish {
    public static func isNearlyDone(_ p: ProjectProgress) -> Bool { !p.isEmpty && p.fraction >= 0.8 }
    /// Every step done: every task and every milestone. Only then is Finish out in the open (5.50).
    public static func isAllDone(_ p: ProjectProgress) -> Bool {
        !p.isEmpty && p.done == p.total && p.reached == p.milestones
    }
}
