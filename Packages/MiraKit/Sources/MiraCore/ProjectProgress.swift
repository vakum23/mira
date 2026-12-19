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

    public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
    public var percent: Int { Int((fraction * 100).rounded()) }

    public static func compute(_ tasks: [ProgressTask]) -> ProjectProgress {
        let counted = tasks.filter { !$0.isLetGo }
        let next = counted
            .filter { !$0.isDone && !$0.milestoneReached }
            .sorted { ($0.milestoneOrder ?? .max, $0.order) < ($1.milestoneOrder ?? .max, $1.order) }
            .first
        return ProjectProgress(done: counted.filter(\.isDone).count, total: counted.count, nextStep: next?.title)
    }
}

/// How a deadline reads on Month › Due and on the project page: "in 3 days", "today", "2 days late".
public enum DeadlinePace {
    public static func label(due: LocalDay, today: LocalDay) -> String {
        let n = today.days(until: due)
        switch n {
        case 0: return "today"
        case 1: return "tomorrow"
        case 2...13: return "in \(n) days"
        case 14...: return "in \(n / 7) weeks"
        case -1: return "1 day late"
        default: return "\(-n) days late"
        }
    }
}

extension DeadlinePace {
    /// The count after a hard deadline on Vision: "104 days", "1 day", or once it has passed,
    /// "3 days late", the same words Ask and the nudges use.
    public static func count(due: LocalDay, today: LocalDay) -> String {
        let n = today.days(until: due)
        if n < 0 { return n == -1 ? "1 day late" : "\(-n) days late" }
        return n == 1 ? "1 day" : "\(n) days"
    }
}
