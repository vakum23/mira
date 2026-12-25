import Foundation

/// A task's one-tap move (build 14 review, R): "Tomorrow" always means the real tomorrow
/// (today + 1), never the task's own day + 1. A task already on tomorrow is offered "Today"
/// instead, so the button never names the day it's already on. The task card, the row menus
/// and the swipes all ask this.
public enum QuickMove: Equatable, Sendable {
    case today, tomorrow

    /// The button's word.
    public var label: String {
        switch self {
        case .today: "Today"
        case .tomorrow: "Tomorrow"
        }
    }

    /// The day it moves the task to.
    public func target(today: LocalDay) -> LocalDay {
        switch self {
        case .today: today
        case .tomorrow: today.adding(days: 1)
        }
    }

    /// The quick move for a task on `day` (nil for Anytime): Tomorrow, or Today when it's
    /// already on tomorrow.
    public static func choice(for day: LocalDay?, today: LocalDay) -> QuickMove {
        day == today.adding(days: 1) ? .today : .tomorrow
    }

    /// Whether `move` may be offered for a task on `day`: never the day it's already on.
    public static func offers(_ move: QuickMove, for day: LocalDay?, today: LocalDay) -> Bool {
        move.target(today: today) != day
    }
}
