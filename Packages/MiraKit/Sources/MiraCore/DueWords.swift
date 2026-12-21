import Foundation

/// How a list of dated deadlines is counted, the same on Due and This month (UI review 15, 19):
/// what's past is overdue, never "ahead".
public enum DueWords {
    public struct Counts: Equatable, Sendable {
        public var overdue = 0
        public var thisMonth = 0
        public var later = 0
    }

    public static func counts(_ days: [LocalDay], today: LocalDay, monthEnd: LocalDay) -> Counts {
        var c = Counts()
        for d in days {
            if d < today { c.overdue += 1 } else if d <= monthEnd { c.thisMonth += 1 } else { c.later += 1 }
        }
        return c
    }

    /// "2 overdue · 4 this month · 8 later"; nothing for a zero.
    public static func header(_ c: Counts) -> String {
        [c.overdue > 0 ? "\(c.overdue) overdue" : nil,
         c.thisMonth > 0 ? "\(c.thisMonth) this month" : nil,
         c.later > 0 ? "\(c.later) later" : nil].compactMap { $0 }.joined(separator: " · ")
    }
}

/// The dots under a day in the phone's month: events and deadlines, at most three, and one for
/// a full list of tasks. A day with a few routine tasks isn't "busy" (UI review 18: nearly every
/// day showed the most dots, so they said nothing).
public enum MonthDots {
    public static let most = 3
    public static let busyTasks = 5

    public static func count(events: Int, due: Int, openTasks: Int) -> Int {
        min(most, events + due + (openTasks >= busyTasks ? 1 : 0))
    }
}
